local Inv, Open, Stashes, Drops, nextDrop = {}, {}, {}, {}, 0
local core = exports['rsg-core']

MySQL.ready(function()
    MySQL.query('CREATE TABLE IF NOT EXISTS rsg_stashes (id VARCHAR(60) NOT NULL PRIMARY KEY, items LONGTEXT NOT NULL)')
end)

local function container(slots, weight, items)
    return { slots = slots, maxWeight = weight, items = items or {} }
end

-- json turns sparse numeric-looking keys into strings; arrays need converting back.
local function normalise(items)
    local out = {}
    for k, v in pairs(items or {}) do if v then out[tostring(k)] = v end end
    return out
end

local function loadPlayer(src, data)
    Inv[src] = container(Config.Slots, Config.MaxWeight, normalise(data.items))
    if not data.metadata.starter then
        for name, count in pairs(Config.Starter) do Container.add(Inv[src], name, count) end
        core:SetMetadata(src, 'starter', true)
    end
    core:SetItems(src, Inv[src].items)
end

AddEventHandler('rsg-core:server:playerLoaded', loadPlayer)

AddEventHandler('onResourceStart', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, id in ipairs(GetPlayers()) do
        local data = core:GetPlayerData(tonumber(id))
        if data then loadPlayer(tonumber(id), data) end
    end
end)

local function saveStash(id)
    MySQL.update('INSERT INTO rsg_stashes (id, items) VALUES (?, ?) ON DUPLICATE KEY UPDATE items = VALUES(items)',
        { id, json.encode(Stashes[id].items) })
end

local function near(src, coords, dist)
    return #(GetEntityCoords(GetPlayerPed(src)) - coords) <= (dist or 5.0)
end

-- The open stash or drop, closed once the player walks away or changes routing bucket.
local function other(src)
    local o = Open[src]
    if not o then return nil end
    if not near(src, o.coords) or GetPlayerRoutingBucket(src) ~= o.bucket then
        Open[src] = nil
        return nil
    end
    if o.type == 'stash' then return Stashes[o.id], o end
    return Drops[o.id], o
end

local function view(src)
    local c, o = other(src)
    return { player = Inv[src], other = c, otherType = o and o.type or nil }
end

local function openContainer(src, kind, id, coords)
    Open[src] = { type = kind, id = id, coords = coords, bucket = GetPlayerRoutingBucket(src) }
end

-- Loaded and not downed: required for anything that changes an inventory.
local function canAct(src)
    if not Inv[src] then return false end
    local data = core:GetPlayerData(src)
    return data ~= nil and not data.metadata.dead
end

local function notify(src, key)
    TriggerClientEvent('rsg-core:client:notify', src, L(key))
end

local function removeDrop(id)
    Drops[id] = nil
    TriggerClientEvent('rsg-inventory:client:drop', -1, id, false)
end

-- Persist, then redraw everyone looking at the same container.
local function changed(src)
    core:SetItems(src, Inv[src].items)
    local c, o = other(src)
    if o and o.type == 'stash' then saveStash(o.id) end
    if c then
        for who, w in pairs(Open) do
            if w.type == o.type and w.id == o.id and who ~= src then TriggerClientEvent('rsg-inventory:client:refresh', who, view(who)) end
        end
        if o.type == 'drop' and not next(c.items) then removeDrop(o.id) end
    end
end

local function createDrop(src, slot, count)
    local item = Inv[src].items[tostring(slot)]
    if not item then return false end
    local name = item.name
    if not Container.removeSlot(Inv[src], slot, count) then return false end
    nextDrop = nextDrop + 1
    local id, coords = nextDrop, GetEntityCoords(GetPlayerPed(src))
    Drops[id] = container(Config.Slots, 1000000)
    Drops[id].coords, Drops[id].bucket = coords, GetPlayerRoutingBucket(src)
    Drops[id].items['1'] = { name = name, count = count }
    TriggerClientEvent('rsg-inventory:client:drop', -1, id, coords)
    SetTimeout(Config.DropLifetime * 1000, function() if Drops[id] then removeDrop(id) end end)
    changed(src)
    return true
end

Callback.register('open', function(src, dropId)
    if not canAct(src) then return false end
    Open[src] = nil
    local drop = Drops[dropId]
    if drop and drop.bucket == GetPlayerRoutingBucket(src) and near(src, drop.coords, Config.DropDistance + 1.0) then
        openContainer(src, 'drop', dropId, drop.coords)
    end
    return view(src)
end)

Callback.register('move', function(src, d)
    if type(d) ~= 'table' or not canAct(src) then return false end
    local c = other(src)
    local from = d.from == 'other' and c or (d.from == 'player' and Inv[src])
    local to = d.to == 'other' and c or (d.to == 'player' and Inv[src])
    if from and to and Container.move(from, math.tointeger(d.a), to, math.tointeger(d.b), math.tointeger(d.count)) then changed(src) end
    return view(src)
end)

Callback.register('drop', function(src, d)
    if type(d) ~= 'table' or not canAct(src) then return false end
    createDrop(src, math.tointeger(d.slot), math.tointeger(d.count))
    return view(src)
end)

Callback.register('use', function(src, slot)
    slot = math.tointeger(slot)
    local item = Inv[src] and slot and Inv[src].items[tostring(slot)]
    local def = item and Items[item.name]
    if not def or not canAct(src) then return false end
    TriggerEvent('rsg-inventory:server:itemUsed', src, item.name, slot)
    if not def.use then return view(src) end
    if not Container.removeSlot(Inv[src], slot, 1) then return false end
    if def.use.hunger then core:AddNeed(src, 'hunger', def.use.hunger) end
    if def.use.thirst then core:AddNeed(src, 'thirst', def.use.thirst) end
    if def.use.health then TriggerClientEvent('rsg-inventory:client:heal', src, def.use.health) end
    changed(src)
    return view(src)
end)

Callback.register('give', function(src, d)
    if type(d) ~= 'table' or not canAct(src) then return false end
    local target, slot, count = math.tointeger(d.target), math.tointeger(d.slot), math.tointeger(d.count)
    local item = slot and Inv[src].items[tostring(slot)]
    if not item or not count or count < 1 or count > item.count then return false end
    if not target or target == src or not Inv[target]
        or GetPlayerRoutingBucket(src) ~= GetPlayerRoutingBucket(target)
        or #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(GetPlayerPed(target))) > 3.0 then
        notify(src, 'nobody_near')
    elseif not Container.add(Inv[target], item.name, count) then
        notify(src, 'no_room')
    else
        Container.removeSlot(Inv[src], slot, count)
        core:SetItems(target, Inv[target].items)
        if Open[target] then TriggerClientEvent('rsg-inventory:client:refresh', target, view(target)) end
        changed(src)
    end
    return view(src)
end)

RegisterNetEvent('rsg-inventory:server:close', function() Open[source] = nil end)

AddEventHandler('rsg-core:server:playerUnloaded', function(src) Inv[src], Open[src] = nil, nil end)

RegisterNetEvent('rsg-inventory:server:syncDrops', function()
    for id, d in pairs(Drops) do TriggerClientEvent('rsg-inventory:client:drop', source, id, d.coords) end
end)

-- Server exports for other resources.
exports('AddItem', function(src, name, count)
    if not Inv[src] or not Container.add(Inv[src], name, count) then return false end
    core:SetItems(src, Inv[src].items)
    return true
end)
exports('RemoveItem', function(src, name, count)
    if not Inv[src] or not Container.remove(Inv[src], name, count) then return false end
    core:SetItems(src, Inv[src].items)
    return true
end)
exports('GetItemCount', function(src, name) return Inv[src] and Container.count(Inv[src], name) or 0 end)

-- Callers must check the player is allowed to open this stash.
exports('OpenStash', function(src, id)
    if not Inv[src] or type(id) ~= 'string' or #id > 60 then return false end
    if not Stashes[id] then
        local raw = MySQL.scalar.await('SELECT items FROM rsg_stashes WHERE id = ?', { id })
        Stashes[id] = Stashes[id] or container(Config.StashSlots, Config.StashWeight, normalise(raw and json.decode(raw)))
    end
    openContainer(src, 'stash', id, GetEntityCoords(GetPlayerPed(src)))
    TriggerClientEvent('rsg-inventory:client:show', src, view(src))
    return true
end)

RegisterCommand('giveitem', function(src, a)
    local id, count = tonumber(a[1]), math.tointeger(tonumber(a[3] or 1))
    local ok = id and Inv[id] and count and Container.add(Inv[id], a[2], count)
    if ok then core:SetItems(id, Inv[id].items) end
    local msg = ok and L('done') or L('usage', '/giveitem [id] [item] [count]')
    if src == 0 then print(msg) else TriggerClientEvent('rsg-core:client:notify', src, msg) end
end, true)
