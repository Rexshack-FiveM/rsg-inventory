-- Item definitions live in the rsg_items table. Items is the loaded copy: other files only read it.
-- Admins add and remove items with /createitem, /itemset and /deleteitem, or other resources with the
-- AddItemDefinition / RemoveItemDefinition exports. Every change is saved and sent to all players.
Items = {}
ItemsReady = false

-- Columns of rsg_items. Every other key of a definition (use, close, buttons, container, weapon, component) is kept as JSON in data.
local COLUMNS = { label = true, weight = true, stack = true, description = true, image = true, degrade = true }
local UPSERT = 'INSERT INTO rsg_items (name, label, weight, stack, description, image, degrade, data) VALUES (?, ?, ?, ?, ?, ?, ?, ?) '
    .. 'ON DUPLICATE KEY UPDATE label = VALUES(label), weight = VALUES(weight), stack = VALUES(stack), description = VALUES(description), '
    .. 'image = VALUES(image), degrade = VALUES(degrade), data = VALUES(data)'

-- JSON has no vectors: {x, y, z} tables become vector3 again, and back when saving.
local function revive(v)
    if type(v) ~= 'table' then return v end
    local n = 0
    for _ in pairs(v) do n = n + 1 end
    if n == 3 and type(v.x) == 'number' and type(v.y) == 'number' and type(v.z) == 'number' then return vector3(v.x, v.y, v.z) end
    local out = {}
    for k, x in pairs(v) do out[k] = revive(x) end
    return out
end

local function plain(v)
    local t = type(v)
    if t == 'vector3' then return { x = v.x, y = v.y, z = v.z } end
    if t ~= 'table' then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = plain(x) end
    return out
end

local function int(v, min)
    if type(v) ~= 'number' then return nil end
    local n = math.tointeger(v)
    if n and n >= min and n <= 2000000000 then return n end
end

local function text(v, max) return type(v) == 'string' and #v <= max end

-- Returns a clean copy of a definition, or nil and the reason.
local function validate(name, def)
    if type(name) ~= 'string' or #name > 50 or not name:match('^[%w_%-]+$') then return nil, 'the name must be letters, digits, _ or - (up to 50)' end
    if type(def) ~= 'table' then return nil, 'the definition must be a table' end
    if not text(def.label, 100) or def.label == '' then return nil, 'label is required (up to 100 characters)' end
    local weight, stack = int(def.weight, 0), int(def.stack, 1)
    if not weight then return nil, 'weight must be a whole number of grams (0 or more)' end
    if not stack then return nil, 'stack must be a whole number (1 or more)' end
    if def.description ~= nil and not text(def.description, 1000) then return nil, 'description must be text (up to 1000 characters)' end
    if def.image ~= nil and not text(def.image, 200) then return nil, 'image must be text (up to 200 characters)' end
    if def.degrade ~= nil and not int(def.degrade, 1) then return nil, 'degrade must be a whole number of minutes' end
    if def.category ~= nil and (not text(def.category, 40) or not def.category:match('^[%w_%-]+$')) then return nil, 'category must be letters, digits, _ or - (up to 40)' end
    if def.use ~= nil and type(def.use) ~= 'table' then return nil, 'use must be a table' end
    if def.buttons ~= nil and type(def.buttons) ~= 'table' then return nil, 'buttons must be a list' end
    if def.close ~= nil and type(def.close) ~= 'boolean' then return nil, 'close must be true or false' end
    if def.weapon ~= nil and (type(def.weapon) ~= 'table' or not text(def.weapon.hash, 80)) then return nil, 'weapon needs a hash' end
    if def.weapon and def.weapon.throwable and def.weapon.explosion ~= nil and not int(def.weapon.explosion, 0) then return nil, 'explosion must be the number of an explosion type' end
    if def.component ~= nil and (type(def.component) ~= 'table' or not text(def.component.hash, 80) or type(def.component.weapons) ~= 'table') then
        return nil, 'component needs a hash and weapons'
    end
    for _, f in pairs(def.component and def.component.weapons or {}) do
        local hash = type(f) == 'table' and f.hash or type(f) == 'string' and f or ''
        if type(f) ~= 'boolean' and type(f) ~= 'string' and type(f) ~= 'table' or not text(hash, 80) or type(f) == 'table' and f.clip ~= nil and not int(f.clip, 1) then
            return nil, 'component.weapons needs true, a component, or { hash, clip } for each weapon'
        end
    end
    if def.container ~= nil and (type(def.container) ~= 'table' or not int(def.container.slots, 1) or not int(def.container.weight, 1)) then
        return nil, 'container needs slots and weight'
    end
    local out = {}
    for k, v in pairs(def) do out[k] = revive(plain(v)) end
    out.weight, out.stack = weight, stack
    if out.degrade then out.degrade = int(out.degrade, 1) end
    -- One container id or serial per item: weapons and bags never stack. Thrown weapons have no serial, so they do.
    if (out.weapon and not out.weapon.throwable) or out.container then out.stack = 1 end
    return out
end

local function toRow(name, def)
    local data = {}
    for k, v in pairs(def) do
        if not COLUMNS[k] then data[k] = plain(v) end
    end
    -- Never nil: a parameter list with holes would reach the database with fewer values than placeholders.
    return { name, def.label, def.weight, def.stack, def.description or '', def.image or '', def.degrade or 0, next(data) and json.encode(data) or '' }
end

local function fromRow(row)
    -- Empty text and 0 minutes mean 'not set'.
    local function set(v) if v == '' or v == 0 then return nil end return v end
    local def = { label = row.label, weight = row.weight, stack = row.stack, description = set(row.description), image = set(row.image), degrade = set(row.degrade) }
    if row.data and row.data ~= '' then
        local ok, data = pcall(json.decode, row.data)
        if not ok or type(data) ~= 'table' then return nil, 'its data is not valid JSON' end
        for k, v in pairs(data) do
            if not COLUMNS[k] then def[k] = v end
        end
    end
    return validate(row.name, def)
end

local function broadcast() TriggerClientEvent('rsg-inventory:client:items', -1, Items) end

-- Reads every item from the database. Called when the resource starts, and by the ReloadItems export.
function LoadItems()
    local ok, rows = pcall(MySQL.query.await, 'SELECT name, label, weight, stack, description, image, degrade, data FROM rsg_items')
    if not ok or type(rows) ~= 'table' then
        print(('^1[rsg-inventory] could not read the rsg_items table: %s^0'):format(tostring(rows)))
        return false
    end
    local loaded, count = {}, 0
    for _, row in ipairs(rows) do
        local def, err = fromRow(row)
        if def then
            loaded[row.name] = def
            count = count + 1
        else
            print(('^3[rsg-inventory] skipped item "%s": %s^0'):format(tostring(row.name), tostring(err)))
        end
    end
    -- Filled in place: other files keep using the same table.
    for k in pairs(Items) do Items[k] = nil end
    for k, v in pairs(loaded) do Items[k] = v end
    ItemsReady = true
    print(('^2[rsg-inventory] %d items loaded^0'):format(count))
    broadcast()
    return true
end

-- Adds an item, or replaces the definition with the same name. Returns true, or false and the reason.
function SetItemDefinition(name, def)
    local clean, err = validate(name, def)
    if not clean then return false, err end
    local ok = pcall(MySQL.query.await, UPSERT, toRow(name, clean))
    if not ok then return false, 'the database refused it' end
    Items[name] = clean
    broadcast()
    return true
end

-- Used by server/itemfiles.lua. saveMany stores { name = checked definition }: all of them or none, and players get one update.
ItemRules = { validate = validate, plain = plain }
function ItemRules.saveMany(defs)
    local queries = {}
    for name, def in pairs(defs) do queries[#queries + 1] = { query = UPSERT, values = toRow(name, def) } end
    local ok, saved = pcall(MySQL.transaction.await, queries)
    if not ok or not saved then return false, 'the database refused it' end
    for name, def in pairs(defs) do Items[name] = def end
    broadcast()
    return true
end

-- Items already in inventories are kept, so deleting a definition never deletes what players own.
function RemoveItemDefinition(name)
    if type(name) ~= 'string' or not Items[name] then return false, 'unknown item' end
    if name == Config.CashItem or name == Config.DirtyItem then return false, 'this item is money (Config.CashItem, Config.DirtyItem)' end
    local ok = pcall(MySQL.query.await, 'DELETE FROM rsg_items WHERE name = ?', { name })
    if not ok then return false, 'the database refused it' end
    Items[name] = nil
    broadcast()
    return true
end

exports('AddItemDefinition', SetItemDefinition)
exports('RemoveItemDefinition', RemoveItemDefinition)
exports('ReloadItems', LoadItems)

-- Clients ask for the items when they start; they are also pushed on every change.
local asked = {}
RegisterNetEvent('rsg-inventory:server:requestItems', function()
    local src, now = source, GetGameTimer()
    if not ItemsReady or (asked[src] and now - asked[src] < 5000) then return end
    asked[src] = now
    TriggerClientEvent('rsg-inventory:client:items', src, Items)
end)
AddEventHandler('playerDropped', function() asked[source] = nil end)
