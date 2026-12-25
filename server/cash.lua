-- Cash as an item: the Config.CashItem count in a player's inventory follows their rsg-core cash.
-- Moving the item (stash, drop, give, shop) changes their cash, and any cash change updates the item.
Cash = {}
local list = Inventory.list
local core = exports['rsg-core']
-- Looked up when used: the items are loaded from the database after this file runs.
local function cashItem() return Config.CashItem and Items[Config.CashItem] and Config.CashItem end
local last = {} -- item count after the last sync, per player

-- Money to item. Called on login and whenever rsg-core changes cash.
function Cash.sync(src, balance)
    local inv, item = list[src], cashItem()
    if not item or not inv then return end
    local have = Container.count(inv, item)
    if balance > have then Container.add(inv, item, balance - have)
    elseif balance < have then Container.remove(inv, item, have - balance) end
    -- If the inventory had no free slot the item stays short; cash is never taken for that.
    last[src] = Container.count(inv, item)
    if have ~= last[src] then Inventory.changed(inv) end
end

-- Item to money. Called from Inventory.changed for player inventories.
-- reason: why, when the cash did not just move from one place to another.
function Cash.reconcile(inv, reason)
    local item = cashItem()
    if not item or last[inv.id] == nil then return end
    local now = Container.count(inv, item)
    local delta = now - last[inv.id]
    if delta == 0 then return end
    last[inv.id] = now
    -- The item count is never above the cash (sync only ever falls short), so removing can't fail.
    reason = reason or 'transfer:inventory'
    if delta > 0 then core:AddMoney(inv.id, 'cash', delta, reason) else core:RemoveMoney(inv.id, 'cash', -delta, reason) end
end

-- Cash that appears in or disappears with an inventory that is not a player's (a drop nobody picked up), for the ledger of rsg-economy.
-- Moving cash out of a pocket is a transfer, so without this it would vanish unseen. amount: negative when it is gone.
function Cash.note(amount, reason)
    if amount ~= 0 then TriggerEvent('rsg-core:server:offlineMoneyChanged', '', 'cash', amount, reason, 'rsg-inventory') end
end
function Cash.held(inv)
    local item = cashItem()
    return item and Container.count(inv, item) or 0
end

AddEventHandler('rsg-core:server:moneyChanged', function(src, account, balance)
    if account == 'cash' then Cash.sync(src, balance) end
end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src) last[src] = nil end)
AddEventHandler('playerDropped', function() last[source] = nil end)
