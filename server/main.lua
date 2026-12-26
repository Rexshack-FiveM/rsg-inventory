-- Every inventory lives in Inventory.list: players by server id, everything else by a string id.
Inventory = { list = {}, open = {}, ui = {}, stashes = {}, pending = {} }
local list, open = Inventory.list, Inventory.open
local core = exports['rsg-core']
local nextDrop = 0

function Inventory.notify(src, key, ...)
    exports['rsg-core']:Notify(src, L(key, ...), key == 'received' and 'success' or 'warn')
end

-- Logs to Discord through rsg-core (channel "inventory"). fields: list of { name, value }.
-- o.target: another player involved. o.count: amounts of Config.LogAlertCount or more are marked as a warning.
function Inventory.log(src, event, title, fields, o)
    o = o or {}
    local out = {}
    for _, f in ipairs(fields or {}) do out[#out + 1] = { name = f[1], value = tostring(f[2]) } end
    local level = o.level or ((o.count or 0) >= Config.LogAlertCount and 'warn') or 'info'
    exports['rsg-core']:Log('inventory', event, { src = src and src > 0 and src or nil, target = o.target, title = title, text = o.text, level = level, fields = out })
end

-- json turns numeric keys into strings and may drop holes; keep string keys and valid entries only.
-- Items with no definition any more are kept, so deleting a definition never deletes saved items.
local function normalise(items)
    local out = {}
    for k, v in pairs(items or {}) do
        if type(v) == 'table' and type(v.name) == 'string' and math.type(v.count) == 'integer' and v.count > 0 then out[tostring(k)] = v end
    end
    return out
end

function Inventory.new(id, kind, label, slots, weight, items, extra)
    local inv = { id = id, type = kind, label = label, slots = slots, maxWeight = weight, items = normalise(items), used = os.time() }
    for k, v in pairs(extra or {}) do inv[k] = v end
    list[id] = inv
    return inv
end

-- Loads a saved inventory, or creates an empty one.
function Inventory.load(id, kind, label, slots, weight, extra)
    if list[id] then return list[id] end
    local raw = MySQL.scalar.await('SELECT items FROM rsg_stashes WHERE id = ?', { id })
    if list[id] then return list[id] end
    extra = extra or {}
    extra.persist = true
    return Inventory.new(id, kind, label, slots, weight, raw and json.decode(raw), extra)
end

function Inventory.save(inv)
    inv.dirty = nil
    MySQL.update('INSERT INTO rsg_stashes (id, items) VALUES (?, ?) ON DUPLICATE KEY UPDATE items = VALUES(items)', { inv.id, json.encode(inv.items) })
end

local function stored(inv) return inv.type == 'player' or inv.persist end

-- After a transfer between two saved inventories, save both now: the source first, then the destination.
-- Player rows save through rsg-core. If the server dies between the two writes the item is lost, never doubled.
function Inventory.commit(from, to)
    if not stored(from) or not stored(to) then return end
    for _, inv in ipairs({ from, to }) do
        if inv.type == 'player' then core:Save(inv.id) elseif inv.dirty then Inventory.save(inv) end
    end
end

function Inventory.saveAll()
    for _, inv in pairs(list) do if inv.dirty then Inventory.save(inv) end end
end

local function viewed(id)
    for _, o in pairs(open) do if o.id == id then return true end end
    return false
end

-- Saves changed inventories, and frees ones nobody has used for 10 minutes (saved, or empty and unsaved).
-- Drops are left alone; they expire on their own.
CreateThread(function()
    while true do
        Wait(Config.SaveInterval * 1000)
        Inventory.saveAll()
        local now = os.time()
        for id, inv in pairs(list) do
            if type(id) == 'string' and inv.type ~= 'drop' and not inv.dirty and now - inv.used > 600
                and (inv.persist or not next(inv.items)) and not viewed(id) then
                list[id] = nil
            end
        end
    end
end)
AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then Inventory.saveAll() end end)

-- Accepts a server id, an inventory id, or an inventory table.
function Inventory.resolve(inv)
    if type(inv) == 'table' then return inv end
    local id = tonumber(inv) or inv
    if list[id] then return list[id] end
    local s = type(id) == 'string' and Inventory.stashes[id]
    if s and not s.owner then return Inventory.load(id, 'stash', s.label, s.slots, s.weight) end
end

function Inventory.hasGroup(src, groups)
    if not groups then return true end
    if type(groups) == 'string' then groups = { [groups] = 0 } end
    local job = core:GetJob(src) -- cheap: this now runs on every action in a job locked inventory
    local min = job and groups[job.name]
    return min ~= nil and (job.grade or 0) >= min
end

-- A check for setOpen: losing the job closes a job locked inventory. nil when there is nothing to check.
function Inventory.groupCheck(groups)
    if not groups then return nil end
    return function(src) return Inventory.hasGroup(src, groups) end
end

local chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ0123456789'
local function random(n)
    local s = ''
    for _ = 1, n do local i = math.random(#chars) s = s .. chars:sub(i, i) end
    return s
end
Inventory.random = random

-- Fills in the metadata an item needs (serials, durability, decay, ammo).
function Inventory.metadata(name, metadata)
    local def = Items[name]
    metadata = Container.copy(metadata) or {}
    if def.weapon and not def.weapon.throwable then
        metadata.durability = metadata.durability or 100
        metadata.components = metadata.components or {}
        if def.weapon.ammo then metadata.ammo = metadata.ammo or 0 end
        if not metadata.serial or #metadata.serial <= 3 then metadata.serial = (metadata.serial or '') .. random(9 - #(metadata.serial or '')) end
    end
    if def.degrade and not metadata.expires then metadata.expires = os.time() + def.degrade * 60 end
    local consume = def.use and def.use.consume
    if consume and consume > 0 and consume < 1 then metadata.durability = metadata.durability or 100 end
    return next(metadata) and metadata or nil
end

-- Unique items (weapons, bags) are added one at a time so each gets its own metadata.
local function unique(def) return def.stack == 1 and (def.weapon or def.container) end

function Inventory.canCarry(inv, name, count, metadata)
    local def = Items[name]
    if not def or math.type(count) ~= 'integer' or count < 1 then return false end
    if unique(def) then
        local free = 0
        for i = 1, inv.slots do if not inv.items[tostring(i)] then free = free + 1 end end
        return free >= count and Container.weight(inv) + def.weight * count <= inv.maxWeight and (not inv.accepts or inv.accepts(name))
    end
    return Container.canAdd(inv, name, count, metadata and Inventory.metadata(name, metadata) or Inventory.metadata(name))
end

-- All or nothing. Returns the first slot used.
function Inventory.addItem(inv, name, count, metadata, slot)
    local def = Items[name]
    if not def or not Inventory.canCarry(inv, name, count, metadata) then return false end
    local hooked = Hooks.run('createItem', { inventoryId = inv.id, item = name, count = count, metadata = metadata })
    if hooked == false then return false end
    if type(hooked) == 'table' then metadata = hooked end
    if unique(def) then
        local first
        for i = 1, count do
            local s = Container.add(inv, name, 1, Inventory.metadata(name, metadata), i == 1 and slot and not inv.items[tostring(slot)] and slot or nil)
            first = first or s
        end
        return first
    end
    metadata = Inventory.metadata(name, metadata)
    return Container.add(inv, name, count, metadata, slot) or (slot and Container.add(inv, name, count, metadata))
end

-- Durability as a percentage, or nil if the item has none.
function Inventory.durability(it)
    local m, def = it.metadata, Items[it.name]
    if not m then return nil end
    if m.expires and def and def.degrade then return math.max(0, math.min(100, (m.expires - os.time()) / (def.degrade * 60) * 100)) end
    return m.durability
end

local function export(inv)
    return { id = type(inv.id) == 'string' and inv.id or nil, type = inv.type, label = inv.label, slots = inv.slots, maxWeight = inv.maxWeight, items = inv.items }
end
Inventory.export = export

-- The open stash, drop or other inventory, closed once the player walks away or changes routing bucket.
function Inventory.other(src)
    local o = open[src]
    if not o then return nil end
    if not o.admin then
        local at = o.coords
        if o.entity then at = DoesEntityExist(o.entity) and GetEntityCoords(o.entity) or nil end
        local ok = at and #(GetEntityCoords(GetPlayerPed(src)) - at) <= (o.dist or 5.0) and GetPlayerRoutingBucket(src) == o.bucket and (not o.check or o.check(src))
        if not ok then Inventory.close(src) return nil end
    end
    if o.data then return o.data, o end
    local inv = list[o.id]
    if not inv then open[src] = nil return nil end
    return inv, o
end

function Inventory.view(src)
    local c, o = Inventory.other(src)
    local w = Weapons.current(src)
    return {
        player = list[src] and export(list[src]), other = c and (o.data or export(c)), otherType = o and o.type or nil,
        now = os.time(), weapon = w and Weapons.equipped[src].slot or nil,
    }
end

function Inventory.refresh(src)
    TriggerClientEvent('rsg-inventory:client:refresh', src, Inventory.view(src))
end

function Inventory.close(src)
    local o = open[src]
    open[src] = nil
    if o and o.type == 'trunk' then TriggerClientEvent('rsg-inventory:client:trunk', src, false) end
end

-- coords: a vector3 the player must stay near, or entity to follow. check(src) is re-run on every action.
function Inventory.setOpen(src, kind, id, opts)
    opts = opts or {}
    local o = { type = kind, id = id, coords = opts.coords, entity = opts.entity, dist = opts.dist, check = opts.check, data = opts.data, admin = opts.admin, slot = opts.slot, bucket = GetPlayerRoutingBucket(src) }
    if not o.coords and not o.entity then o.coords = GetEntityCoords(GetPlayerPed(src)) end
    open[src] = o
    if list[id] then list[id].used = os.time() end
    return o
end

-- Bags weigh their contents.
local function updateBag(inv)
    for who, o in pairs(open) do
        if o.id == inv.id and o.slot and list[who] then
            local it = list[who].items[tostring(o.slot)]
            if it and it.metadata and it.metadata.container == inv.id then
                it.metadata.weight = (Items[it.name] and Items[it.name].weight or 0) + Container.weight(inv)
                core:SetItems(who, list[who].items)
            end
        end
    end
end

function Inventory.removeDrop(id)
    if list[id] then Cash.note(Cash.held(list[id]), nil, 'lost:drop') end
    list[id] = nil
    for who, o in pairs(open) do
        if o.id == id then open[who] = nil Inventory.refresh(who) end
    end
    TriggerClientEvent('rsg-inventory:client:drop', -1, id, false)
end

-- Persist, then redraw everyone looking at it. 'by' already gets the new view as a reply.
-- cashReason: why the cash in it changed, when it was made or destroyed and not moved.
function Inventory.changed(inv, by, cashReason)
    if inv.type == 'player' then
        Cash.reconcile(inv, cashReason)
        core:SetItems(inv.id, inv.items)
        Weapons.check(inv.id)
    end
    inv.used = os.time()
    if inv.persist then inv.dirty = true end
    if inv.type == 'container' then updateBag(inv) end
    if inv.type == 'drop' and not next(inv.items) then return Inventory.removeDrop(inv.id) end
    for who, o in pairs(open) do
        if o.id == inv.id and who ~= by then Inventory.refresh(who) end
    end
    if inv.type == 'player' and inv.id ~= by and Inventory.ui[inv.id] then Inventory.refresh(inv.id) end
end

function Inventory.createDrop(coords, bucket, items, slots, weight, label)
    nextDrop = nextDrop + 1
    local id = 'drop:' .. nextDrop
    local inv = Inventory.new(id, 'drop', label or L('drop'), slots or Config.Slots, weight or 1000000, items, { coords = coords, bucket = bucket or 0 })
    TriggerClientEvent('rsg-inventory:client:drop', -1, id, coords)
    SetTimeout(Config.DropLifetime * 1000, function() if list[id] == inv then Inventory.removeDrop(id) end end)
    return inv
end

-- Loaded and not downed: required for anything that changes an inventory.
function Inventory.canAct(src)
    -- IsDead is nil before login; it avoids copying the whole player record on every action.
    return list[src] ~= nil and core:IsDead(src) == false
end

function Inventory.registerStash(id, s)
    Inventory.stashes[id] = { label = s.label or L('stash'), slots = s.slots or Config.StashSlots, weight = s.weight or Config.StashWeight,
        owner = s.owner, groups = s.groups, coords = s.coords, radius = s.radius or 2.0 }
end
for id, s in pairs(Config.Stashes) do Inventory.registerStash(id, s) end

-- Opens a registered stash after checking access. Personal stashes get the character's citizenid.
function Inventory.openStash(src, id, force)
    local s = Inventory.stashes[id]
    if not s then
        -- Unregistered ids are only opened by other resources, which check access themselves.
        if not force or type(id) ~= 'string' or #id > 60 then return false end
        local inv = list[id] or Inventory.load(id, 'stash', L('stash'), Config.StashSlots, Config.StashWeight)
        Inventory.setOpen(src, inv.type, id)
        return inv
    end
    if not force and not Inventory.hasGroup(src, s.groups) then return false end
    local pos = GetEntityCoords(GetPlayerPed(src))
    if not force and s.coords and #(pos - s.coords) > s.radius + 1.0 then return false end
    local key = id
    if s.owner then
        local d = core:GetPlayerData(src)
        key = ('%s:%s'):format(id, type(s.owner) == 'string' and s.owner or d.citizenid)
    end
    local inv = Inventory.load(key, 'stash', s.label, s.slots, s.weight)
    if not force and Hooks.run('openInventory', { source = src, inventoryId = key, inventoryType = 'stash' }) == false then return false end
    -- Forced opens are anchored where the player stands, so a script can open a stash from anywhere.
    local anchor = not force and s.coords
    Inventory.setOpen(src, 'stash', key, { coords = anchor or nil, dist = anchor and s.radius + 1.0 or nil,
        check = not force and Inventory.groupCheck(s.groups) or nil })
    return inv
end

local function loadPlayer(src, data)
    local inv = Inventory.new(src, 'player', GetPlayerName(src), Config.Slots, Config.MaxWeight, data.items, { owner = data.citizenid })
    if not data.metadata.starter then
        for name, count in pairs(Config.Starter) do Inventory.addItem(inv, name, count) end
        core:SetMetadata(src, 'starter', true)
    end
    core:SetItems(src, inv.items)
    Cash.sync(src, 'cash', data.money.cash)
    Cash.sync(src, 'dirty', data.money.dirty)
end

AddEventHandler('rsg-core:server:playerLoaded', loadPlayer)
AddEventHandler('rsg-core:server:playerUnloaded', function(src)
    list[src], open[src], Inventory.ui[src], Inventory.pending[src] = nil, nil, nil, nil
    Weapons.equipped[src] = nil
    Thrown.forget(src)
end)
AddEventHandler('playerDropped', function()
    local src = source
    open[src], Inventory.ui[src], Inventory.pending[src] = nil, nil, nil
    Thrown.forget(src)
end)

-- Personal stashes ('<stash>:<citizenid>') and the confiscated store ('confiscated:<citizenid>') go with a deleted character.
AddEventHandler('rsg-core:server:characterDeleted', function(cid)
    if type(cid) ~= 'string' or not cid:match('^%w+$') then return end
    local suffix = ':' .. cid
    for id in pairs(list) do
        if type(id) == 'string' and id:sub(-#suffix) == suffix then list[id] = nil end
    end
    MySQL.update('DELETE FROM rsg_stashes WHERE id LIKE ?', { '%' .. suffix })
end)

MySQL.ready(function()
    if Config.AutoDatabase and not EnsureDatabase() then return end
    LoadItems()
    -- Servers from before 2.19.0 get the item for dirty money here.
    if Config.DirtyItem and ItemsReady and not Items[Config.DirtyItem] then
        SetItemDefinition(Config.DirtyItem, { label = 'Dirty money', weight = 0, stack = 1000000000, description = 'Money from a crime. Nobody takes it until it has been washed.', image = 'dirty_money.webp' })
    end
    for _, id in ipairs(GetPlayers()) do
        local data = core:GetPlayerData(tonumber(id))
        if data then loadPlayer(tonumber(id), data) end
    end
end)
