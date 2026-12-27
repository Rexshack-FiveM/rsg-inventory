-- Export and import of item definitions as JSON files in the itemfiles folder. /exportitems and /importitems
-- (server/api.lua) and the Items tab of rsg-admin use the exports at the end of this file.
local RES = GetCurrentResourceName()
local FOLDER = 'itemfiles/'
local MAX_BYTES = 5000000
local MODES = { preview = true, new = true, all = true }

-- 'items' or 'items.json' becomes 'items'. Nothing else, so a name can never point outside the folder.
local function cleanName(v)
    if type(v) ~= 'string' then return nil end
    v = v:gsub('%.json$', '')
    if #v <= 60 and v:match('^[%w_%-]+$') then return v end
end

-- The same for reading, where 'items.lua' is a file of ox_inventory or QBCore.
local function readFile(v)
    if type(v) ~= 'string' then return nil end
    local lua = v:match('^(.+)%.lua$')
    local name = cleanName(lua or v)
    return name and LoadResourceFile(RES, FOLDER .. name .. (lua and '.lua' or '.json'))
end

-- vector3 holds rounded numbers (0.12 becomes 0.11999999731779): written with 5 decimals they read normally and load as the same vector.
local function round(n) return tonumber(('%.5f'):format(n)) end
local function writable(v)
    local kind = type(v)
    if kind == 'vector3' then return { x = round(v.x), y = round(v.y), z = round(v.z) } end
    if kind ~= 'table' then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = writable(x) end
    return out
end

-- One item per line in name order, so two files are easy to compare.
local function exportText()
    local names, lines = {}, {}
    for name in pairs(Items) do names[#names + 1] = name end
    table.sort(names)
    for i, name in ipairs(names) do
        lines[i] = ('    %s: %s'):format(json.encode(name), json.encode(writable(Items[name]), { sort_keys = true }))
    end
    return ('{\n  "format": "rsg-items",\n  "version": 1,\n  "items": {\n%s\n  }\n}\n'):format(table.concat(lines, ',\n')), #names
end

local function save(name, text) return SaveResourceFile(RES, FOLDER .. name .. '.json', text, #text) end

-- Returns { ok, file, count, text }, or { ok = false, reason }. Without a name the file gets the date and time.
function ExportItems(name)
    if not ItemsReady then return { ok = false, reason = 'the items are not loaded' } end
    if name == nil or name == '' then name = os.date('items-%Y-%m-%d-%H%M%S') end
    name = cleanName(name)
    if not name then return { ok = false, reason = 'the file name must be letters, digits, _ or - (up to 60)' } end
    local text, count = exportText()
    if not save(name, text) then return { ok = false, reason = 'could not write to rsg-inventory/itemfiles, does the folder exist?' } end
    return { ok = true, file = name .. '.json', count = count, text = text }
end

local function same(a, b)
    if type(a) ~= 'table' or type(b) ~= 'table' then return a == b end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

-- Reads { items = { name = definition } }, the same without the wrapper, a list of definitions with a name, or the Lua of
-- ox_inventory and QBCore. Returns the list and where it is from: 'rsg', 'ox' or 'qb'.
local function parse(text)
    if #text > MAX_BYTES then return nil, 'the file is too large (5 MB at most)' end
    text = text:gsub('^\239\187\191', '')
    local ok, data = pcall(json.decode, text)
    if not ok or type(data) ~= 'table' then
        if text:find('^%s*[{%[]%s*[{"]') then return nil, 'this is not valid JSON' end
        return LuaItems.read(text)
    end
    if data.format ~= nil then
        if data.format ~= 'rsg-items' then return nil, 'this is not an item file' end
        if data.version ~= 1 then return nil, 'this file was made by a newer rsg-inventory' end
    end
    local items = data
    if type(data.items) == 'table' and (data.format or type(data.items.label) ~= 'string') then items = data.items end
    local list = {}
    for key, def in pairs(items) do
        local name = key
        if type(def) == 'table' then
            if type(key) == 'number' then name = def.name end
            def.name = nil
            -- Empty text means 'not set', as in the database.
            if def.description == '' then def.description = nil end
            if def.image == '' then def.image = nil end
        end
        list[#list + 1] = { name = name, def = def }
    end
    if #list == 0 then return nil, 'there are no items in it' end
    return list, 'rsg'
end

-- An item from another framework that is here already: only what their file says about it changes. What the item does stays yours.
local function merge(it, mine)
    local def = ItemRules.plain(mine)
    for _, k in ipairs({ 'label', 'weight', 'stack', 'description', 'degrade' }) do
        if it.def[k] ~= nil and not it.guess[k] then def[k] = it.def[k] end
    end
    return def
end

local busy = false

-- from: { file = name } or { text = contents }. mode: 'preview' changes nothing, 'new' only adds items, 'all' also updates existing ones.
-- Returns { ok, format, added, changed, same, bad = { { name, reason } }, noweight, nouse, backup }, or { ok = false, reason }.
-- noweight and nouse: new items without a weight, and new items that need code from the other framework. No item is ever deleted.
local function import(from, mode)
    if not ItemsReady then return { ok = false, reason = 'the items are not loaded' } end
    if type(from) ~= 'table' or not MODES[mode] then return { ok = false, reason = 'nothing to import' } end
    local text = from.text
    if from.file ~= nil then
        text = readFile(from.file)
        if not text then return { ok = false, reason = 'there is no such file in rsg-inventory/itemfiles' } end
    end
    if type(text) ~= 'string' then return { ok = false, reason = 'nothing to import' } end
    local list, format = parse(text)
    if not list then return { ok = false, reason = format } end
    table.sort(list, function(a, b) return tostring(a.name) < tostring(b.name) end)

    -- The database sees Water and water as one item, so two spellings would overwrite each other.
    local spelling = {}
    for name in pairs(Items) do spelling[name:lower()] = name end
    local added, changed, bad, unchanged, write = {}, {}, {}, 0, {}
    local noweight, nouse = {}, {}
    for _, it in ipairs(list) do
        local name = it.name
        local def, reason = nil, it.reason
        if not reason then def, reason = ItemRules.validate(name, it.guess and Items[name] and merge(it, Items[name]) or it.def) end
        local known = def and spelling[name:lower()]
        if known and known ~= name then def, reason = nil, ('%s already exists, spelled differently'):format(known) end
        if not def then
            bad[#bad + 1] = { name = tostring(name), reason = reason }
        elseif not Items[name] then
            if known then
                bad[#bad + 1] = { name = name, reason = 'it is in the file twice' }
            else
                spelling[name:lower()] = name
                added[#added + 1] = name
                if it.noWeight then noweight[#noweight + 1] = name end
                if it.code then nouse[#nouse + 1] = name end
                write[name] = def
            end
        elseif same(ItemRules.plain(def), ItemRules.plain(Items[name])) then
            unchanged = unchanged + 1
        else
            changed[#changed + 1] = name
            if mode == 'all' then write[name] = def end
        end
    end

    local result = { ok = true, format = format, noweight = noweight, nouse = nouse, added = added, changed = changed, same = unchanged, bad = bad }
    if mode == 'preview' or not next(write) then return result end
    local backup = ExportItems(os.date('before-import-%Y-%m-%d-%H%M%S'))
    if not backup.ok then return backup end
    local saved, why = ItemRules.saveMany(write)
    if not saved then return { ok = false, reason = why } end
    result.backup = backup.file
    return result
end

function ImportItems(from, mode)
    if busy then return { ok = false, reason = 'another import is running' } end
    busy = true
    local ok, result = pcall(import, from, mode)
    busy = false
    if ok then return result end
    print(('^1[rsg-inventory] importing items failed: %s^0'):format(tostring(result)))
    return { ok = false, reason = 'the import failed, see the server console' }
end

exports('ExportItems', ExportItems)
exports('ImportItems', ImportItems)
