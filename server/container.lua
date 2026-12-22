-- Pure container logic. A container is { slots, maxWeight, items = { ["1"] = { name, count, metadata } } }.
Container = {}

local function valid(n) return math.type(n) == 'integer' and n > 0 end

local function equal(a, b)
    if a == b then return true end
    if type(a) ~= 'table' or type(b) ~= 'table' then return false end
    for k, v in pairs(a) do if not equal(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

-- nil and {} are the same metadata.
local function meta(m) return (m and next(m)) and m or nil end

local function copy(t)
    if type(t) ~= 'table' then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = copy(v) end
    return out
end
Container.copy = copy

-- Every key in filter matches. A string filter is the same as { type = filter }.
function Container.matches(it, name, filter)
    if it.name ~= name then return false end
    if filter == nil then return true end
    if type(filter) ~= 'table' then filter = { type = filter } end
    local m = it.metadata or {}
    for k, v in pairs(filter) do if not equal(m[k], v) then return false end end
    return true
end

function Container.unitWeight(it)
    local m = it.metadata
    if m and type(m.weight) == 'number' then return m.weight end
    return Items[it.name] and Items[it.name].weight or 0
end

function Container.weight(c)
    local total = 0
    for _, it in pairs(c.items) do total = total + Container.unitWeight(it) * it.count end
    return total
end

function Container.count(c, name, filter)
    local n = 0
    for _, it in pairs(c.items) do if Container.matches(it, name, filter) then n = n + it.count end end
    return n
end

local function stackable(def, it, name, metadata)
    return it.name == name and def.stack > 1 and equal(meta(it.metadata), meta(metadata))
end

-- How many of an item fit, by slots only.
local function room(c, def, name, metadata, slot)
    local n = 0
    for i = slot or 1, slot or c.slots do
        local it = c.items[tostring(i)]
        if not it then n = n + def.stack
        elseif stackable(def, it, name, metadata) then n = n + math.max(0, def.stack - it.count) end
    end
    return n
end

function Container.canAdd(c, name, count, metadata, slot)
    local def = Items[name]
    if not def or not valid(count) or (slot and (not valid(slot) or slot > c.slots)) then return false end
    local w = (metadata and type(metadata.weight) == 'number') and metadata.weight or def.weight
    if Container.weight(c) + w * count > c.maxWeight then return false end
    if c.accepts and not c.accepts(name) then return false end
    return room(c, def, name, metadata, slot) >= count
end

-- All or nothing. Returns the first slot used.
function Container.add(c, name, count, metadata, slot)
    if not Container.canAdd(c, name, count, metadata, slot) then return false end
    local def, first = Items[name], nil
    metadata = meta(metadata)
    for pass = 1, 2 do
        for i = slot or 1, slot or c.slots do
            if count == 0 then return first end
            local key = tostring(i)
            local it = c.items[key]
            if pass == 1 and it and stackable(def, it, name, metadata) then
                local n = math.min(count, math.max(0, def.stack - it.count))
                if n > 0 then it.count, count, first = it.count + n, count - n, first or i end
            elseif pass == 2 and not it then
                local n = math.min(count, def.stack)
                c.items[key], count, first = { name = name, count = n, metadata = copy(metadata) }, count - n, first or i
            end
        end
    end
    return count == 0 and first
end

function Container.removeSlot(c, slot, count)
    local key = tostring(slot)
    local it = c.items[key]
    if not it or not valid(count) or it.count < count then return false end
    it.count = it.count - count
    if it.count == 0 then c.items[key] = nil end
    return true
end

-- From the last slot backwards, or from one slot.
function Container.remove(c, name, count, filter, slot)
    if not valid(count) then return false end
    if slot then
        local it = c.items[tostring(slot)]
        return it ~= nil and Container.matches(it, name, filter) and Container.removeSlot(c, slot, count)
    end
    if Container.count(c, name, filter) < count then return false end
    for i = c.slots, 1, -1 do
        local it = c.items[tostring(i)]
        if it and Container.matches(it, name, filter) then
            local n = math.min(count, it.count)
            Container.removeSlot(c, i, n)
            count = count - n
            if count == 0 then break end
        end
    end
    return true
end

function Container.firstEmpty(c)
    for i = 1, c.slots do if not c.items[tostring(i)] then return i end end
end

function Container.slotsWith(c, name, filter)
    local out = {}
    for i = 1, c.slots do
        local it = c.items[tostring(i)]
        if it and Container.matches(it, name, filter) then out[#out + 1] = i end
    end
    return out
end

-- Order used by the sort button. An item's own category wins, otherwise it is worked out from what the item does.
local RANK = { weapon = 1, ammo = 2, attachment = 3, medical = 4, food = 5, drink = 6, tool = 7, container = 8, material = 9, clothing = 10, valuable = 11, misc = 12 }
local function rank(name, def)
    if not def then return 13 end
    local use = def.use or {}
    local c = def.category or (def.weapon and 'weapon') or (def.component and 'attachment') or (def.container and 'container')
        or (name:sub(1, 4) == 'ammo' and 'ammo') or (use.health and 'medical') or (use.hunger and 'food') or (use.thirst and 'drink')
    return RANK[c] or RANK.misc
end

-- Tidies a container: equal stacks are merged and items are put in order. Slots in keep stay as they are.
-- Returns true when something moved.
function Container.sort(c, keep)
    local free, entries, before = {}, {}, {}
    for i = 1, c.slots do
        if not (keep and keep[i]) then
            free[#free + 1] = i
            local it = c.items[tostring(i)]
            if it then
                before[i] = { it, it.count }
                local def = Items[it.name]
                if def then
                    for _, e in ipairs(entries) do
                        if it.count > 0 and stackable(def, e.item, it.name, it.metadata) then
                            local n = math.min(it.count, math.max(0, def.stack - e.item.count))
                            e.item.count, it.count = e.item.count + n, it.count - n
                        end
                    end
                end
                if it.count > 0 then
                    entries[#entries + 1] = { item = it, rank = rank(it.name, def), label = (def and def.label or it.name):lower(), order = i }
                end
            end
        end
    end
    table.sort(entries, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if a.label ~= b.label then return a.label < b.label end
        return a.order < b.order
    end)
    local changed = false
    for n, slot in ipairs(free) do
        local item = entries[n] and entries[n].item or nil
        local was = before[slot]
        if (was and was[1]) ~= item or (was and item and was[2] ~= item.count) then changed = true end
        c.items[tostring(slot)] = item
    end
    return changed
end

-- Move, split, stack or swap, within or between containers.
function Container.move(from, a, to, b, count)
    if not valid(a) or not valid(b) or not valid(count) or a > from.slots or b > to.slots then return false end
    if from == to and a == b then return false end
    local ka, kb = tostring(a), tostring(b)
    local src, dst = from.items[ka], to.items[kb]
    if not src or count > src.count then return false end
    local def = Items[src.name]
    if not def or (from ~= to and to.accepts and not to.accepts(src.name)) then return false end
    if dst and not stackable(def, dst, src.name, src.metadata) then
        if count ~= src.count then return false end
        if from ~= to then
            if from.accepts and not from.accepts(dst.name) then return false end
            local delta = Container.unitWeight(dst) * dst.count - Container.unitWeight(src) * src.count
            if Container.weight(from) + delta > from.maxWeight or Container.weight(to) - delta > to.maxWeight then return false end
        end
        from.items[ka], to.items[kb] = dst, src
        return true
    end
    if (dst and dst.count or 0) + count > def.stack then return false end
    if from ~= to and Container.weight(to) + Container.unitWeight(src) * count > to.maxWeight then return false end
    if dst then dst.count = dst.count + count
    else to.items[kb] = { name = src.name, count = count, metadata = copy(src.metadata) } end
    Container.removeSlot(from, a, count)
    return true
end
