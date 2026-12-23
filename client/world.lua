-- Ground drops, shop and bench blips, and markers at stashes, shops and benches.
local drops, blips = Client.drops, {}

function Client.nearestDrop(pos)
    local best, dist = nil, Config.DropDistance
    for id, d in pairs(drops) do
        local away = #(pos - d.coords)
        if away <= dist then best, dist = id, away end
    end
    return best
end

local function removeProp(d)
    if d.obj and DoesEntityExist(d.obj) then DeleteEntity(d.obj) end
    d.obj = nil
end

local function spawnProp(d)
    local model = GetHashKey(Config.DropModel)
    if not IsModelInCdimage(model) then return end
    RequestModel(model)
    local t = GetGameTimer() + 2000
    while not HasModelLoaded(model) and GetGameTimer() < t do Wait(0) end
    if not HasModelLoaded(model) then return end
    d.obj = CreateObject(model, d.coords.x, d.coords.y, d.coords.z - 0.9, false, false, false)
    PlaceObjectOnGroundProperly(d.obj)
    FreezeEntityPosition(d.obj, true)
    SetEntityCollision(d.obj, false, false)
    SetModelAsNoLongerNeeded(model)
end

RegisterNetEvent('rsg-inventory:client:drop', function(id, coords)
    if drops[id] then removeProp(drops[id]) end
    drops[id] = coords and { coords = coords } or nil
end)

local function allowed(groups, job)
    if not groups then return true end
    local min = job and groups[job.name]
    return min ~= nil and (job.grade or 0) >= min
end

local function addBlips()
    for _, list in ipairs({ Config.Shops, Config.Crafting }) do
        for _, place in pairs(list) do
            if place.blip then
                for _, loc in ipairs(place.locations) do
                    local b = AddBlipForCoord(loc.x, loc.y, loc.z)
                    SetBlipSprite(b, place.blip.sprite)
                    SetBlipColour(b, place.blip.colour or 0)
                    SetBlipScale(b, place.blip.scale or 0.8)
                    SetBlipAsShortRange(b, true)
                    BeginTextCommandSetBlipName('STRING')
                    AddTextComponentSubstringPlayerName(place.label)
                    EndTextCommandSetBlipName(b)
                    blips[#blips + 1] = b
                end
            end
        end
    end
end

-- Points the player may open, for markers and help text. Only made again when the job or grade changes: the record changes with
-- every dollar and every item.
local points, builtFor = {}, nil
local function buildPoints(data)
    local job = data and data.job
    local key = job and ('%s:%s'):format(job.name, job.grade) or ''
    if key == builtFor then return end
    points, builtFor = {}, key
    for _, s in pairs(Config.Stashes) do
        if s.coords and allowed(s.groups, job) then points[#points + 1] = { coords = s.coords, label = s.label, radius = s.radius or 2.0 } end
    end
    for _, list in ipairs({ { Config.Shops, Config.ShopDistance }, { Config.Crafting, Config.CraftDistance } }) do
        for _, place in pairs(list[1]) do
            if allowed(place.groups, job) then
                for _, loc in ipairs(place.locations) do points[#points + 1] = { coords = loc, label = place.label, radius = list[2] } end
            end
        end
    end
end
AddEventHandler('rsg-core:client:dataChanged', function(data) if data then buildPoints(data) end end)

local function help(text)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayHelp(0, false, false, -1)
end

CreateThread(function()
    addBlips()
    buildPoints(exports['rsg-core']:GetPlayerData())
    TriggerServerEvent('rsg-inventory:server:syncDrops')
    while true do
        local sleep = 1000
        local pos = GetEntityCoords(PlayerPedId())
        for _, d in pairs(drops) do
            local away = #(pos - d.coords)
            if Config.DropModel and away < 50.0 then
                if not d.obj then spawnProp(d) end
            elseif d.obj then removeProp(d) end
            if not d.obj and away < 15.0 then
                sleep = 0
                DrawMarker(20, d.coords.x, d.coords.y, d.coords.z - 0.7, 0, 0, 0, 180.0, 0, 0, 0.25, 0.25, 0.25, 245, 158, 11, 180, true, true, 2, false, nil, nil, false)
            end
        end
        for _, p in ipairs(points) do
            local away = #(pos - p.coords)
            if away < 10.0 then
                sleep = 0
                DrawMarker(2, p.coords.x, p.coords.y, p.coords.z + 0.2, 0, 0, 0, 0, 0, 0, 0.2, 0.2, 0.2, 245, 158, 11, 160, false, true, 2, false, nil, nil, false)
                if away <= p.radius and not Client.open then help(L('open_here', p.label)) end
            end
        end
        Wait(sleep)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, d in pairs(drops) do removeProp(d) end
    for _, b in ipairs(blips) do RemoveBlip(b) end
end)
