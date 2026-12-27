-- Everything the player can do from the UI. Every request is checked here, never trusted from the client.
local list = Inventory.list
local core = exports['rsg-core']
local Usable = {}
Inventory.usable = Usable

local function int(n) return math.tointeger(tonumber(n)) end
local function view(src) return Inventory.view(src) end

local function plate(veh)
    return ((GetVehicleNumberPlateText(veh) or ''):gsub('^%s+', ''):gsub('%s+$', ''))
end

local function vehicleStorage(veh, kind, sizes)
    local size, p = sizes[GetVehicleType(veh)], plate(veh)
    if not size or p == '' then return nil end
    -- The model is part of the id, so a plate copied onto another vehicle type opens different storage.
    local id = ('%s:%s:%d'):format(kind, p, GetEntityModel(veh) & 0xFFFFFFFF)
    local label = ('%s %s'):format(L(kind), p)
    if Config.PersistVehicles then return Inventory.load(id, kind, label, size.slots, size.weight) end
    return list[id] or Inventory.new(id, kind, label, size.slots, size.weight)
end

-- A car got another number plate (rsg-dealership): its trunk and glovebox go along, also while somebody looks into them.
AddEventHandler('rsg-dealership:server:plateChanged', function(old, new, model)
    for _, kind in ipairs({ 'trunk', 'glovebox' }) do
        local from, to = ('%s:%s:%d'):format(kind, old, model & 0xFFFFFFFF), ('%s:%s:%d'):format(kind, new, model & 0xFFFFFFFF)
        local inv = list[from]
        if inv then
            inv.id, inv.label = to, ('%s %s'):format(L(kind), new)
            list[from], list[to] = nil, inv
            for who, o in pairs(Inventory.open) do
                if o.id == from then o.id = to Inventory.refresh(who) end
            end
        end
        if Config.PersistVehicles then
            MySQL.update.await('DELETE FROM rsg_stashes WHERE id = ?', { to })
            MySQL.update.await('UPDATE rsg_stashes SET id = ? WHERE id = ?', { to, from })
            if inv then inv.dirty = true end
        end
    end
end)

local function hook(src, inv, kind)
    return Hooks.run('openInventory', { source = src, inventoryId = inv.id, inventoryType = kind }) ~= false
end

local opener = {}

function opener.drop(src, req)
    local inv = list[req.id]
    if not inv or inv.type ~= 'drop' or inv.bucket ~= GetPlayerRoutingBucket(src) then return end
    if #(GetEntityCoords(GetPlayerPed(src)) - inv.coords) > Config.DropDistance + 1.0 or not hook(src, inv, 'drop') then return end
    Inventory.setOpen(src, 'drop', inv.id, { coords = inv.coords, dist = Config.DropDistance + 1.5 })
end

function opener.stash(src, req)
    if type(req.id) == 'string' and Inventory.stashes[req.id] then Inventory.openStash(src, req.id) end
end

function opener.glovebox(src)
    local veh = GetVehiclePedIsIn(GetPlayerPed(src), false)
    if veh == 0 then return end
    local inv = vehicleStorage(veh, 'glovebox', Config.Glovebox)
    if not inv or not hook(src, inv, 'glovebox') then return end
    Inventory.setOpen(src, 'glovebox', inv.id, { entity = veh, dist = 5.0, check = function(s) return GetVehiclePedIsIn(GetPlayerPed(s), false) == veh end })
end

function opener.trunk(src, req)
    local veh = NetworkGetEntityFromNetworkId(int(req.netId) or 0)
    if not veh or veh == 0 or not DoesEntityExist(veh) or GetEntityType(veh) ~= 2 then return end
    local ped = GetPlayerPed(src)
    if GetVehiclePedIsIn(ped, false) ~= 0 or #(GetEntityCoords(ped) - GetEntityCoords(veh)) > 6.0 then return end
    if GetVehicleDoorLockStatus(veh) == 2 then return Inventory.notify(src, 'vehicle_locked') end
    local inv = vehicleStorage(veh, 'trunk', Config.Trunk)
    if not inv or not hook(src, inv, 'trunk') then return end
    Inventory.setOpen(src, 'trunk', inv.id, { entity = veh, dist = 6.5 })
    TriggerClientEvent('rsg-inventory:client:trunk', src, req.netId)
end

-- The server cannot see map props, so a dumpster is a temporary stash where the player stands.
function opener.dumpster(src, req)
    local c = req.coords
    if type(c) ~= 'vector3' or #(GetEntityCoords(GetPlayerPed(src)) - c) > 3.0 then return end
    local g = Config.DumpsterGrid
    local id = ('dumpster:%d:%d:%d'):format(math.floor(c.x / g), math.floor(c.y / g), math.floor(c.z / g))
    local inv = list[id]
    if not inv then
        local count = 0
        for key in pairs(list) do if type(key) == 'string' and key:find('^dumpster:') then count = count + 1 end end
        if count >= Config.MaxDumpsters then return end
        inv = Inventory.new(id, 'dumpster', L('dumpster'), Config.DumpsterSlots, Config.DumpsterWeight)
    end
    if not hook(src, inv, 'dumpster') then return end
    Inventory.setOpen(src, 'dumpster', id, { coords = c, dist = 3.5 })
end

function opener.shop(src, req) Shops.open(src, req.id, int(req.index)) end
function opener.crafting(src, req) Crafting.open(src, req.id, int(req.index)) end

Callback.register('open', function(src, req)
    if not Inventory.canAct(src) then return false end
    Inventory.close(src)
    Inventory.ui[src] = true
    req = type(req) == 'table' and req or {}
    local fn = opener[req.kind]
    if fn then fn(src, req) end
    return view(src)
end)

RegisterNetEvent('rsg-inventory:server:close', function()
    Inventory.close(source)
    Inventory.ui[source] = nil
end)

-- A timed action the client never finished (crash, lost event) stops blocking after its time plus 5 seconds.
function Inventory.busy(src)
    local p = Inventory.pending[src]
    if p and GetGameTimer() - p.started > p.time + 5000 then Inventory.pending[src] = nil end
    return Inventory.pending[src] ~= nil
end

-- False if the inventory was unloaded (logout, idle unload) while a hook yielded.
local function live(inv) return list[inv.id] == inv end

-- The open bag cannot be moved, or swapped out of its slot, while it is open.
local function bagLocked(src, o, inv, slot)
    return o and o.type == 'container' and inv == list[src] and slot == o.slot
end

Callback.register('move', function(src, d)
    if type(d) ~= 'table' or not Inventory.canAct(src) then return false end
    local c, o = Inventory.other(src)
    local a, b, count = int(d.a), int(d.b), int(d.count)
    if o and o.type == 'shop' and d.from == 'other' and d.to == 'player' then
        Shops.buy(src, o, a, b, count)
        return view(src)
    end
    if o and o.data then return view(src) end
    local from = d.from == 'other' and c or (d.from == 'player' and list[src])
    local to = d.to == 'other' and c or (d.to == 'player' and list[src])
    if not from or not to or not a or not b then return view(src) end
    if bagLocked(src, o, from, a) or bagLocked(src, o, to, b) then return view(src) end
    local item = from.items[tostring(a)]
    if not item then return view(src) end
    if from ~= to and Hooks.run('swapItems', { source = src, fromInventory = from.id, toInventory = to.id, fromType = from.type, toType = to.type,
        fromSlot = a, toSlot = b, item = Container.copy(item), count = count }) == false then return view(src) end
    if not live(from) or not live(to) then return false end
    if Container.move(from, a, to, b, count) then
        Inventory.changed(from, src)
        if to ~= from then
            Inventory.changed(to, src)
            Inventory.commit(from, to)
            Inventory.log(src, 'move', 'Item moved', { { 'Item', item.name }, { 'Count', count }, { 'From', from.id }, { 'To', to.id } }, { count = count })
        end
    end
    return view(src)
end)

-- Tidies the player's own pockets. The hotbar, the weapon in hand and an open bag stay where they are.
local sorted = {} -- src -> last sort (cleared on drop: Enhanced reuses server IDs)
AddEventHandler('playerDropped', function() sorted[source] = nil end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src) sorted[src] = nil end)

Callback.register('sort', function(src)
    if not Inventory.canAct(src) or Inventory.busy(src) then return false end
    local now = GetGameTimer()
    if sorted[src] and now - sorted[src] < 1000 then return view(src) end
    sorted[src] = now
    local inv, keep = list[src], {}
    for slot = 1, Config.HotbarSlots do keep[slot] = true end
    if Weapons.current(src) then keep[Weapons.equipped[src].slot] = true end
    local _, o = Inventory.other(src)
    if o and o.type == 'container' then keep[o.slot] = true end
    if Container.sort(inv, keep) then Inventory.changed(inv, src) end
    return view(src)
end)

Callback.register('drop', function(src, d)
    if type(d) ~= 'table' or not Inventory.canAct(src) then return false end
    local inv, slot, count = list[src], int(d.slot), int(d.count)
    local item = slot and inv.items[tostring(slot)]
    if not item or not Items[item.name] or not count or count < 1 or count > item.count then return view(src) end
    local pos, bucket = GetEntityCoords(GetPlayerPed(src)), GetPlayerRoutingBucket(src)
    local _, o = Inventory.other(src)
    if bagLocked(src, o, inv, slot) then return view(src) end
    local target
    for _, other in pairs(list) do
        if other.type == 'drop' and other.bucket == bucket and #(other.coords - pos) <= Config.DropDistance then target = other break end
    end
    if Hooks.run('swapItems', { source = src, fromInventory = src, toInventory = target and target.id or 'newdrop', fromType = 'player', toType = 'drop',
        fromSlot = slot, item = Container.copy(item), count = count }) == false then return view(src) end
    -- Hooks may yield, so read the slot again before touching it.
    if not live(inv) or (target and not live(target)) then return false end
    item = inv.items[tostring(slot)]
    if not item or count > item.count then return view(src) end
    local name, metadata = item.name, Container.copy(item.metadata)
    local fresh = { slots = Config.Slots, maxWeight = 1000000, items = {} }
    if not Container.canAdd(target or fresh, name, count, metadata) then
        Inventory.notify(src, 'drop_full')
        return view(src)
    end
    if not Container.removeSlot(inv, slot, count) then return view(src) end
    target = target or Inventory.createDrop(pos, bucket)
    Container.add(target, name, count, metadata)
    Inventory.changed(inv, src)
    Inventory.changed(target, src)
    Inventory.log(src, 'drop', 'Item dropped', { { 'Item', name }, { 'Count', count } }, { count = count })
    return view(src)
end)

local function openBag(src, slot)
    local inv = list[src]
    local it = inv.items[tostring(slot)]
    local def = Items[it.name]
    local cdef = def.container
    it.metadata = it.metadata or {}
    if not it.metadata.container then
        it.metadata.container = 'bag:' .. Inventory.random(12)
        Inventory.changed(inv, src)
    end
    local id = it.metadata.container
    Inventory.load(id, 'container', def.label, cdef.slots, cdef.weight, {
        accepts = function(name)
            return not Items[name].container and (not cdef.whitelist or cdef.whitelist[name]) and not (cdef.blacklist and cdef.blacklist[name])
        end,
    })
    Inventory.close(src)
    Inventory.ui[src] = true
    Inventory.setOpen(src, 'container', id, { slot = slot, entity = GetPlayerPed(src), dist = 2.0, check = function(s)
        local x = list[s] and list[s].items[tostring(slot)]
        return x and x.metadata and x.metadata.container == id
    end })
    TriggerClientEvent('rsg-inventory:client:show', src, view(src))
end

-- Takes, wears down or keeps the item, then applies its effects.
local function applyUse(src, slot)
    local inv = list[src]
    local it = inv.items[tostring(slot)]
    local def = Items[it.name]
    local use = def.use
    local snapshot = { name = it.name, label = def.label, count = it.count, slot = slot, metadata = Container.copy(it.metadata) }
    if use then
        local consume = use.consume == nil and 1 or use.consume
        if consume >= 1 then
            if not Container.removeSlot(inv, slot, math.floor(consume)) then return end
        elseif consume > 0 then
            it.metadata = it.metadata or {}
            it.metadata.durability = (it.metadata.durability or 100) - consume * 100
            if it.metadata.durability <= 0.001 then
                Container.removeSlot(inv, slot, 1)
                it.metadata.durability = 100
            end
        end
        if use.hunger then core:AddNeed(src, 'hunger', use.hunger) end
        if use.thirst then core:AddNeed(src, 'thirst', use.thirst) end
        if use.health then TriggerClientEvent('rsg-inventory:client:heal', src, use.health) end
        if use.event then TriggerClientEvent(use.event, src, snapshot) end
        if use.serverEvent then TriggerEvent(use.serverEvent, src, snapshot) end
        Inventory.changed(inv, src)
    end
    local fn = Usable[snapshot.name]
    if fn then
        local ok, err = pcall(fn, src, snapshot)
        if not ok then print(('^1[rsg-inventory] usable item %s failed: %s^0'):format(snapshot.name, err)) end
    end
end

Callback.register('use', function(src, slot)
    slot = int(slot)
    local inv = list[src]
    local item = inv and slot and inv.items[tostring(slot)]
    local def = item and Items[item.name]
    if not def or not Inventory.canAct(src) or Inventory.busy(src) then return false end
    if Hooks.run('usingItem', { source = src, inventoryId = src, item = Container.copy(item), slot = slot }) == false then return view(src) end
    -- Hooks may yield, so read the slot again before touching it.
    if not live(inv) then return false end
    local name = item.name
    item = inv.items[tostring(slot)]
    if not item or item.name ~= name or Items[name] ~= def or Inventory.busy(src) then return view(src) end
    local w = Weapons.current(src)
    if def.weapon then Weapons.toggle(src, slot)
    elseif def.component then Weapons.attach(src, slot)
    elseif w and Items[w.name] and Items[w.name].weapon and Items[w.name].weapon.ammo == item.name then Weapons.reload(src)
    elseif def.container then openBag(src, slot)
    else
        local dur = Inventory.durability(item)
        if dur and dur <= 0 and not Config.UseExpired then
            Inventory.notify(src, 'item_broken')
            return view(src)
        end
        TriggerEvent('rsg-inventory:server:itemUsed', src, item.name, slot, Container.copy(item.metadata))
        if not def.use and not Usable[item.name] then return view(src) end
        if def.use and def.use.time then
            Inventory.pending[src] = { kind = 'use', slot = slot, name = item.name, started = GetGameTimer(), time = def.use.time }
            TriggerClientEvent('rsg-inventory:client:progress', src, { label = def.label, time = def.use.time, anim = def.use.anim, prop = def.use.prop })
        else
            applyUse(src, slot)
        end
    end
    return view(src)
end)

-- The client reports a timed action finished; the server checks the time really passed.
Callback.register('finish', function(src)
    local p = Inventory.pending[src]
    Inventory.pending[src] = nil
    if not p or not Inventory.canAct(src) or GetGameTimer() - p.started < p.time - 500 then return false end
    if p.kind == 'use' then
        local it = list[src].items[tostring(p.slot)]
        if it and it.name == p.name then applyUse(src, p.slot) end
    elseif p.kind == 'craft' then
        Crafting.finish(src, p)
    end
    return view(src)
end)

Callback.register('cancel', function(src)
    Inventory.pending[src] = nil
    return true
end)

Callback.register('give', function(src, d)
    if type(d) ~= 'table' or not Inventory.canAct(src) then return false end
    local inv = list[src]
    local target, slot, count = int(d.target), int(d.slot), int(d.count)
    local item = slot and inv.items[tostring(slot)]
    local _, o = Inventory.other(src)
    if not item or not count or count < 1 or count > item.count or bagLocked(src, o, inv, slot) then return view(src) end
    if not target or target == src or not list[target]
        or GetPlayerRoutingBucket(src) ~= GetPlayerRoutingBucket(target)
        or #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(GetPlayerPed(target))) > 3.0 then
        Inventory.notify(src, 'nobody_near')
    elseif not Container.canAdd(list[target], item.name, count, item.metadata) then
        Inventory.notify(src, 'no_room')
    elseif Hooks.run('swapItems', { source = src, fromInventory = src, toInventory = target, fromType = 'player', toType = 'player',
        fromSlot = slot, item = Container.copy(item), count = count }) ~= false then
        -- Hooks may yield, so check the slot and the target again before moving anything.
        item = inv.items[tostring(slot)]
        local name, metadata = item and item.name, item and Container.copy(item.metadata)
        if not item or count > item.count or not live(inv) or not list[target] or not Container.canAdd(list[target], name, count, metadata) then return view(src) end
        Container.removeSlot(inv, slot, count)
        Container.add(list[target], name, count, metadata)
        Inventory.changed(list[target], src)
        Inventory.changed(inv, src)
        Inventory.commit(inv, list[target])
        Inventory.notify(target, 'received', count, Items[name].label)
        Inventory.log(src, 'give', 'Item given', { { 'Item', name }, { 'Count', count } }, { target = target, count = count })
    end
    return view(src)
end)

-- Downed players and players with their hands up can be searched. SearchJobs can always search.
Callback.register('search', function(src)
    if not Inventory.canAct(src) then return false end
    local pos, bucket = GetEntityCoords(GetPlayerPed(src)), GetPlayerRoutingBucket(src)
    local best, dist = nil, Config.SearchDistance
    for id in pairs(list) do
        if type(id) == 'number' and id ~= src and GetPlayerRoutingBucket(id) == bucket then
            local d = #(pos - GetEntityCoords(GetPlayerPed(id)))
            if d <= dist then best, dist = id, d end
        end
    end
    if not best then
        Inventory.notify(src, 'nobody_near')
        return false
    end
    local function allowed(s)
        local td = core:GetPlayerData(best)
        return list[best] ~= nil and td ~= nil and (td.metadata.dead or Player(best).state.handsup == true or Inventory.hasGroup(s, Config.SearchJobs))
    end
    if not allowed(src) then
        Inventory.notify(src, 'cannot_search')
        return false
    end
    if not hook(src, list[best], 'player') then return false end
    Inventory.close(src)
    Inventory.ui[src] = true
    Inventory.setOpen(src, 'player', best, { entity = GetPlayerPed(best), dist = Config.SearchDistance + 1.5, check = allowed })
    Inventory.notify(best, 'being_searched')
    Inventory.log(src, 'search', 'Player searched', {}, { target = best })
    return view(src)
end)

local lastSync = {} -- src -> time of the last drop sync (a client may ask again after a restart, not in a loop)
RegisterNetEvent('rsg-inventory:server:syncDrops', function()
    local src = source
    local now = GetGameTimer()
    if lastSync[src] and now - lastSync[src] < 5000 then return end
    lastSync[src] = now
    for id, inv in pairs(list) do
        if inv.type == 'drop' then TriggerClientEvent('rsg-inventory:client:drop', src, id, inv.coords) end
    end
end)
AddEventHandler('playerDropped', function() lastSync[source] = nil end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src) lastSync[src] = nil end)
