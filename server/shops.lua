-- Shops and crafting benches show as the right-hand inventory, but are built from config on the server.
Shops, Crafting = {}, {}
local list, open = Inventory.list, Inventory.open
local core = exports['rsg-core']
local stock = {}

for key, shop in pairs(Config.Shops) do
    stock[key] = {}
    for i, it in ipairs(shop.items) do stock[key][i] = it.count end
end

local function near(src, coords, dist)
    return coords and #(GetEntityCoords(GetPlayerPed(src)) - coords) <= dist
end

local function shopView(key)
    local shop, items = Config.Shops[key], {}
    for i, it in ipairs(shop.items) do
        if Items[it.name] then
            local currency = it.currency or shop.currency or 'cash'
            -- Prices in money follow the economy (multipliers, demand, sales tax). Items used as currency stay as they are.
            local shown = (currency == 'cash' or currency == 'bank') and Economy.Price('shop', it.price, it.name) or it.price
            items[tostring(i)] = { name = it.name, count = stock[key][i] or 1, unlimited = stock[key][i] == nil, price = shown,
                currency = currency, metadata = it.metadata, grade = it.grade }
        end
    end
    return { type = 'shop', id = key, label = shop.label, bench = shop.bench and true or nil, slots = #shop.items, maxWeight = 0, items = items }
end

Shops.view = shopView

-- For the gun workbench: where a shop has an item, whether this player can buy one now, and what it costs. Only for money.
function Shops.find(key, name)
    local shop = Config.Shops[key]
    for i, it in ipairs(shop.items) do
        local currency = it.currency or shop.currency or 'cash'
        if it.name == name and (currency == 'cash' or currency == 'bank') then return i, it end
    end
end
function Shops.available(src, key, index)
    local entry, left = Config.Shops[key].items[index], stock[key][index]
    local job = core:GetJob(src)
    return (not left or left > 0) and (not entry.grade or (job and job.grade or 0) >= entry.grade)
end
function Shops.price(key, index)
    local entry = Config.Shops[key].items[index]
    return Economy.Price('shop', entry.price, entry.name)
end

function Shops.open(src, key, index)
    local shop = Config.Shops[key]
    local loc = shop and index and shop.locations[index]
    if not loc or not near(src, loc, Config.ShopDistance + 1.0) then return end
    if not Inventory.hasGroup(src, shop.groups) then return Inventory.notify(src, 'no_access') end
    if Hooks.run('openInventory', { source = src, inventoryId = key, inventoryType = 'shop' }) == false then return end
    Inventory.setOpen(src, 'shop', key, { coords = loc, dist = Config.ShopDistance + 1.5, data = shopView(key), check = Inventory.groupCheck(shop.groups) })
end

local function pay(src, inv, currency, amount, reason)
    if amount == 0 then return true end
    if currency == 'cash' or currency == 'bank' then return core:RemoveMoney(src, currency, amount, reason) end
    return Container.remove(inv, currency, amount)
end

local function refund(src, inv, currency, amount)
    if amount == 0 then return end
    if currency == 'cash' or currency == 'bank' then core:AddMoney(src, currency, amount, 'refund:shop')
    elseif not Container.add(inv, currency, amount) then
        local drop = Inventory.createDrop(GetEntityCoords(GetPlayerPed(src)), GetPlayerRoutingBucket(src))
        Container.add(drop, currency, amount)
    end
end

-- The serial numbers of one kind of weapon in an inventory.
local function serials(inv, name)
    local list = {}
    for _, it in pairs(inv.items) do if it.name == name and it.metadata and it.metadata.serial then list[it.metadata.serial] = true end end
    return list
end

function Shops.buy(src, o, index, slot, count)
    local shop = Config.Shops[o.id]
    local entry = shop and index and shop.items[index]
    if not entry or not count or count < 1 then return end
    local d = core:GetPlayerData(src)
    if not d then return end
    if entry.grade and ((d.job and d.job.grade) or 0) < entry.grade then return Inventory.notify(src, 'no_access') end
    local left = stock[o.id][index]
    if left and left < count then return Inventory.notify(src, 'out_of_stock') end
    local inv = list[src]
    if not Inventory.canCarry(inv, entry.name, count, entry.metadata) then return Inventory.notify(src, 'no_room_self') end
    local currency = entry.currency or shop.currency or 'cash'
    local isMoney = currency == 'cash' or currency == 'bank'
    local price = isMoney and Economy.Price('shop', entry.price, entry.name) * count or math.ceil(entry.price * count)
    if Hooks.run('buyItem', { source = src, shop = o.id, item = entry.name, count = count, price = price, currency = currency }) == false then return end
    -- A hook can yield, so stock and inventory may have changed meanwhile: read them again.
    left = stock[o.id][index]
    if left and left < count then return Inventory.notify(src, 'out_of_stock') end
    inv = list[src]
    if not inv then return end
    if not pay(src, inv, currency, price, 'shop:' .. tostring(o.id)) then return Inventory.notify(src, 'cannot_afford') end
    local had = serials(inv, entry.name)
    if not Inventory.addItem(inv, entry.name, count, entry.metadata, slot and slot >= 1 and slot <= inv.slots and slot or nil) then
        refund(src, inv, currency, price)
        return Inventory.notify(src, 'no_room_self')
    end
    if left then stock[o.id][index] = left - count end
    for serial in pairs(serials(inv, entry.name)) do -- for the register of rsg-weaponplant
        if not had[serial] then TriggerEvent('rsg-inventory:server:weaponSold', src, o.id, entry.name, serial) end
    end
    if isMoney then
        Economy.Collect(price, 'sales tax: ' .. tostring(o.id))
        Economy.Demand(entry.name, count)
    end
    Inventory.changed(inv, src)
    Inventory.log(src, 'buy', 'Shop purchase', { { 'Item', entry.name }, { 'Count', count }, { 'Price', price .. ' ' .. currency }, { 'Shop', o.id } }, { count = count })
    local fresh = shopView(o.id)
    for who, w in pairs(open) do
        if w.type == 'shop' and w.id == o.id then
            w.data = fresh
            if who ~= src then Inventory.refresh(who) end
        end
    end
end

local function benchView(key)
    local bench, items = Config.Crafting[key], {}
    for i, r in ipairs(bench.recipes) do
        if Items[r.name] then items[tostring(i)] = { name = r.name, count = r.count or 1, ingredients = r.ingredients, time = r.time or 0 } end
    end
    return { type = 'crafting', id = key, label = bench.label, slots = #bench.recipes, maxWeight = 0, items = items }
end

function Crafting.open(src, key, index)
    local bench = Config.Crafting[key]
    local loc = bench and index and bench.locations[index]
    if not loc or not near(src, loc, Config.CraftDistance + 1.0) then return end
    if not Inventory.hasGroup(src, bench.groups) then return Inventory.notify(src, 'no_access') end
    if Hooks.run('openInventory', { source = src, inventoryId = key, inventoryType = 'crafting' }) == false then return end
    Inventory.setOpen(src, 'crafting', key, { coords = loc, dist = Config.CraftDistance + 1.5, data = benchView(key), check = Inventory.groupCheck(bench.groups) })
end

local function hasIngredients(inv, recipe, count)
    for name, n in pairs(recipe.ingredients) do
        if Container.count(inv, name) < n * count then return false end
    end
    return true
end

Callback.register('craft', function(src, d)
    if type(d) ~= 'table' or not Inventory.canAct(src) or Inventory.busy(src) then return false end
    local _, o = Inventory.other(src)
    local index, count = math.tointeger(d.index), math.tointeger(d.count)
    local recipe = o and o.type == 'crafting' and index and Config.Crafting[o.id].recipes[index]
    if not recipe or not Items[recipe.name] or not count or count < 1 or count > 50 then return false end
    local inv = list[src]
    if not hasIngredients(inv, recipe, count) then
        Inventory.notify(src, 'missing_ingredients')
        return false
    end
    if not Inventory.canCarry(inv, recipe.name, (recipe.count or 1) * count, recipe.metadata) then
        Inventory.notify(src, 'no_room_self')
        return false
    end
    if Hooks.run('craftItem', { source = src, bench = o.id, item = recipe.name, count = count, recipe = index }) == false then return false end
    local time = (recipe.time or 0) * count
    Inventory.pending[src] = { kind = 'craft', bench = o.id, index = index, count = count, started = GetGameTimer(), time = time }
    TriggerClientEvent('rsg-inventory:client:progress', src, { label = Items[recipe.name].label, time = time, anim = { 'mini@repair', 'fixing_a_ped', 1 } })
    return true
end)

function Crafting.finish(src, p)
    local _, o = Inventory.other(src)
    if not o or o.type ~= 'crafting' or o.id ~= p.bench then return end
    local recipe, inv = Config.Crafting[p.bench].recipes[p.index], list[src]
    if not hasIngredients(inv, recipe, p.count) then return Inventory.notify(src, 'missing_ingredients') end
    for name, n in pairs(recipe.ingredients) do Container.remove(inv, name, n * p.count) end
    local made = (recipe.count or 1) * p.count
    if not Inventory.addItem(inv, recipe.name, made, recipe.metadata) then
        for name, n in pairs(recipe.ingredients) do Inventory.addItem(inv, name, n * p.count) end
        Inventory.changed(inv, src)
        return Inventory.notify(src, 'no_room_self')
    end
    Inventory.changed(inv, src)
    Inventory.log(src, 'craft', 'Item crafted', { { 'Item', recipe.name }, { 'Count', made }, { 'Bench', p.bench } }, { count = made })
end
