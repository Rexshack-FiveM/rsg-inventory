-- Pure item-list logic. A container is { items = { {slot,name,amount,info} }, slots, maxWeight }.
Container = {}

local function same(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= 'table' then return a == b end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

local function copy(v)
    if type(v) ~= 'table' then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end

function Container.isCount(n)
    return type(n) == 'number' and n >= 1 and n < 1e9 and n % 1 == 0
end

function Container.get(c, slot)
    for i, item in ipairs(c.items) do
        if item.slot == slot then return item, i end
    end
end

function Container.weight(c, defs)
    local total = 0
    for _, item in ipairs(c.items) do
        total = total + (defs[item.name] and defs[item.name].weight or 0) * item.amount
    end
    return total
end

function Container.count(c, name)
    local total = 0
    for _, item in ipairs(c.items) do
        if item.name == name then total = total + item.amount end
    end
    return total
end

local function freeSlot(c)
    for s = 1, c.slots do
        if not Container.get(c, s) then return s end
    end
end

local function validSlot(c, slot)
    return Container.isCount(slot) and slot <= c.slots
end

-- All or nothing. Returns true, or false and a reason.
function Container.add(c, defs, name, amount, info, slot)
    local def = defs[name]
    if not def or not Container.isCount(amount) then return false, 'invalid' end
    if Container.weight(c, defs) + def.weight * amount > c.maxWeight then return false, 'too_heavy' end
    if slot ~= nil and not validSlot(c, slot) then return false, 'invalid' end
    info = info or {}

    if def.stack then
        local target = slot and Container.get(c, slot)
        if not slot then
            for _, item in ipairs(c.items) do
                if item.name == name and same(item.info or {}, info) then target = item break end
            end
        end
        if target then
            if target.name ~= name or not same(target.info or {}, info) then return false, 'occupied' end
            target.amount = target.amount + amount
            return true
        end
        local s = slot or freeSlot(c)
        if not s then return false, 'no_space' end
        c.items[#c.items + 1] = { slot = s, name = name, amount = amount, info = copy(info) }
        return true
    end

    if slot and (amount > 1 or Container.get(c, slot)) then return false, 'occupied' end
    if not slot and c.slots - #c.items < amount then return false, 'no_space' end
    for _ = 1, amount do
        c.items[#c.items + 1] = { slot = slot or freeSlot(c), name = name, amount = 1, info = copy(info) }
    end
    return true
end

-- All or nothing. Without a slot, takes from any matching stacks.
function Container.remove(c, name, amount, slot)
    if not Container.isCount(amount) then return false end
    if slot then
        local item, i = Container.get(c, slot)
        if not item or item.name ~= name or item.amount < amount then return false end
        item.amount = item.amount - amount
        if item.amount == 0 then table.remove(c.items, i) end
        return true
    end
    if Container.count(c, name) < amount then return false end
    for i = #c.items, 1, -1 do
        local item = c.items[i]
        if item.name == name and amount > 0 then
            local take = math.min(item.amount, amount)
            item.amount = item.amount - take
            amount = amount - take
            if item.amount == 0 then table.remove(c.items, i) end
        end
    end
    return true
end

-- Move, stack or swap between two containers (which may be the same one).
function Container.move(from, to, defs, fromSlot, toSlot, amount)
    local item, index = Container.get(from, fromSlot)
    if not item or not validSlot(to, toSlot) then return false, 'invalid' end
    if from == to and fromSlot == toSlot then return false, 'invalid' end
    amount = amount or item.amount
    if not Container.isCount(amount) or amount > item.amount then return false, 'invalid' end
    local def = defs[item.name]
    if not def then return false, 'invalid' end
    local target, targetIndex = Container.get(to, toSlot)
    local stacks = target and def.stack and target.name == item.name and same(target.info or {}, item.info or {})
    local moved = def.weight * amount

    if target and not stacks then
        -- swap, whole stacks only
        if amount ~= item.amount then return false, 'occupied' end
        if from ~= to then
            local other = (defs[target.name] and defs[target.name].weight or 0) * target.amount
            if Container.weight(to, defs) - other + moved > to.maxWeight then return false, 'too_heavy' end
            if Container.weight(from, defs) - moved + other > from.maxWeight then return false, 'too_heavy' end
        end
        from.items[index], to.items[targetIndex] = target, item
        item.slot, target.slot = toSlot, fromSlot
        return true
    end

    if from ~= to and Container.weight(to, defs) + moved > to.maxWeight then return false, 'too_heavy' end
    if stacks then
        target.amount = target.amount + amount
    else
        to.items[#to.items + 1] = { slot = toSlot, name = item.name, amount = amount, info = copy(item.info or {}) }
    end
    item.amount = item.amount - amount
    if item.amount == 0 then table.remove(from.items, index) end
    return true
end
