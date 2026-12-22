-- Thrown weapons such as sticky bombs: items with weapon = { hash, throwable = true, explosion = <type> }. They stack and have no serial.
-- The client reports what it threw. The server takes the item and remembers that the bomb is out, so that every explosion costs one
-- item. An explosion that nobody paid for is no real bomb: rsg-anticheat asks here and refuses it.
Thrown = {}
local list, equipped = Inventory.list, Weapons.equipped
local out = {}      -- [src] = { [item] = { n, pos } }: thrown and not yet gone off
local early = {}    -- [src] = { [item] = { n, at } }: went off before the client reported the throw, so already taken
local blasts = {}   -- { at, pos, src }: the last half minute
local last          -- the explosion looked at last. Two resources ask about the same one
local RANGE = 150.0 -- a bomb another player threw can be set off by this one's shot or blast

local function isThrown(name)
    local def = Items[name]
    return def and def.weapon and def.weapon.throwable and def.weapon or nil
end
local function posOf(src)
    local ped = GetPlayerPed(src)
    return ped and ped ~= 0 and GetEntityCoords(ped) or nil
end
local function key(hash) return GetHashKey(hash) & 0xFFFFFFFF end

function Thrown.forget(src) out[src], early[src] = nil, nil end

function Thrown.equip(src, slot, it)
    equipped[src] = { slot = slot, name = it.name, hand = it.count }
    TriggerClientEvent('rsg-inventory:client:equip', src, { slot = slot, name = it.name, hash = Items[it.name].weapon.hash, ammo = it.count, components = {}, throwable = true })
end

-- After the player's inventory changed: follow the stack, tell the client how many there are now, or take the weapon away.
function Thrown.check(src, e)
    local it = Weapons.current(src)
    if not it then
        for i = 1, list[src].slots do
            local x = list[src].items[tostring(i)]
            if x and x.name == e.name then it, e.slot = x, i break end
        end
    end
    if not it or not isThrown(e.name) then return Weapons.disarm(src) end
    if it.count ~= e.hand then
        e.hand = it.count
        TriggerClientEvent('rsg-inventory:client:ammo', src, it.count)
    end
end

-- Takes up to n from the stack in hand first, then from the rest of the pockets. Returns how many there were.
local function take(src, name, n)
    local inv = list[src]
    if not inv then return 0 end
    local got = math.min(n, Container.count(inv, name))
    if got < 1 then return 0 end
    local it, e = Weapons.current(src)
    local held = it and e.hand and it.name == name and math.min(got, it.count) or 0
    if held > 0 then
        Container.removeSlot(inv, e.slot, held)
        e.hand = e.hand - held -- the client already counted these down
    end
    if got > held then Container.remove(inv, name, got - held) end
    Inventory.changed(inv)
    return got
end

-- The client threw n of them. Also comes in after the weapon was put away, so nothing about the hand is checked.
Callback.register('thrown', function(src, name, n)
    n = math.tointeger(n)
    if type(name) ~= 'string' or not isThrown(name) or not list[src] or not n or n < 1 then return true end
    n = math.min(n, 10)
    local e = early[src] and early[src][name]
    if e then
        if GetGameTimer() - e.at < 10000 then
            local known = math.min(n, e.n)
            n, e.n = n - known, e.n - known
        else e.n = 0 end
        if e.n < 1 then early[src][name] = nil end
    end
    n = n > 0 and take(src, name, n) or 0
    if n > 0 then
        out[src] = out[src] or {}
        local o = out[src][name] or { n = 0 }
        o.n, o.pos = o.n + n, posOf(src)
        out[src][name] = o
        Inventory.log(src, 'throw', 'Bomb thrown', { { 'Item', name }, { 'Count', n } }, { level = 'warn' })
    end
    return true
end)

local function spend(src, name)
    local o = out[src] and out[src][name]
    if not o or o.n < 1 then return false end
    o.n = o.n - 1
    if o.n < 1 then out[src][name] = nil end
    return true
end

local function account(src, kind, pos)
    for name in pairs(Items) do
        local w = isThrown(name)
        if w and w.explosion == kind then
            if spend(src, name) then return w.hash end
            if take(src, name, 1) == 1 then -- set off faster than the report of the throw
                early[src] = early[src] or {}
                local e = early[src][name]
                early[src][name] = { n = (e and e.n or 0) + 1, at = GetGameTimer() }
                return w.hash
            end
            for other, items in pairs(out) do
                local o = items[name]
                if o and o.pos and #(o.pos - pos) < RANGE and spend(other, name) then return w.hash end
            end
        end
    end
end

-- Looks at one explosion once, whoever asks first. who: 'own' (the event below) or 'other' (the export).
local function use(who, src, kind, x, y, z)
    if type(x) ~= 'number' or type(y) ~= 'number' or type(z) ~= 'number' then return nil end
    local now, id = GetGameTimer(), ('%s:%s:%s:%s:%s'):format(src, kind, x, y, z)
    if last and last.id == id and last.who ~= who and now - last.at < 200 then
        local hash = last.hash
        last = nil
        return hash
    end
    local pos = vector3(x, y, z)
    local hash = account(src, kind, pos)
    last = { id = id, who = who, at = now, hash = hash }
    if hash then
        for i = #blasts, 1, -1 do if now - blasts[i].at > 30000 then table.remove(blasts, i) end end
        blasts[#blasts + 1] = { at = now, pos = pos, src = src }
    end
    return hash
end

-- Fires 'rsg-inventory:server:blast' (src, weapon, position) for every bomb that a player really had. Server only.
AddEventHandler('explosionEvent', function(sender, ev)
    local src = tonumber(sender)
    if not src or type(ev) ~= 'table' or ev.isInvisible or (tonumber(ev.damageScale) or 0) > 1.0 then return end
    local hash = use('own', src, ev.explosionType, ev.posX, ev.posY, ev.posZ)
    if hash then TriggerEvent('rsg-inventory:server:blast', src, hash, vector3(ev.posX, ev.posY, ev.posZ)) end
end)

-- True when this explosion is a bomb that was paid for with an item.
exports('UseThrown', function(src, kind, x, y, z) return use('other', tonumber(src), kind, x, y, z) ~= nil end)

-- True when the player has this thrown weapon, has one lying somewhere, or was part of or near a real blast in the last half minute.
exports('HasThrown', function(src, hash)
    src = tonumber(src)
    if not src or type(hash) ~= 'string' then return false end
    for name in pairs(Items) do
        local w = isThrown(name)
        if w and key(w.hash) == key(hash) then
            if out[src] and out[src][name] or list[src] and Container.count(list[src], name) > 0 then return true end
        end
    end
    local pos, now = posOf(src), GetGameTimer()
    for _, b in ipairs(blasts) do
        if now - b.at < 30000 and (b.src == src or pos and #(b.pos - pos) < RANGE) then return true end
    end
    return false
end)
