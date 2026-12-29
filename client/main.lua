Client = { open = false, busy = false, drops = {} }
Items = {} -- filled by the server (rsg_items table)
local metaLabels = {}
-- Cached: calling the export every frame would copy all the player data each time.
local loggedIn = GetResourceState('rsg-core') == 'started' and exports['rsg-core']:GetPlayerData() ~= nil
AddEventHandler('rsg-core:client:dataChanged', function(data) loggedIn = data ~= nil end)
function Client.loggedIn() return loggedIn end

-- Only what the UI needs: no functions or vectors.
local function defs()
    local t = {}
    for name, d in pairs(Items) do
        local buttons
        for i, b in ipairs(d.buttons or {}) do buttons = buttons or {} buttons[i] = b.label end
        t[name] = { label = d.label, weight = d.weight, stack = d.stack, image = d.image or (name .. '.webp'), description = d.description,
            degrade = d.degrade, category = d.category, rarity = d.rarity, usable = (d.use or d.weapon or d.component or d.container) and true or nil, weapon = d.weapon and true or nil,
            container = d.container and true or nil, buttons = buttons }
    end
    return t
end

local function init()
    SendNUIMessage({ action = 'init', items = defs(), locale = LocaleTable(), meta = metaLabels, imagePath = Config.ImagePath, hotbar = Config.HotbarSlots })
end
RegisterNUICallback('ready', function(_, cb) init() cb({}) end)

-- The server sends the item definitions when it has loaded them and whenever an admin changes one.
RegisterNetEvent('rsg-inventory:client:items', function(list)
    Items = type(list) == 'table' and list or {}
    init()
end)
CreateThread(function()
    Wait(500)
    TriggerServerEvent('rsg-inventory:server:requestItems')
end)

-- Push-to-talk keeps working while the inventory has focus; every other game control is blocked.
local uiFocus = false
local function applyNuiFocus(enable)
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
        -- Dying closes the inventory.
        if Client.open and IsEntityDead(PlayerPedId()) then Client.close() end
        if uiFocus and Config.AllowPushToTalkWhileOpen then
            Wait(0)
            DisableAllControlActions(0)
            DisableAllControlActions(1)
            DisableAllControlActions(2)
            for _, c in ipairs(Config.PushToTalkControls) do
                EnableControlAction(0, c, true)
                EnableControlAction(1, c, true)
                EnableControlAction(2, c, true)
            end
        else
            Wait(250)
        end
    end
end)

local statusRun = 0 -- only the newest status loop keeps running

-- The bar above the inventory: who you are, how you are doing and your money.
local function status()
    local d = exports['rsg-core']:GetPlayerData()
    if not d then return nil end
    local ped = PlayerPedId()
    local ci, money, m = d.charinfo or {}, d.money or {}, d.metadata or {}
    local max = math.max(101, GetEntityMaxHealth(ped))
    return {
        id = GetPlayerServerId(PlayerId()), name = ('%s %s'):format(ci.firstname or '', ci.lastname or ''), job = d.job and d.job.label or nil,
        health = math.floor(math.max(0, math.min(100, (GetEntityHealth(ped) - 100) / (max - 100) * 100)) + 0.5),
        armour = GetPedArmour(ped), hunger = tonumber(m.hunger) or 0, thirst = tonumber(m.thirst) or 0,
        cash = money.cash or 0, bank = money.bank or 0,
    }
end

local function show(data)
    if not data or not data.player then return end
    local first = not Client.open
    Client.open, uiFocus = true, true
    applyNuiFocus(true)
    local now = status()
    SendNUIMessage({ action = 'open', data = data, status = now })
    if not first then return end
    statusRun = statusRun + 1
    local run = statusRun
    CreateThread(function()
        local last = json.encode(now)
        while Client.open and run == statusRun do
            Wait(1000)
            local s = Client.open and run == statusRun and status()
            local key = s and json.encode(s)
            if key and key ~= last then
                last = key
                SendNUIMessage({ action = 'status', status = s })
            end
        end
    end)
end

-- While a text box has the cursor the game gets no keys, so typing cannot raise your hands or lock your car.
RegisterNUICallback('typing', function(data, cb)
    cb({})
    if uiFocus and Config.AllowPushToTalkWhileOpen then SetNuiFocusKeepInput(not (data and data.on == true)) end
end)

local function closed()
    if not Client.open then return end
    Client.open, uiFocus = false, false
    applyNuiFocus(false)
    TriggerServerEvent('rsg-inventory:server:close')
    if Client.trunk then
        SetVehicleDoorShut(Client.trunk, 5, false)
        Client.trunk = nil
    end
end

function Client.close()
    if not Client.open then return end
    SendNUIMessage({ action = 'close' })
    closed()
end

local function ready()
    return loggedIn and not IsEntityDead(PlayerPedId()) and not IsPauseMenuActive() and not Client.busy
end
Client.ready = ready

-- For the keys: while another script's page is open, a typed letter or number still reaches the key bindings.
function Client.keysFree() return not Client.open and not IsNuiFocused() and not LocalPlayer.state.gizmoActive end

-- Picks what the inventory key opens next to the player inventory.
local function trunkVehicle(pos)
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        if #(pos - GetEntityCoords(veh)) < 6.0 and NetworkGetEntityIsNetworked(veh) then
            local bone = GetEntityBoneIndexByName(veh, 'boot')
            local at
            if bone ~= -1 then at = GetWorldPositionOfEntityBone(veh, bone)
            else
                local min = GetModelDimensions(GetEntityModel(veh))
                at = GetOffsetFromEntityInWorldCoords(veh, 0.0, min.y, 0.0)
            end
            if #(pos - at) <= 1.6 then return veh end
        end
    end
end

local function nearest(points, pos, dist)
    for i, p in ipairs(points) do if #(pos - p) <= dist then return i end end
end

local function context()
    local ped = PlayerPedId()
    local pos = GetEntityCoords(ped)
    if IsPedInAnyVehicle(ped, false) then return { kind = 'glovebox' } end
    local drop = Client.nearestDrop(pos)
    if drop then return { kind = 'drop', id = drop } end
    for id, s in pairs(Config.Stashes) do
        if s.coords and #(pos - s.coords) <= (s.radius or 2.0) then return { kind = 'stash', id = id } end
    end
    for key, shop in pairs(Config.Shops) do
        local i = nearest(shop.locations, pos, Config.ShopDistance)
        if i then return { kind = 'shop', id = key, index = i } end
    end
    for key, bench in pairs(Config.Crafting) do
        local i = nearest(bench.locations, pos, Config.CraftDistance)
        if i then return { kind = 'crafting', id = key, index = i } end
    end
    local veh = trunkVehicle(pos)
    if veh then return { kind = 'trunk', netId = NetworkGetNetworkIdFromEntity(veh) } end
    for _, model in ipairs(Config.Dumpsters) do
        local obj = GetClosestObjectOfType(pos.x, pos.y, pos.z, 1.5, GetHashKey(model), false, false, false)
        if obj ~= 0 then return { kind = 'dumpster', coords = GetEntityCoords(obj) } end
    end
    return {}
end

RegisterCommand('inventory', function()
    if Client.keysFree() and ready() then show(Callback.await('open', context())) end
end, false)
RegisterKeyMapping('inventory', L('open_inventory'), 'keyboard', 'TAB')

local function playerItems()
    local d = exports['rsg-core']:GetPlayerData()
    return d and d.items or {}
end

local function flashHotbar()
    SendNUIMessage({ action = 'hotbar', items = playerItems() })
end

for i = 1, Config.HotbarSlots do
    RegisterCommand('hotbar' .. i, function()
        if Client.keysFree() and ready() then
            Client.reportShots()
            Callback.await('use', i)
            flashHotbar()
        end
    end, false)
    RegisterKeyMapping('hotbar' .. i, L('hotbar') .. ' ' .. i, 'keyboard', tostring(i))
end

RegisterCommand('showhotbar', function() if Client.keysFree() and loggedIn then flashHotbar() end end, false)
RegisterKeyMapping('showhotbar', L('show_hotbar'), 'keyboard', Config.HotbarKey)

RegisterCommand('search', function()
    if not Client.open and ready() then show(Callback.await('search')) end
end, false)

-- Raised hands let other players search you.
local handsUp = false
RegisterCommand('handsup', function()
    local ped = PlayerPedId()
    if not Client.keysFree() or not loggedIn or IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) then return end
    handsUp = not handsUp
    if handsUp then
        RequestAnimDict('missminuteman_1ig_2')
        local t = GetGameTimer() + 1000
        while not HasAnimDictLoaded('missminuteman_1ig_2') and GetGameTimer() < t do Wait(0) end
        TaskPlayAnim(ped, 'missminuteman_1ig_2', 'handsup_base', 8.0, 8.0, -1, 50, 0, false, false, false)
    else
        StopAnimTask(ped, 'missminuteman_1ig_2', 'handsup_base', 1.0)
    end
    LocalPlayer.state:set('handsup', handsUp, true)
end, false)
if Config.HandsUpKey ~= '' then RegisterKeyMapping('handsup', L('hands_up'), 'keyboard', Config.HandsUpKey) end

CreateThread(function()
    while true do
        Wait(500)
        -- Hands drop if the animation stops for any reason.
        if handsUp and not IsEntityPlayingAnim(PlayerPedId(), 'missminuteman_1ig_2', 'handsup_base', 3) then
            handsUp = false
            LocalPlayer.state:set('handsup', false, true)
        end
    end
end)

RegisterNetEvent('rsg-inventory:client:show', show)
RegisterNetEvent('rsg-inventory:client:close', Client.close)
RegisterNetEvent('rsg-inventory:client:refresh', function(data)
    if Client.open then SendNUIMessage({ action = 'update', data = data }) end
end)
RegisterNetEvent('rsg-inventory:client:heal', function(amount)
    local ped = PlayerPedId()
    SetEntityHealth(ped, math.min(GetEntityMaxHealth(ped), GetEntityHealth(ped) + amount))
end)
RegisterNetEvent('rsg-inventory:client:trunk', function(netId)
    if not netId then
        if Client.trunk then SetVehicleDoorShut(Client.trunk, 5, false) Client.trunk = nil end
        return
    end
    local veh = NetToVeh(netId)
    if veh ~= 0 then
        SetVehicleDoorOpen(veh, 5, false, false)
        Client.trunk = veh
    end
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

for _, name in ipairs({ 'move', 'drop', 'use', 'give', 'detach', 'sort' }) do
    RegisterNUICallback(name, function(data, cb)
        if name == 'give' then data.target = nearestPlayer() end
        if name == 'use' or name == 'detach' then
            data = data.slot
            Client.reportShots()
        end
        local it = name == 'use' and playerItems()[tostring(data)]
        local res = Callback.await(name, data)
        cb({ data = res })
        -- Bags open their own view, so they never close it.
        local def = it and Items[it.name]
        if res and def and not def.container then
            local close = def.close
            if close == nil then close = Config.CloseOnUse end
            if close then Client.close() end
        end
    end)
end

-- The gun workbench. Without an action it only asks what is there.
RegisterNUICallback('bench', function(data, cb)
    if data.action then Client.reportShots() end
    cb(Callback.await('bench', data) or {})
end)

RegisterNUICallback('craft', function(data, cb)
    Callback.await('craft', data)
    cb({})
end)

-- Custom item buttons fire the client event set in the item's buttons.
RegisterNUICallback('button', function(data, cb)
    local items = playerItems()
    local it = items[tostring(data.slot)]
    local def = it and Items[it.name]
    local b = def and def.buttons and def.buttons[tonumber(data.index)]
    if b and b.event then TriggerEvent(b.event, { slot = tonumber(data.slot), name = it.name, count = it.count, metadata = it.metadata }) end
    cb({})
end)

RegisterNUICallback('close', function(_, cb)
    closed()
    cb({})
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and uiFocus then applyNuiFocus(false) end
end)

-- Item notices ("+2 Water") while the inventory is closed: the new totals are compared with the last ones.
local function totals(items)
    local out = {}
    for _, it in pairs(items or {}) do out[it.name] = (out[it.name] or 0) + it.count end
    return out
end
local known
do
    local d = GetResourceState('rsg-core') == 'started' and exports['rsg-core']:GetPlayerData()
    if d then known = totals(d.items) end
end
AddEventHandler('rsg-core:client:dataChanged', function(data)
    if not data then known = nil return end
    local now = totals(data.items)
    if known and Config.ItemAlerts and not Client.open then
        local changes = {}
        for name, n in pairs(now) do
            if n ~= (known[name] or 0) then changes[#changes + 1] = { name = name, diff = n - (known[name] or 0) } end
        end
        for name, n in pairs(known) do
            if not now[name] then changes[#changes + 1] = { name = name, diff = -n } end
        end
        if #changes > 0 then SendNUIMessage({ action = 'changes', changes = changes }) end
    end
    known = now
end)

-- Client exports.
exports('GetPlayerItems', playerItems)
exports('GetItemLabel', function(name) return Items[name] and Items[name].label end)
exports('GetItemCount', function(name, metadata)
    local n = 0
    for _, it in pairs(playerItems()) do
        local ok = it.name == name
        if ok and type(metadata) == 'table' then
            for k, v in pairs(metadata) do if not it.metadata or it.metadata[k] ~= v then ok = false end end
        end
        if ok then n = n + it.count end
    end
    return n
end)
exports('Search', function(kind, name)
    local out, n = {}, 0
    for slot, it in pairs(playerItems()) do
        if it.name == name then
            n = n + it.count
            out[#out + 1] = { slot = tonumber(slot), name = it.name, count = it.count, metadata = it.metadata }
        end
    end
    return kind == 'count' and n or out
end)
-- kind: 'stash' (registered stash id), 'shop' or 'crafting' (key; the player must be at one of its locations).
exports('OpenInventory', function(kind, id)
    if Client.open or not ready() then return false end
    local data
    if kind == 'stash' then data = Callback.await('openStash', id)
    else
        local cfg = kind == 'shop' and Config.Shops[id] or Config.Crafting[id]
        local index = cfg and nearest(cfg.locations, GetEntityCoords(PlayerPedId()), kind == 'shop' and Config.ShopDistance or Config.CraftDistance)
        if not index then return false end
        data = Callback.await('open', { kind = kind, id = id, index = index })
    end
    show(data)
    return data ~= false
end)
exports('CloseInventory', Client.close)
exports('IsOpen', function() return Client.open end)
-- Shows a metadata key in item tooltips: DisplayMetadata('plate', 'Plate') or DisplayMetadata({ plate = 'Plate' }).
exports('DisplayMetadata', function(key, label)
    if type(key) == 'table' then for k, v in pairs(key) do metaLabels[k] = v end else metaLabels[key] = label end
    init()
end)
