-- Server exports for other resources. 'inv' is a player's server id or an inventory id such as 'policeevidence'.
local list = Inventory.list
local core = exports['rsg-core']
local R = Inventory.resolve

-- before: the cash that was in it, when the change made or destroyed items instead of moving them. The reason in the ledger is 'item'.
local function done(inv, before)
    if before and inv.type ~= 'player' then Cash.note(before, Cash.held(inv), 'item') end
    Inventory.changed(inv, nil, before and 'item' or nil)
    return true
end

-- Returns true, or false and a reason.
exports('AddItem', function(inv, name, count, metadata, slot)
    inv = R(inv)
    if not inv then return false, 'invalid_inventory' end
    if not Items[name] then return false, 'invalid_item' end
    count = math.tointeger(count or 1)
    local before = Cash.held(inv)
    if not Inventory.addItem(inv, name, count, metadata, math.tointeger(slot)) then return false, 'inventory_full' end
    return done(inv, before)
end)

exports('RemoveItem', function(inv, name, count, metadata, slot)
    inv = R(inv)
    local before = inv and Cash.held(inv)
    if not inv or not Container.remove(inv, name, math.tointeger(count or 1), metadata, math.tointeger(slot)) then return false end
    return done(inv, before)
end)

exports('CanCarryItem', function(inv, name, count, metadata)
    inv = R(inv)
    return inv ~= nil and Inventory.canCarry(inv, name, math.tointeger(count or 1), metadata)
end)

exports('CanCarryWeight', function(inv, weight)
    inv = R(inv)
    return inv ~= nil and Container.weight(inv) + weight <= inv.maxWeight
end)

exports('GetItemCount', function(inv, name, metadata)
    inv = R(inv)
    return inv and Container.count(inv, name, metadata) or 0
end)

-- kind 'count' returns a number, 'slots' a list of { slot, name, count, metadata }. name may be a list of names.
exports('Search', function(inv, kind, name, metadata)
    inv = R(inv)
    if not inv then return false end
    local names = type(name) == 'table' and name or { name }
    local out = {}
    for _, n in ipairs(names) do
        if kind == 'count' then out[n] = Container.count(inv, n, metadata)
        else
            out[n] = {}
            for _, s in ipairs(Container.slotsWith(inv, n, metadata)) do
                local it = inv.items[tostring(s)]
                out[n][#out[n] + 1] = { slot = s, name = it.name, count = it.count, metadata = Container.copy(it.metadata) }
            end
        end
    end
    return type(name) == 'table' and out or out[name]
end)

exports('GetItem', function(inv, name, metadata)
    inv = R(inv)
    local def = Items[name]
    if not inv or not def then return nil end
    return { name = name, label = def.label, weight = def.weight, stack = def.stack, description = def.description, count = Container.count(inv, name, metadata) }
end)

exports('GetSlot', function(inv, slot)
    inv = R(inv)
    local it = inv and inv.items[tostring(slot)]
    return it and { slot = slot, name = it.name, count = it.count, metadata = Container.copy(it.metadata), durability = Inventory.durability(it) } or nil
end)

exports('GetSlotsWithItem', function(inv, name, metadata)
    inv = R(inv)
    return inv and Container.slotsWith(inv, name, metadata) or {}
end)

exports('GetEmptySlot', function(inv)
    inv = R(inv)
    return inv and Container.firstEmpty(inv)
end)

exports('SetMetadata', function(inv, slot, metadata)
    inv = R(inv)
    local it = inv and inv.items[tostring(slot)]
    if not it or (metadata ~= nil and type(metadata) ~= 'table') then return false end
    it.metadata = (metadata and next(metadata)) and Container.copy(metadata) or nil
    return done(inv)
end)

exports('SetDurability', function(inv, slot, value)
    inv = R(inv)
    local it = inv and inv.items[tostring(slot)]
    if not it or type(value) ~= 'number' then return false end
    it.metadata = it.metadata or {}
    local def = Items[it.name]
    value = math.max(0, math.min(100, value))
    if def and def.degrade and it.metadata.expires then it.metadata.expires = os.time() + math.floor(def.degrade * 60 * value / 100)
    else it.metadata.durability = value end
    return done(inv)
end)

exports('SetMaxWeight', function(inv, weight)
    inv = R(inv)
    if not inv or type(weight) ~= 'number' then return false end
    inv.maxWeight = weight
    return done(inv)
end)

-- Refused if it would hide items in the slots being removed.
exports('SetSlotCount', function(inv, slots)
    inv = R(inv)
    slots = math.tointeger(slots)
    if not inv or not slots or slots < 1 then return false end
    for i = slots + 1, inv.slots do if inv.items[tostring(i)] then return false end end
    inv.slots = slots
    return done(inv)
end)

exports('GetInventory', function(inv)
    inv = R(inv)
    if not inv then return nil end
    local out = Inventory.export(inv)
    out.items, out.weight, out.id = Container.copy(inv.items), Container.weight(inv), inv.id
    return out
end)

exports('GetInventoryItems', function(inv)
    inv = R(inv)
    return inv and Container.copy(inv.items) or nil
end)

-- keep: an item name or list of names to leave alone.
local function clear(inv, keep)
    if type(keep) == 'string' then keep = { keep } end
    local skip = {}
    for _, n in ipairs(keep or {}) do skip[n] = true end
    local before = Cash.held(inv)
    for k, it in pairs(inv.items) do if not skip[it.name] then inv.items[k] = nil end end
    return done(inv, before)
end
exports('ClearInventory', function(inv, keep)
    inv = R(inv)
    return inv ~= nil and clear(inv, keep)
end)

exports('Items', function(name)
    if name then return Items[name] end
    return Items
end)

-- opts: { label, slots, weight, owner (true or a citizenid), groups = { job = grade }, coords, radius }.
exports('RegisterStash', function(id, label, slots, weight, owner, groups, coords)
    if type(id) ~= 'string' or #id > 40 then return false end
    Inventory.registerStash(id, { label = label, slots = slots, weight = weight, owner = owner, groups = groups, coords = coords })
    return true
end)

-- Not saved. Returns the id to open with ForceOpenInventory.
exports('CreateTemporaryStash', function(opts)
    opts = opts or {}
    local id = 'temp:' .. Inventory.random(10)
    local inv = Inventory.new(id, 'stash', opts.label or L('stash'), opts.slots or Config.StashSlots, opts.maxWeight or Config.StashWeight)
    for _, it in ipairs(opts.items or {}) do Inventory.addItem(inv, it[1] or it.name, it[2] or it.count or 1, it[3] or it.metadata) end
    return id
end)

-- Opens without checking access, distance or job. The caller has already checked.
local function forceOpen(src, kind, id)
    if not list[src] then return false end
    Inventory.close(src)
    local ok
    if kind == 'player' then
        id = tonumber(id)
        ok = id and list[id] ~= nil
        if ok then Inventory.setOpen(src, 'player', id, { admin = true }) end
    elseif kind == 'shop' then
        ok = Config.Shops[id] ~= nil
        if ok then Inventory.setOpen(src, 'shop', id, { admin = true, data = Shops.view(id) }) end
    else
        ok = Inventory.openStash(src, id, true) and true
    end
    if not ok then return false end
    Inventory.ui[src] = true
    TriggerClientEvent('rsg-inventory:client:show', src, Inventory.view(src))
    return true
end
exports('ForceOpenInventory', forceOpen)
exports('OpenStash', function(src, id) return forceOpen(src, 'stash', id) end)

-- Client export OpenInventory asks for this. Registered stashes are checked as usual.
Callback.register('openStash', function(src, id)
    if type(id) ~= 'string' or not Inventory.canAct(src) then return false end
    Inventory.close(src)
    if not Inventory.stashes[id] or not Inventory.openStash(src, id) then return false end
    Inventory.ui[src] = true
    return Inventory.view(src)
end)

exports('CloseInventory', function(src)
    Inventory.close(src)
    Inventory.ui[src] = nil
    TriggerClientEvent('rsg-inventory:client:close', src)
end)

-- items: { { name, count, metadata }, ... }
exports('CustomDrop', function(label, items, coords, slots, weight, bucket)
    if type(coords) ~= 'vector3' then return false end
    local inv = Inventory.createDrop(coords, bucket or 0, nil, slots, weight, label)
    for _, it in ipairs(items or {}) do Inventory.addItem(inv, it[1] or it.name, it[2] or it.count or 1, it[3] or it.metadata) end
    if not next(inv.items) then Inventory.removeDrop(inv.id) return false end
    Cash.note(nil, Cash.held(inv), 'item')
    return inv.id
end)

exports('CreateUsableItem', function(name, fn)
    if not Items[name] then return false end
    Inventory.usable[name] = fn
    return true
end)

-- Moves everything into a saved stash for the character, and back.
local function confiscated(src)
    local d = core:GetPlayerData(src)
    return d and Inventory.load('confiscated:' .. d.citizenid, 'stash', L('confiscated'), Config.Slots, 1000000)
end

local function confiscate(src)
    local inv, store = list[src], confiscated(src)
    if not inv or not store then return false end
    for k, it in pairs(inv.items) do
        if Container.add(store, it.name, it.count, it.metadata) then inv.items[k] = nil end
    end
    Inventory.changed(store)
    done(inv)
    Inventory.commit(inv, store)
    return true
end
exports('ConfiscateInventory', confiscate)

local function giveBack(src)
    local inv, store = list[src], confiscated(src)
    if not inv or not store then return false end
    for k, it in pairs(store.items) do
        if Container.add(inv, it.name, it.count, it.metadata) then store.items[k] = nil end
    end
    Inventory.changed(store)
    done(inv)
    Inventory.commit(store, inv)
    return true
end
exports('ReturnInventory', giveBack)

-- Admin commands. Grant with "add_ace group.admin command allow" in server.cfg.
local function reply(src, ok, usage)
    local msg = ok and L('done') or L('usage', usage)
    if src == 0 then print(msg) else exports['rsg-core']:Notify(src, msg, ok and 'success' or 'warn') end
end

local function adminLog(src, text) Inventory.log(src, 'admin', 'Admin inventory command', {}, { text = text, level = 'admin' }) end

RegisterCommand('giveitem', function(src, a)
    local id, count = tonumber(a[1]), math.tointeger(tonumber(a[3] or 1))
    local before = id and list[id] and Cash.held(list[id])
    local ok = before and count and Inventory.addItem(list[id], a[2], count)
    if ok then done(list[id], before) adminLog(src, ('gave %sx %s to %s'):format(count, a[2], id)) end
    reply(src, ok, '/giveitem [id] [item] [count]')
end, true)

RegisterCommand('removeitem', function(src, a)
    local id, count = tonumber(a[1]), math.tointeger(tonumber(a[3] or 1))
    local before = id and list[id] and Cash.held(list[id])
    local ok = before and count and Container.remove(list[id], a[2], count)
    if ok then done(list[id], before) adminLog(src, ('removed %sx %s from %s'):format(count, a[2], id)) end
    reply(src, ok, '/removeitem [id] [item] [count]')
end, true)

-- Item definitions (rsg_items). The change is saved and sent to every player at once.
local function itemReply(src, ok, err)
    local msg = ok and L('done') or L('item_error', err or '?')
    if src == 0 then print(msg) else exports['rsg-core']:Notify(src, msg, ok and 'success' or 'error') end
end

RegisterCommand('createitem', function(src, a)
    local name, weight, stack = a[1], math.tointeger(tonumber(a[2])), math.tointeger(tonumber(a[3]))
    local label = table.concat(a, ' ', 4)
    if not name or not weight or not stack or label == '' then return reply(src, false, '/createitem [name] [weight] [stack] [label]') end
    if Items[name] then return itemReply(src, false, 'it already exists, use /itemset to change it') end
    local ok, err = SetItemDefinition(name, { label = label, weight = weight, stack = stack })
    if ok then adminLog(src, 'created item ' .. name) end
    itemReply(src, ok, err)
end, true)

-- The whole definition as JSON, for use, weapon, container and so on. Replaces the item if it exists.
RegisterCommand('itemset', function(src, a, raw)
    local name = a[1]
    local body = raw and raw:match('^%S+%s+%S+%s+(.+)$')
    local ok, def = pcall(json.decode, body or '')
    if not name or not body or not ok or type(def) ~= 'table' then
        return reply(src, false, '/itemset [name] {"label":"Water","weight":500,"stack":10}')
    end
    local saved, err = SetItemDefinition(name, def)
    if saved then adminLog(src, 'set item ' .. name) end
    itemReply(src, saved, err)
end, true)

RegisterCommand('deleteitem', function(src, a)
    if not a[1] then return reply(src, false, '/deleteitem [name]') end
    local ok, err = RemoveItemDefinition(a[1])
    if ok then adminLog(src, 'deleted item ' .. a[1]) end
    itemReply(src, ok, err)
end, true)

-- Item files (server/itemfiles.lua). Notifications are short, so the details of an import go to the server console.
local function say(src, msg, kind)
    if src == 0 then print(msg) else exports['rsg-core']:Notify(src, msg, kind) end
end

RegisterCommand('exportitems', function(src, a)
    local r = ExportItems(a[1])
    if not r.ok then return say(src, L('export_failed', r.reason), 'error') end
    adminLog(src, ('exported %d items to %s'):format(r.count, r.file))
    say(src, L('items_exported', r.count, 'rsg-inventory/itemfiles/' .. r.file), 'success')
end, true)

RegisterCommand('importitems', function(src, a)
    local file, mode = a[1], a[2] or 'preview'
    if not file or (mode ~= 'preview' and mode ~= 'new' and mode ~= 'all') then return reply(src, false, '/importitems [file] [preview/new/all]') end
    local r = ImportItems({ file = file }, mode)
    if not r.ok then return say(src, L('import_failed', r.reason), 'error') end
    for _, b in ipairs(r.bad) do print(('^3[rsg-inventory] %s: skipped item "%s": %s^0'):format(file, b.name, b.reason)) end
    if mode == 'preview' then
        if #r.added > 0 then print(('[rsg-inventory] %s: new: %s'):format(file, table.concat(r.added, ', '))) end
        if #r.changed > 0 then print(('[rsg-inventory] %s: changed: %s'):format(file, table.concat(r.changed, ', '))) end
        if #r.noweight > 0 then print(('^3[rsg-inventory] %s: no weight in the file, these get 0 g: %s^0'):format(file, table.concat(r.noweight, ', '))) end
        if #r.nouse > 0 then print(('^3[rsg-inventory] %s: these need code of the other framework, using them does nothing here yet: %s^0'):format(file, table.concat(r.nouse, ', '))) end
        return say(src, L('import_preview', #r.added, #r.changed, r.same, #r.bad), 'info')
    end
    local updated = mode == 'all' and #r.changed or 0
    if r.backup then adminLog(src, ('imported items from %s: %d added, %d updated, backup %s'):format(file, #r.added, updated, r.backup)) end
    say(src, L('import_done', #r.added, updated, #r.bad), 'success')
end, true)

RegisterCommand('clearinv', function(src, a)
    local id = tonumber(a[1])
    local ok = id and list[id] and clear(list[id])
    if ok then adminLog(src, 'cleared inventory of ' .. id) end
    reply(src, ok, '/clearinv [id]')
end, true)

RegisterCommand('viewinv', function(src, a)
    if src == 0 then return print('/viewinv can only be used in game') end
    local ok = forceOpen(src, 'player', tonumber(a[1]))
    if ok then adminLog(src, 'viewed inventory of ' .. a[1]) end
    if not ok then reply(src, false, '/viewinv [id]') end
end, true)

RegisterCommand('takeinv', function(src, a)
    local id = tonumber(a[1])
    local ok = id and confiscate(id)
    if ok then adminLog(src, 'confiscated inventory of ' .. id) end
    reply(src, ok, '/takeinv [id]')
end, true)

RegisterCommand('returninv', function(src, a)
    local id = tonumber(a[1])
    local ok = id and giveBack(id)
    if ok then adminLog(src, 'returned inventory of ' .. id) end
    reply(src, ok, '/returninv [id]')
end, true)

RegisterCommand('saveinv', function(src)
    Inventory.saveAll()
    reply(src, true)
end, true)
