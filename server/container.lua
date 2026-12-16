-- Pure container logic. A container is { slots, maxWeight, items = { ["1"] = { name, count } } }.
Container = {}

function Container.weight(c)
    local total = 0
    for _, it in pairs(c.items) do total = total + (Items[it.name] and Items[it.name].weight or 0) * it.count end
    return total
end

local function valid(n) return math.type(n) == 'integer' and n > 0 end

function Container.count(c, name)
    local n = 0
    for _, it in pairs(c.items) do if it.name == name then n = n + it.count end end
    return n
end

-- All or nothing.
function Container.add(c, name, count)
    local def = Items[name]
    if not def or not valid(count) or Container.weight(c) + def.weight * count > c.maxWeight then return false end
    local room = 0
    for i = 1, c.slots do
        local it = c.items[tostring(i)]
        if not it then room = room + def.stack elseif it.name == name then room = room + math.max(0, def.stack - it.count) end
    end
    if room < count then return false end
    for pass = 1, 2 do
        for i = 1, c.slots do
            if count == 0 then return true end
            local key = tostring(i)
            local it = c.items[key]
            if pass == 1 and it and it.name == name then
                local n = math.min(count, math.max(0, def.stack - it.count))
                it.count, count = it.count + n, count - n
            elseif pass == 2 and not it then
                local n = math.min(count, def.stack)
                c.items[key], count = { name = name, count = n }, count - n
            end
        end
    end
    return count == 0
end

function Container.removeSlot(c, slot, count)
    local key = tostring(slot)
    local it = c.items[key]
    if not it or not valid(count) or it.count < count then return false end
    it.count = it.count - count
    if it.count == 0 then c.items[key] = nil end
    return true
end

function Container.remove(c, name, count)
    if not valid(count) or Container.count(c, name) < count then return false end
    for i = c.slots, 1, -1 do
        local it = c.items[tostring(i)]
        if it and it.name == name then
            local n = math.min(count, it.count)
            Container.removeSlot(c, i, n)
            count = count - n
            if count == 0 then break end
        end
    end
    return true
end

-- Move, split, stack or swap, within or between containers.
function Container.move(from, a, to, b, count)
    if not valid(a) or not valid(b) or not valid(count) or a > from.slots or b > to.slots then return false end
    if from == to and a == b then return false end
    local ka, kb = tostring(a), tostring(b)
    local src, dst = from.items[ka], to.items[kb]
    if not src or count > src.count then return false end
    local def = Items[src.name]
    if not def then return false end
    if dst and dst.name ~= src.name then
        if count ~= src.count then return false end
        if from ~= to then
            local delta = (Items[dst.name] and Items[dst.name].weight or 0) * dst.count - def.weight * src.count
            if Container.weight(from) + delta > from.maxWeight or Container.weight(to) - delta > to.maxWeight then return false end
        end
        from.items[ka], to.items[kb] = dst, src
        return true
    end
    if (dst and dst.count or 0) + count > def.stack then return false end
    if from ~= to and Container.weight(to) + def.weight * count > to.maxWeight then return false end
    if dst then dst.count = dst.count + count else to.items[kb] = { name = src.name, count = count } end
    Container.removeSlot(from, a, count)
    return true
end
