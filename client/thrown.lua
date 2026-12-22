-- Thrown weapons: tells the server what was thrown, and the key that sets the bombs off.
Thrown = {}
local unsent, sending = {}, false -- [item] = thrown but not yet confirmed by the server
local out = {}                    -- [weapon hash] = true: bombs of this player may be lying somewhere
local hint = 0

function Thrown.unsent(name) return unsent[name] or 0 end

local function send()
    if sending then return end
    sending = true
    CreateThread(function()
        local name, n = next(unsent)
        while name do
            -- false: too soon after the last one, or no answer. Tried again until the server has it.
            if Callback.await('thrown', name, n) then
                local left = (unsent[name] or 0) - n -- the list is emptied when the character logs out meanwhile
                unsent[name] = left > 0 and left or nil
            end
            Wait(150)
            name, n = next(unsent)
        end
        sending = false
    end)
end

function Thrown.add(name, hash, n)
    unsent[name] = (unsent[name] or 0) + n
    out[hash] = true
    hint = GetGameTimer() + 5000
    send()
end

-- The game sets them off with the same key, but not always once the last one left the hand.
CreateThread(function()
    while true do
        if not next(out) then
            Wait(300)
        else
            Wait(0)
            local ped = PlayerPedId()
            if GetGameTimer() < hint and not Client.open then
                BeginTextCommandDisplayHelp('STRING')
                AddTextComponentSubstringPlayerName(L('detonate'))
                EndTextCommandDisplayHelp(0, false, false, -1)
            end
            if IsControlJustPressed(0, Config.DetonateControl) and not Client.open and not IsEntityDead(ped) then
                for hash in pairs(out) do ExplodeProjectiles(ped, hash, true) end
                out, hint = {}, 0
            end
        end
    end
end)
AddEventHandler('rsg-core:client:dataChanged', function(d) if not d then out, unsent = {}, {} end end)
