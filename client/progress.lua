-- Timed item use and crafting: animation, prop and progress bar. X cancels.
local blocked = { 24, 25, 140, 141, 142, 257, 263 }

local function loadDict(dict)
    RequestAnimDict(dict)
    local t = GetGameTimer() + 1500
    while not HasAnimDictLoaded(dict) and GetGameTimer() < t do Wait(0) end
    return HasAnimDictLoaded(dict)
end

local function attachProp(ped, p)
    local model = GetHashKey(p.model)
    if not IsModelInCdimage(model) then return end
    RequestModel(model)
    local t = GetGameTimer() + 1500
    while not HasModelLoaded(model) and GetGameTimer() < t do Wait(0) end
    if not HasModelLoaded(model) then return end
    local c = GetEntityCoords(ped)
    local obj = CreateObject(model, c.x, c.y, c.z, true, true, false)
    local pos, rot = p.pos or vector3(0, 0, 0), p.rot or vector3(0, 0, 0)
    AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, p.bone or 18905), pos.x, pos.y, pos.z, rot.x, rot.y, rot.z, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(model)
    return obj
end

RegisterNetEvent('rsg-inventory:client:progress', function(p)
    if Client.busy then return end
    Client.busy = true
    CreateThread(function()
        local ped = PlayerPedId()
        local anim = p.anim and loadDict(p.anim[1]) and p.anim
        if anim then TaskPlayAnim(ped, anim[1], anim[2], 8.0, -8.0, -1, anim[3] or 49, 0, false, false, false) end
        local prop = p.prop and attachProp(ped, p.prop)
        SendNUIMessage({ action = 'progress', label = p.label, time = p.time })
        local ends, ok = GetGameTimer() + p.time, true
        while GetGameTimer() < ends do
            Wait(0)
            for _, c in ipairs(blocked) do DisableControlAction(0, c, true) end
            if IsEntityDead(ped) or IsPedRagdoll(ped) or IsControlJustPressed(0, 73) or IsDisabledControlJustPressed(0, 73) then
                ok = false
                break
            end
        end
        SendNUIMessage({ action = 'progress', time = 0 })
        if anim then
            StopAnimTask(ped, anim[1], anim[2], 1.0)
            RemoveAnimDict(anim[1])
        end
        if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
        local res = Callback.await(ok and 'finish' or 'cancel')
        Client.busy = false
        if ok and type(res) == 'table' and Client.open then SendNUIMessage({ action = 'update', data = res }) end
    end)
end)
