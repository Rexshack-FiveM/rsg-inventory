-- Weapon parts and the gun workbench. Which parts and which colour a weapon has is kept in its metadata: components (item names) and tint (0 to 7).
-- A part is an item with component = { hash, place, weapons = { weapon_smg = true | 'COMPONENT_...' | { hash, clip } } }.
Parts = {}
local list = Inventory.list
local core = exports['rsg-core']
local B = Config.Gunbench

-- How the part sits on this weapon: the game's component and, for a magazine, how many rounds it holds. nil when it does not fit.
function Parts.fit(part, weapon)
    local c = Items[part] and Items[part].component
    local f = c and c.weapons[weapon]
    if not f then return nil end
    if type(f) == 'table' then return f.hash or c.hash, math.tointeger(f.clip) end
    return type(f) == 'string' and f or c.hash
end

-- Where a part sits. A weapon has one part in each place. Parts made without a place are sorted by the name of the component.
local KINDS = { { 'SUPP', 'muzzle' }, { 'MUZZLE', 'muzzle' }, { 'PI_COMP', 'muzzle' }, { 'FLSH', 'light' }, { 'SCOPE', 'sight' }, { 'SIGHT', 'sight' },
    { 'PI_RAIL', 'sight' }, { 'AFGRIP', 'grip' }, { 'CLIP', 'magazine' }, { 'BARREL', 'barrel' } }
function Parts.place(part, weapon)
    local c = Items[part] and Items[part].component
    if not c then return part end
    if type(c.place) == 'string' then return c.place end
    local hash = Parts.fit(part, weapon) or c.hash
    for _, k in ipairs(KINDS) do if hash:find(k[1], 1, true) then return k[2] end end
    return hash
end

function Parts.hashes(it)
    local out = {}
    for _, part in ipairs(it.metadata.components or {}) do out[#out + 1] = Parts.fit(part, it.name) end
    return out
end

-- Rounds in the weapon when it is full.
function Parts.clip(it)
    local n = Items[it.name].weapon.clip or 1
    for _, part in ipairs(it.metadata and it.metadata.components or {}) do
        local _, clip = Parts.fit(part, it.name)
        if clip then n = clip end
    end
    return n
end

local function custom(it)
    local w = it and Items[it.name] and Items[it.name].weapon
    return w and not w.throwable and w or nil
end
local function prepare(it)
    if not it.metadata or not it.metadata.serial then it.metadata = Inventory.metadata(it.name, it.metadata) end
    it.metadata.components = it.metadata.components or {}
end

-- After a smaller magazine: the rounds that do not fit any more go back to the pockets. False when there is no room for them.
local function unload(inv, it)
    local w = Items[it.name].weapon
    local over = w.ammo and (it.metadata.ammo or 0) - Parts.clip(it) or 0
    if over <= 0 then return true end
    if not Items[w.ammo] or not Container.add(inv, w.ammo, over, Inventory.metadata(w.ammo)) then return false end
    it.metadata.ammo = it.metadata.ammo - over
    return true
end

local function finish(src, inv, it)
    Inventory.changed(inv, src)
    if Weapons.current(src) == it then Weapons.show(src, it) end
end

-- Both work on the pockets in one go, without waiting for anything, and undo everything when it does not fit.
-- Puts the part from slot partSlot on the weapon. A part that is already in that place goes back to the pockets.
function Parts.attach(src, it, partSlot)
    local inv = list[src]
    local part = inv.items[tostring(partSlot)]
    if not custom(it) or not part or not Parts.fit(part.name, it.name) then Inventory.notify(src, 'component_invalid') return false end
    prepare(it)
    local parts, place, at = it.metadata.components, Parts.place(part.name, it.name), nil
    for i, name in ipairs(parts) do
        if name == part.name then Inventory.notify(src, 'component_has') return false end
        if Parts.place(name, it.name) == place then at = i end
    end
    local name, before = part.name, Container.copy(inv.items)
    local was, ammo = Container.copy(parts), it.metadata.ammo
    if not Container.removeSlot(inv, partSlot, 1) then return false end
    local old = at and table.remove(parts, at)
    parts[#parts + 1] = name
    if old and not Container.add(inv, old, 1, Inventory.metadata(old)) or not unload(inv, it) then
        Parts.undo(inv, it, before, was, ammo)
        Inventory.notify(src, 'no_room_self')
        return false
    end
    finish(src, inv, it)
    return true, name
end

-- Takes one part off, or all of them when part is nil.
function Parts.detach(src, it, part)
    local inv = list[src]
    if not custom(it) or not it.metadata or not next(it.metadata.components or {}) then return false end
    local parts, before = it.metadata.components, Container.copy(inv.items)
    local was, ammo, taken = Container.copy(parts), it.metadata.ammo, 0
    for i = #parts, 1, -1 do
        local name = parts[i]
        if not part or name == part then
            table.remove(parts, i)
            taken = taken + 1
            -- A part whose definition was deleted cannot go into the pockets: it stays on the weapon.
            if not Items[name] or not Container.add(inv, name, 1, Inventory.metadata(name)) or not unload(inv, it) then
                Parts.undo(inv, it, before, was, ammo)
                Inventory.notify(src, 'no_room_self')
                return false
            end
        end
    end
    if taken == 0 then return false end
    finish(src, inv, it)
    return true
end

-- The weapon keeps its own table, so whoever holds on to it (such as Weapons.current) still has the right one.
function Parts.undo(inv, it, before, was, ammo)
    for slot, now in pairs(inv.items) do if now == it then before[slot] = it end end
    inv.items = before
    it.metadata.components, it.metadata.ammo = was, ammo
end

---------------------------------------------------------------- the workbench: a button in the shops with bench = true
local function tintPrice(t) return t.price > 0 and math.floor(Economy.Price('service', t.price)) or 0 end
local function currencyOf(shop) return shop.currency == 'bank' and 'bank' or 'cash' end

-- The shop with a workbench that the player has open. Inventory.other checks the distance and the job.
local function benchAt(src)
    local _, o = Inventory.other(src)
    local shop = o and o.type == 'shop' and Config.Shops[o.id]
    if shop and shop.bench then return shop, o end
end

local function view(src)
    local shop, o = benchAt(src)
    local inv = list[src]
    if not shop or not inv then return nil end
    local weapons, parts, tints = {}, {}, {}
    for name, def in pairs(Items) do if def.component then parts[#parts + 1] = name end end
    table.sort(parts, function(a, b)
        local x, y = Items[a].label, Items[b].label
        if x == y then return a < b end
        return x < y
    end)
    for slot = 1, inv.slots do
        local it = inv.items[tostring(slot)]
        local w = custom(it)
        if w then
            local m, on = it.metadata or {}, {}
            for _, name in ipairs(m.components or {}) do on[name] = true end
            local row = { slot = slot, name = it.name, label = m.label, serial = m.serial, filed = m.filed, tint = m.tint or 0, ammo = m.ammo, clip = w.ammo and Parts.clip(it) or nil,
                colours = w.ammo ~= nil and w.tints ~= false, parts = {} }
            for _, name in ipairs(parts) do
                local fits, clip = Parts.fit(name, it.name)
                if fits then
                    local index, entry = Shops.find(o.id, name)
                    local allowed = entry and Shops.available(src, o.id, index)
                    row.parts[#row.parts + 1] = { name = name, place = Parts.place(name, it.name), clip = clip, on = on[name], have = Container.count(inv, name),
                        price = allowed and Shops.price(o.id, index) or nil }
                end
            end
            if row.colours or #row.parts > 0 then weapons[#weapons + 1] = row end
        end
    end
    for _, t in ipairs(B.Tints) do tints[#tints + 1] = { id = t.id, price = tintPrice(t) } end
    return { weapons = weapons, tints = tints }
end

local act = {}
-- Puts a part on; buy = true buys it at this counter first.
function act.fit(src, shop, o, it, d)
    local name, inv = d.part, list[src]
    if type(name) ~= 'string' or not Parts.fit(name, it.name) then return end
    for _, on in ipairs(it.metadata and it.metadata.components or {}) do if on == name then return Inventory.notify(src, 'component_has') end end
    if d.buy == true and Container.count(inv, name) == 0 then
        local index = Shops.find(o.id, name)
        if not index then return end
        if Shops.price(o.id, index) ~= d.price then return Inventory.notify(src, 'bench_price') end
        Shops.buy(src, o, index, nil, 1)
        inv = list[src] -- paying and hooks can wait: everything is read again
        if not inv or inv.items[tostring(d.slot)] ~= it then return end
    end
    local slot = Container.slotsWith(inv, name)[1]
    if not slot then return end
    if Parts.attach(src, it, slot) then
        Inventory.log(src, 'gunbench', 'Weapon part fitted', { { 'Weapon', it.name }, { 'Serial', it.metadata.filed and '-' or it.metadata.serial or '-' }, { 'Part', name } })
    end
end

function act.remove(src, _, _, it, d)
    if type(d.part) == 'string' then Parts.detach(src, it, d.part) end
end

function act.tint(src, shop, _, it, d)
    local w, tint = Items[it.name].weapon, nil
    for _, t in ipairs(B.Tints) do if t.id == d.tint then tint = t end end
    if not tint or not w.ammo or w.tints == false then return end
    prepare(it)
    if (it.metadata.tint or 0) == tint.id then return end
    local price, account = tintPrice(tint), currencyOf(shop)
    if price ~= d.price then return Inventory.notify(src, 'bench_price') end
    if price > 0 and not core:RemoveMoney(src, account, price, 'service:gunbench') then return Inventory.notify(src, 'cannot_afford') end
    local inv = list[src]
    if not inv or inv.items[tostring(d.slot)] ~= it then
        if price > 0 then core:AddMoney(src, account, price, 'refund:gunbench') end
        return
    end
    it.metadata.tint = tint.id ~= 0 and tint.id or nil
    if price > 0 then Economy.Collect(price, 'sales tax: gun workbench') end
    finish(src, inv, it)
    Inventory.log(src, 'gunbench', 'Weapon coloured', { { 'Weapon', it.name }, { 'Serial', it.metadata.filed and '-' or it.metadata.serial or '-' }, { 'Colour', L('tint_' .. tint.id) }, { 'Price', '$' .. price } })
end

local working = {} -- [src] = true while a change waits for a payment
AddEventHandler('playerDropped', function() working[source] = nil end)

-- d: nothing to only look, or { action = 'fit' | 'remove' | 'tint', slot, part, buy, tint, price }.
Callback.register('bench', function(src, d)
    if not Inventory.canAct(src) or Inventory.busy(src) or working[src] then return false end
    local shop, o = benchAt(src)
    if not shop then return false end
    local fn = type(d) == 'table' and act[d.action]
    if fn then
        local slot = math.tointeger(d.slot)
        local it = slot and list[src].items[tostring(slot)]
        if not custom(it) then return false end
        d.slot = slot
        working[src] = true
        local ok, err = pcall(function()
            -- The same hook as using an item, so a cuffed player cannot do this either.
            if Hooks.run('usingItem', { source = src, inventoryId = src, item = Container.copy(it), slot = slot }) == false then return end
            if not list[src] or list[src].items[tostring(slot)] ~= it then return end
            fn(src, shop, o, it, d)
        end)
        working[src] = nil
        if not ok then print(('^1[rsg-inventory] gun workbench failed: %s^0'):format(tostring(err))) end
        if not list[src] then return false end
    end
    return { data = Inventory.view(src), bench = view(src) }
end)
