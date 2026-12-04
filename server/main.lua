local Core = exports['rsg-core']:GetCoreObject()
local Items = Core.Shared.Items
local stashes, drops, open, cooldown = {}, {}, {}, {}
local nextDrop = 0

local function getPlayer(src) return Core.Functions.GetPlayer(src) end
local function notify(src, key, kind) Core.Functions.Notify(src, L(key), kind or 'error') end

local function playerContainer(src)
    local player = getPlayer(src)
    if not player then return nil end
    return { items = player.PlayerData.items or {}, slots = Config.PlayerSlots, maxWeight = Config.PlayerMaxWeight }, player
end

local function saveStash(id)
    local s = stashes[id]
    MySQL.prepare('INSERT INTO rsg_stashes (id, items) VALUES (?, ?) ON DUPLICATE KEY UPDATE items = VALUES(items)',
        { id, json.encode(s.items) })
end

local function otherContainer(ref)
    if not ref then return nil end
    if ref.type == 'stash' then return stashes[ref.id] end
    return drops[ref.id]
end

local function inReach(src, coords)
    return not coords or #(GetEntityCoords(GetPlayerPed(src)) - coords) <= Config.Reach + 1.0
end

local function payload(c, title)
    return { items = c.items, slots = c.slots, maxWeight = c.maxWeight, title = title }
end

local function refresh(src)
    local c = playerContainer(src)
    if not c then return end
    local ref = open[src]
    local other = otherContainer(ref)
    TriggerClientEvent('rsg-inventory:client:update', src, payload(c, L('inventory')),
        other and payload(other, ref.type == 'stash' and other.label or L('ground')) or nil)
end

local function savePlayer(player, c)
    player.Functions.SetPlayerData('items', c.items)
end

local function syncDrops(target)
    local list = {}
    for id, d in pairs(drops) do list[#list + 1] = { id = id, coords = d.coords } end
    TriggerClientEvent('rsg-inventory:client:drops', target or -1, list)
end

local function refreshViewers(ref)
    for src, r in pairs(open) do
        if r and r.type == ref.type and r.id == ref.id then refresh(src) end
    end
end

local function removeDrop(id)
    drops[id] = nil
    for src, r in pairs(open) do
        if r and r.type == 'drop' and r.id == id then
            open[src] = false
            refresh(src)
        end
    end
    syncDrops()
end

-- Exports -------------------------------------------------------------------

exports('AddItem', function(src, name, amount, info, slot)
    local c, player = playerContainer(src)
    if not c then return false, 'invalid' end
    local ok, reason = Container.add(c, Items, name, amount or 1, info, slot)
    if ok then savePlayer(player, c) refresh(src) end
    return ok, reason
end)

exports('RemoveItem', function(src, name, amount, slot)
    local c, player = playerContainer(src)
    if not c then return false end
    local ok = Container.remove(c, name, amount or 1, slot)
    if ok then savePlayer(player, c) refresh(src) end
    return ok
end)

exports('GetItemCount', function(src, name)
    local c = playerContainer(src)
    return c and Container.count(c, name) or 0
end)

exports('HasItem', function(src, name, amount)
    local c = playerContainer(src)
    return c ~= nil and Container.count(c, name) >= (amount or 1)
end)

exports('CanCarryItem', function(src, name, amount)
    local c = playerContainer(src)
    if not c then return false end
    local test = { items = json.decode(json.encode(c.items)), slots = c.slots, maxWeight = c.maxWeight }
    return (Container.add(test, Items, name, amount or 1))
end)

-- Server only: the calling resource decides who may open which stash.
exports('OpenStash', function(src, id, options)
    if not getPlayer(src) or type(id) ~= 'string' or #id > 60 then return false end
    options = options or {}
    if not stashes[id] then
        local saved = MySQL.scalar.await('SELECT items FROM rsg_stashes WHERE id = ?', { id })
        -- another caller may have loaded it while we waited
        stashes[id] = stashes[id] or {
            items = saved and json.decode(saved) or {},
            slots = options.slots or 50,
            maxWeight = options.maxWeight or 100000,
            label = options.label or id,
        }
    end
    open[src] = { type = 'stash', id = id, coords = options.coords or GetEntityCoords(GetPlayerPed(src)) }
    TriggerClientEvent('rsg-inventory:client:open', src)
    refresh(src)
    return true
end)

-- Client requests -----------------------------------------------------------

RegisterNetEvent('rsg-inventory:server:open', function(dropId)
    local src = source
    if not getPlayer(src) then return end
    local drop = drops[dropId]
    open[src] = (drop and inReach(src, drop.coords)) and { type = 'drop', id = dropId } or false
    TriggerClientEvent('rsg-inventory:client:open', src)
    refresh(src)
end)

RegisterNetEvent('rsg-inventory:server:close', function() open[source] = nil end)

local function createDrop(src)
    nextDrop = nextDrop + 1
    drops[nextDrop] = { items = {}, slots = Config.DropSlots, maxWeight = Config.DropMaxWeight,
                        coords = GetEntityCoords(GetPlayerPed(src)),
                        expires = os.time() + Config.DropLifetime * 60 }
    return nextDrop
end

RegisterNetEvent('rsg-inventory:server:move', function(data)
    local src = source
    local inv, player = playerContainer(src)
    if not inv or type(data) ~= 'table' or open[src] == nil then return end
    local fromOther, toOther = data.from == 'other', data.to == 'other'
    local ref = open[src]
    local createdDrop = false

    -- dragging to an empty "ground" panel creates a drop
    if not ref and toOther and not fromOther then
        ref = { type = 'drop', id = createDrop(src) }
        open[src], createdDrop = ref, true
    end

    local other = otherContainer(ref)
    if (fromOther or toOther) and (not other or not inReach(src, ref.coords or other.coords)) then return refresh(src) end

    local from = fromOther and other or inv
    local to = toOther and other or inv
    local toSlot = tonumber(data.toSlot)
    if createdDrop then toSlot = 1 end
    local ok, reason = Container.move(from, to, Items, tonumber(data.fromSlot), toSlot, tonumber(data.amount))

    if not ok then
        if createdDrop then drops[ref.id] = nil; open[src] = false end
        if reason == 'too_heavy' then notify(src, 'too_heavy') end
        return refresh(src)
    end

    savePlayer(player, inv)
    if fromOther or toOther then
        if ref.type == 'stash' then
            saveStash(ref.id)
            player.Functions.Save() -- keep both sides of the transfer in step
        end
        if createdDrop then syncDrops() end
        if ref.type == 'drop' and #other.items == 0 then removeDrop(ref.id) else refreshViewers(ref) end
    end
    refresh(src)
end)

RegisterNetEvent('rsg-inventory:server:use', function(slot)
    local src = source
    local c = playerContainer(src)
    if not c or GetGameTimer() < (cooldown[src] or 0) then return end
    cooldown[src] = GetGameTimer() + 1000
    local item = Container.get(c, tonumber(slot))
    if item and Items[item.name] and Items[item.name].useable then Core.Functions.UseItem(src, item) end
end)

RegisterNetEvent('rsg-inventory:server:give', function(target, slot, amount)
    local src = source
    target, slot, amount = tonumber(target), tonumber(slot), tonumber(amount)
    local from, player = playerContainer(src)
    local to, receiver = playerContainer(target)
    if not from or not to or src == target then return end
    if GetPlayerRoutingBucket(src) ~= GetPlayerRoutingBucket(target)
        or not inReach(src, GetEntityCoords(GetPlayerPed(target))) then return notify(src, 'nobody_near') end
    local item = Container.get(from, slot)
    if not item or not Container.isCount(amount) or amount > item.amount then return end
    local name, info = item.name, item.info
    if not Container.add(to, Items, name, amount, info) then return notify(src, 'cannot_carry') end
    Container.remove(from, name, amount, slot)
    savePlayer(player, from)
    savePlayer(receiver, to)
    refresh(src)
    refresh(target)
    notify(target, 'received', 'success')
end)

-- Starter useable items -----------------------------------------------------

local function consumable(name, effect)
    Core.Functions.CreateUseableItem(name, function(src, item)
        if exports['rsg-inventory']:RemoveItem(src, name, 1, item.slot) then effect(src) end
    end)
end

local function restore(src, key)
    local player = getPlayer(src)
    player.Functions.SetMetaData(key, math.min(100, (player.PlayerData.metadata[key] or 0) + 30))
    notify(src, key .. '_restored', 'success')
end

consumable('water', function(src) restore(src, 'thirst') end)
consumable('bread', function(src) restore(src, 'hunger') end)
consumable('bandage', function(src) TriggerClientEvent('rsg-inventory:client:heal', src, 25) end)

-- Lifecycle -----------------------------------------------------------------

MySQL.ready(function()
    if not Config.AutoCreateTables then return end
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS rsg_stashes (
            id VARCHAR(60) NOT NULL,
            items LONGTEXT NOT NULL,
            PRIMARY KEY (id)
        )
    ]])
end)

AddEventHandler('rsg-core:server:playerLoaded', function(src) syncDrops(src) end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src) open[src], cooldown[src] = nil, nil end)

CreateThread(function()
    while true do
        Wait(60000)
        for id, d in pairs(drops) do
            if os.time() >= d.expires then removeDrop(id) end
        end
    end
end)
