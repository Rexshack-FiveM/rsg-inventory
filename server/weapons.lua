-- Weapons are items. The server keeps ammo, durability and attachments in the item's metadata;
-- the client may only report that ammo went down.
Weapons = { equipped = {} }
local equipped = Weapons.equipped
local list = Inventory.list

function Weapons.current(src)
    local e, inv = equipped[src], list[src]
    if not e or not inv then return nil end
    local it = inv.items[tostring(e.slot)]
    if e.hand then -- a thrown weapon has no serial
        if it and it.name == e.name then return it, e end
    elseif it and it.metadata and it.metadata.serial == e.serial then return it, e end
end

function Weapons.disarm(src)
    equipped[src] = nil
    TriggerClientEvent('rsg-inventory:client:disarm', src)
end

-- After the player's inventory changed: follow a weapon that moved slots, or take it away.
function Weapons.check(src)
    local e = equipped[src]
    if not e then return end
    if e.hand then return Thrown.check(src, e) end
    if Weapons.current(src) then return end
    local inv = list[src]
    for i = 1, inv.slots do
        local it = inv.items[tostring(i)]
        if it and it.metadata and it.metadata.serial == e.serial then e.slot = i return end
    end
    Weapons.disarm(src)
end

local function hashes(components)
    local out = {}
    for _, name in ipairs(components or {}) do
        local def = Items[name]
        if def and def.component then out[#out + 1] = def.component.hash end
    end
    return out
end

function Weapons.toggle(src, slot)
    local inv = list[src]
    local it = inv.items[tostring(slot)]
    if equipped[src] and equipped[src].slot == slot then return Weapons.disarm(src) end
    if Items[it.name].weapon.throwable then return Thrown.equip(src, slot, it) end
    -- Items saved before metadata existed get it now.
    if not it.metadata or not it.metadata.serial then
        it.metadata = Inventory.metadata(it.name, it.metadata)
        Inventory.changed(inv, src)
    end
    if (it.metadata.durability or 100) <= 0 then return Inventory.notify(src, 'weapon_broken') end
    local def = Items[it.name].weapon
    equipped[src] = { slot = slot, serial = it.metadata.serial, name = it.name }
    TriggerClientEvent('rsg-inventory:client:equip', src, {
        slot = slot, name = it.name, hash = def.hash, ammo = it.metadata.ammo or 0, components = hashes(it.metadata.components),
    })
end

-- Ammo items load the equipped weapon up to its clip size.
function Weapons.reload(src)
    local it = Weapons.current(src)
    local def = it and Items[it.name] and Items[it.name].weapon
    if not def or not def.ammo then return false end
    local inv = list[src]
    local take = math.min((def.clip or 1) - (it.metadata.ammo or 0), Container.count(inv, def.ammo))
    if take <= 0 then
        if Container.count(inv, def.ammo) == 0 then Inventory.notify(src, 'no_ammo') end
        return false
    end
    Container.remove(inv, def.ammo, take)
    it.metadata.ammo = (it.metadata.ammo or 0) + take
    Inventory.changed(inv, src)
    TriggerClientEvent('rsg-inventory:client:ammo', src, it.metadata.ammo)
    return true
end

function Weapons.attach(src, slot)
    local inv = list[src]
    local comp = inv.items[tostring(slot)]
    local cdef = Items[comp.name].component
    local it = Weapons.current(src)
    if not it or not cdef.weapons[it.name] then return Inventory.notify(src, 'component_invalid') end
    for _, name in ipairs(it.metadata.components) do
        if name == comp.name then return Inventory.notify(src, 'component_has') end
    end
    if not Container.removeSlot(inv, slot, 1) then return end
    table.insert(it.metadata.components, comp.name)
    Inventory.changed(inv, src)
    TriggerClientEvent('rsg-inventory:client:component', src, cdef.hash, true)
end

-- Takes every attachment off a weapon and back into the inventory.
function Weapons.detach(src, slot)
    local inv = list[src]
    local it = inv.items[tostring(slot)]
    if not it or not Items[it.name] or not Items[it.name].weapon or not it.metadata or not next(it.metadata.components or {}) then return false end
    local w = Weapons.current(src)
    for i = #it.metadata.components, 1, -1 do
        local name = it.metadata.components[i]
        if not Inventory.addItem(inv, name, 1) then Inventory.notify(src, 'no_room_self') break end
        table.remove(it.metadata.components, i)
        if w == it then TriggerClientEvent('rsg-inventory:client:component', src, Items[name].component.hash, false) end
    end
    Inventory.changed(inv, src)
    return true
end

-- The client reports its own ammo, so someone with infinite ammo could simply stop reporting. As a cross-check the server counts
-- the hits the equipped weapon lands (weaponDamageEvent) against the ammo the client reported spent. Landing far more hits than
-- shots reported means shots were hidden. Shotgun pellets can land several hits per shot, so the allowance is generous.
local tally = {} -- [src] = { hits, shots, since }
AddEventHandler('rsg-core:server:playerUnloaded', function(src) tally[src] = nil end)
AddEventHandler('playerDropped', function() tally[source] = nil end)

local function tallyOf(src)
    local t = tally[src]
    local now = GetGameTimer()
    if not t or now - t.since > Config.AmmoCheck.Window * 1000 then
        t = { hits = 0, shots = 0, since = now }
        tally[src] = t
    end
    return t
end

local function judge(src, t)
    if t.hits > t.shots * Config.AmmoCheck.PerShot + Config.AmmoCheck.Slack then
        if GetResourceState('rsg-anticheat') == 'started' then
            exports['rsg-anticheat']:Flag(src, 'ammo', ('%d hits against %d shots reported'):format(t.hits, t.shots), Config.AmmoCheck.Weight)
        end
        t.hits, t.shots = 0, 0
    end
end

AddEventHandler('weaponDamageEvent', function(sender, data)
    sender = tonumber(sender)
    if not Config.AmmoCheck.Enabled or not sender or type(data) ~= 'table' then return end
    local it = Weapons.current(sender)
    local def = it and Items[it.name] and Items[it.name].weapon
    if not def or not def.ammo then return end
    if data.weaponType ~= GetHashKey(def.hash) and (data.weaponType & 0xFFFFFFFF) ~= (GetHashKey(def.hash) & 0xFFFFFFFF) then return end
    if not data.hitGlobalId or data.hitGlobalId == 0 then return end
    local t = tallyOf(sender)
    t.hits = t.hits + 1
    judge(sender, t)
end)

Callback.register('ammo', function(src, count)
    count = math.tointeger(count)
    local it = Weapons.current(src)
    local def = it and Items[it.name] and Items[it.name].weapon
    if not def or not def.ammo or not count or count < 0 or count >= (it.metadata.ammo or 0) then return false end
    local shots = it.metadata.ammo - count
    if Config.AmmoCheck.Enabled then
        local t = tallyOf(src)
        t.shots = t.shots + shots
    end
    it.metadata.ammo = count
    it.metadata.durability = math.max(0, (it.metadata.durability or 100) - shots * (def.wear or 0))
    Inventory.changed(list[src], src)
    if it.metadata.durability <= 0 then
        Weapons.disarm(src)
        Inventory.notify(src, 'weapon_broken')
    end
    return true
end)

Callback.register('reload', function(src)
    return Inventory.canAct(src) and Weapons.reload(src)
end)

Callback.register('holster', function(src)
    if equipped[src] then equipped[src] = nil end
    return true
end)

Callback.register('detach', function(src, slot)
    slot = math.tointeger(slot)
    if not slot or not Inventory.canAct(src) then return false end
    Weapons.detach(src, slot)
    return Inventory.view(src)
end)

exports('GetCurrentWeapon', function(src)
    local it, e = Weapons.current(src)
    return it and { slot = e.slot, name = it.name, metadata = Container.copy(it.metadata) } or nil
end)
