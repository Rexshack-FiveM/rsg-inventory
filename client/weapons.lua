-- The server says which weapon to hold; the client reports ammo going down.
local current, reported, lastReport = nil, nil, 0
local unarmed = GetHashKey('WEAPON_UNARMED')
local lent, lender -- a weapon that another resource hands out itself, such as the papers of a newspaper round

local function clear(ped)
    RemoveAllPedWeapons(ped, true)
    SetCurrentPedWeapon(ped, unarmed, true)
end

RegisterNetEvent('rsg-inventory:client:equip', function(w)
    local ped, hash = PlayerPedId(), GetHashKey(w.hash)
    clear(ped)
    GiveWeaponToPed(ped, hash, w.ammo, false, true)
    SetPedAmmo(ped, hash, w.ammo)
    for _, c in ipairs(w.components) do GiveWeaponComponentToPed(ped, hash, GetHashKey(c)) end
    if not w.throwable then SetPedWeaponTintIndex(ped, hash, w.tint or 0) end
    SetCurrentPedWeapon(ped, hash, true)
    current = { slot = w.slot, name = w.name, hash = hash, ammo = w.ammo, throwable = w.throwable }
    if w.throwable then current.ammo = math.min(w.ammo, GetAmmoInPedWeapon(ped, hash)) end -- the game holds no more than its own limit
    reported = current.ammo
end)

local function disarm()
    if not current then return end
    current = nil
    clear(PlayerPedId())
end

RegisterNetEvent('rsg-inventory:client:disarm', disarm)
AddEventHandler('rsg-core:client:dataChanged', function(d) if not d then disarm() end end)
RegisterNetEvent('rsg-inventory:client:ammo', function(ammo)
    if not current then return end
    local ped = PlayerPedId()
    if current.throwable then
        ammo = math.max(0, ammo - Thrown.unsent(current.name)) -- the server does not know about these yet
        SetPedAmmo(ped, current.hash, ammo)
        current.ammo = GetAmmoInPedWeapon(ped, current.hash)
        reported = current.ammo
        return
    end
    SetPedAmmo(ped, current.hash, ammo)
    current.ammo, reported = ammo, ammo
    MakePedReload(ped)
end)

-- wait = true sends it before returning, so a reload right after sees the right count.
local function report(wait)
    if not current or current.throwable or current.ammo == reported then return end
    reported = current.ammo
    lastReport = GetGameTimer()
    local ammo = current.ammo
    if wait then Callback.await('ammo', ammo) else CreateThread(function() Callback.await('ammo', ammo) end) end
end

-- Before a change to the weapon in hand: the server has to know the last shots, because it hands out the weapon again.
function Client.reportShots()
    if not current or current.throwable then return end
    current.ammo = math.min(current.ammo, GetAmmoInPedWeapon(PlayerPedId(), current.hash))
    report(true)
end

RegisterCommand('reloadweapon', function()
    if current and not current.throwable and Client.keysFree() and Client.ready() then
        current.ammo = math.min(current.ammo, GetAmmoInPedWeapon(PlayerPedId(), current.hash))
        report(true)
        Callback.await('reload')
    end
end, false)
RegisterKeyMapping('reloadweapon', L('reload'), 'keyboard', Config.ReloadKey)

exports('GetCurrentWeapon', function()
    return current and { slot = current.slot, name = current.name, ammo = current.ammo } or nil
end)

-- Lets the calling resource give the player one weapon that is not an item, until it calls this with nil or stops.
-- It has to give and take the weapon itself. A weapon the player equips from the inventory goes first.
exports('LendWeapon', function(weapon)
    if weapon == nil then lent, lender = nil, nil return end
    lent, lender = type(weapon) == 'string' and GetHashKey(weapon) or weapon, GetInvokingResource()
end)
AddEventHandler('onClientResourceStop', function(res) if res == lender then lent, lender = nil, nil end end)

CreateThread(function()
    local check = 0
    while true do
        if not Client.loggedIn() then
            Wait(1000)
        else
            Wait(0)
            -- Keep the game's weapon keys from firing alongside the hotbar.
            for control = 157, 165 do DisableControlAction(0, control, true) end
            if not Config.WeaponWheel then
                DisableControlAction(0, 37, true)
                HideHudComponentThisFrame(19)
                HideHudComponentThisFrame(20)
            end
            local now = GetGameTimer()
            if now > check then
                check = now + 250
                local ped = PlayerPedId()
                if current and current.throwable then
                    local ammo = GetAmmoInPedWeapon(ped, current.hash)
                    local lost = not HasPedGotWeapon(ped, current.hash, false)
                    -- Without the weapon only the last one can have been thrown. More than that was taken by another script.
                    if ammo < current.ammo and (not lost or current.ammo == 1) then
                        Thrown.add(current.name, current.hash, current.ammo - ammo)
                        current.ammo = ammo
                    end
                    if IsEntityDead(ped) or lost then
                        disarm()
                        CreateThread(function() Callback.await('holster') end)
                    end
                elseif current then
                    if IsEntityDead(ped) or not HasPedGotWeapon(ped, current.hash, false) then
                        report()
                        disarm()
                        CreateThread(function() Callback.await('holster') end)
                    else
                        local ammo = GetAmmoInPedWeapon(ped, current.hash)
                        if ammo < current.ammo then current.ammo = ammo end
                        if current.ammo ~= reported and now - lastReport > 1000 then report() end
                    end
                elseif not Config.WeaponWheel then
                    -- Weapons only come from the inventory, except one that is lent.
                    local held = GetSelectedPedWeapon(ped)
                    if held ~= unarmed and held ~= lent then clear(ped) end
                end
            end
        end
    end
end)
