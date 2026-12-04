local Core = exports['rsg-core']:GetCoreObject()
local uiOpen, drops = false, {}

local function applyNuiFocus(enable)
    uiOpen = enable
    if enable then
        SetNuiFocus(true, true)
        if Config.AllowPushToTalkWhileOpen then SetNuiFocusKeepInput(true) end
    else
        SetNuiFocusKeepInput(false)
        SetNuiFocus(false, false)
    end
end

CreateThread(function()
    while true do
        if uiOpen and Config.AllowPushToTalkWhileOpen then
            Wait(0)
            for group = 0, 2 do
                DisableAllControlActions(group)
                for _, c in ipairs(Config.PushToTalkControls) do EnableControlAction(group, c, true) end
            end
        else
            Wait(250)
        end
    end
end)

local function nearestDrop()
    local pos, best, bestDist = GetEntityCoords(PlayerPedId()), nil, Config.Reach
    for _, d in ipairs(drops) do
        local dist = #(pos - d.coords)
        if dist <= bestDist then best, bestDist = d.id, dist end
    end
    return best
end

local function canUse()
    return LocalPlayer.state.isLoggedIn and not IsPauseMenuActive() and not IsEntityDead(PlayerPedId())
        and not IsNuiFocused()
end

local function close()
    if not uiOpen then return end
    applyNuiFocus(false)
    SendNUIMessage({ action = 'close' })
    TriggerServerEvent('rsg-inventory:server:close')
end

RegisterCommand('inventory', function()
    if canUse() then TriggerServerEvent('rsg-inventory:server:open', nearestDrop()) end
end, false)
RegisterKeyMapping('inventory', 'Open inventory', 'keyboard', Config.OpenKey)

for i = 1, Config.HotbarSlots do
    RegisterCommand('hotbar' .. i, function()
        if canUse() then TriggerServerEvent('rsg-inventory:server:use', i) end
    end, false)
    RegisterKeyMapping('hotbar' .. i, 'Use hotbar slot ' .. i, 'keyboard', tostring(i))
end

-- stop the weapon wheel keys fighting with TAB and the number keys
CreateThread(function()
    while true do
        if LocalPlayer.state.isLoggedIn then
            Wait(0)
            DisableControlAction(0, 37, true)
            for _, c in ipairs({ 157, 158, 160, 164, 165 }) do DisableControlAction(0, c, true) end
        else
            Wait(500)
        end
    end
end)

RegisterNetEvent('rsg-inventory:client:open', function()
    applyNuiFocus(true)
    local strings = {}
    for _, k in ipairs({ 'inventory', 'ground', 'use', 'give', 'amount', 'close' }) do strings[k] = L(k) end
    SendNUIMessage({ action = 'open', strings = strings, items = Core.Shared.Items, hotbar = Config.HotbarSlots })
end)

RegisterNetEvent('rsg-inventory:client:update', function(player, other)
    if uiOpen then SendNUIMessage({ action = 'update', player = player, other = other }) end
end)

RegisterNetEvent('rsg-inventory:client:drops', function(list) drops = list end)

RegisterNetEvent('rsg-inventory:client:heal', function(amount)
    local ped = PlayerPedId()
    SetEntityHealth(ped, math.min(GetEntityMaxHealth(ped), GetEntityHealth(ped) + amount))
end)

RegisterNetEvent('rsg-core:client:playerUnloaded', close)

CreateThread(function()
    while true do
        local wait = 1000
        local pos = GetEntityCoords(PlayerPedId())
        for _, d in ipairs(drops) do
            if #(pos - d.coords) < 15.0 then
                wait = 0
                DrawMarker(2, d.coords.x, d.coords.y, d.coords.z - 0.7, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0,
                    0.2, 0.2, 0.2, 224, 160, 48, 180, true, true, 2, false, nil, nil, false)
            end
        end
        Wait(wait)
    end
end)

RegisterNUICallback('close', function(_, cb) close() cb({}) end)

RegisterNUICallback('move', function(data, cb)
    TriggerServerEvent('rsg-inventory:server:move', data)
    cb({})
end)

RegisterNUICallback('use', function(data, cb)
    close()
    TriggerServerEvent('rsg-inventory:server:use', data.slot)
    cb({})
end)

RegisterNUICallback('give', function(data, cb)
    local me, pos = PlayerId(), GetEntityCoords(PlayerPedId())
    local target, best = nil, Config.Reach
    for _, p in ipairs(GetActivePlayers()) do
        local dist = #(pos - GetEntityCoords(GetPlayerPed(p)))
        if p ~= me and dist <= best then target, best = GetPlayerServerId(p), dist end
    end
    if target then TriggerServerEvent('rsg-inventory:server:give', target, data.slot, data.amount)
    else Core.Functions.Notify(L('nobody_near'), 'error') end
    cb({})
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() and uiOpen then applyNuiFocus(false) end
end)
