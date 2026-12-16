local Drops, open = {}, false
-- Cached: calling the export every frame would copy all the player data each time.
local loggedIn = GetResourceState('rsg-core') == 'started' and exports['rsg-core']:GetPlayerData() ~= nil
AddEventHandler('rsg-core:client:dataChanged', function(data) loggedIn = data ~= nil end)

local function labels()
    local t = {}
    for name, def in pairs(Items) do t[name] = { label = def.label, weight = def.weight, stack = def.stack, image = def.image or (name .. '.webp') } end
    return t
end

local function show(data)
    if not data then return end
    open = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = data, items = labels(), locale = LocaleTable() })
end

local function nearestDrop()
    local pos, best, dist = GetEntityCoords(PlayerPedId()), nil, Config.DropDistance
    for id, coords in pairs(Drops) do
        local d = #(pos - coords)
        if d <= dist then best, dist = id, d end
    end
    return best
end

local function ready()
    return loggedIn and not IsEntityDead(PlayerPedId())
end

RegisterCommand('inventory', function()
    if not open and ready() and not IsPauseMenuActive() then show(Callback.await('open', nearestDrop())) end
end, false)
RegisterKeyMapping('inventory', L('open_inventory'), 'keyboard', 'TAB')

for i = 1, Config.HotbarSlots do
    RegisterCommand('hotbar' .. i, function()
        if not open and ready() then Callback.await('use', i) end
    end, false)
    RegisterKeyMapping('hotbar' .. i, L('hotbar') .. ' ' .. i, 'keyboard', tostring(i))
end

RegisterNetEvent('rsg-inventory:client:show', show)
RegisterNetEvent('rsg-inventory:client:refresh', function(data)
    if open then SendNUIMessage({ action = 'update', data = data }) end
end)
RegisterNetEvent('rsg-inventory:client:drop', function(id, coords) Drops[id] = coords or nil end)
RegisterNetEvent('rsg-inventory:client:heal', function(amount)
    local ped = PlayerPedId()
    SetEntityHealth(ped, math.min(GetEntityMaxHealth(ped), GetEntityHealth(ped) + amount))
end)

local function nearestPlayer()
    local me, pos, best, dist = PlayerId(), GetEntityCoords(PlayerPedId()), nil, 2.5
    for _, p in ipairs(GetActivePlayers()) do
        if p ~= me then
            local d = #(pos - GetEntityCoords(GetPlayerPed(p)))
            if d <= dist then best, dist = GetPlayerServerId(p), d end
        end
    end
    return best
end

for _, name in ipairs({ 'move', 'drop', 'use', 'give' }) do
    RegisterNUICallback(name, function(data, cb)
        if name == 'give' then data.target = nearestPlayer() end
        if name == 'use' then data = data.slot end
        cb({ data = Callback.await(name, data) })
    end)
end

RegisterNUICallback('close', function(_, cb)
    open = false
    SetNuiFocus(false, false)
    TriggerServerEvent('rsg-inventory:server:close')
    cb({})
end)

CreateThread(function()
    TriggerServerEvent('rsg-inventory:server:syncDrops')
    while true do
        local sleep = 1000
        local pos = GetEntityCoords(PlayerPedId())
        for _, c in pairs(Drops) do
            if #(pos - c) < 15.0 then
                sleep = 0
                DrawMarker(20, c.x, c.y, c.z - 0.7, 0, 0, 0, 180.0, 0, 0, 0.25, 0.25, 0.25, 245, 158, 11, 180, true, true, 2, false, nil, nil, false)
            end
        end
        -- Keep the game's weapon keys from firing alongside the hotbar.
        if loggedIn then
            sleep = 0
            for control = 157, 165 do DisableControlAction(0, control, true) end
        end
        Wait(sleep)
    end
end)
