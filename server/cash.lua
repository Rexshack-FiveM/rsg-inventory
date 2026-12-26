-- Cash and dirty money as items: the count of the item in a player's inventory follows their rsg-core account.
-- Moving the item (stash, drop, give, shop) changes their money, and any change of the money updates the item.
Cash = {}
local list = Inventory.list
local core = exports['rsg-core']
local ACCOUNTS = { cash = Config.CashItem, dirty = Config.DirtyItem }
-- Looked up when used: the items are loaded from the database after this file runs.
local function itemOf(account) local item = ACCOUNTS[account] return item and Items[item] and item or nil end
local last = {} -- [src] = { [account] = item count after the last sync }

-- Money to item. Called on login and whenever rsg-core changes the account.
function Cash.sync(src, account, balance)
    local inv, item = list[src], itemOf(account)
    if not item or not inv or not balance then return end
    local have = Container.count(inv, item)
    if balance > have then Container.add(inv, item, balance - have)
    elseif balance < have then Container.remove(inv, item, have - balance) end
    -- If the inventory had no free slot the item stays short; money is never taken for that.
    last[src] = last[src] or {}
    last[src][account] = Container.count(inv, item)
    if have ~= last[src][account] then Inventory.changed(inv) end
end

-- Item to money. Called from Inventory.changed for player inventories.
-- reason: why, when the money did not just move from one place to another.
function Cash.reconcile(inv, reason)
    for account in pairs(ACCOUNTS) do
        local item, seen = itemOf(account), last[inv.id]
        if item and seen and seen[account] then
            local now = Container.count(inv, item)
            local delta = now - seen[account]
            seen[account] = now
            -- The item count is never above the money (sync only ever falls short), so removing can't fail.
            local why = reason or 'transfer:inventory'
            if delta > 0 then core:AddMoney(inv.id, account, delta, why) elseif delta < 0 then core:RemoveMoney(inv.id, account, -delta, why) end
        end
    end
end

-- What is in an inventory now: { cash = n, dirty = n }.
function Cash.held(inv)
    local out = {}
    for account in pairs(ACCOUNTS) do
        local item = itemOf(account)
        out[account] = item and Container.count(inv, item) or 0
    end
    return out
end
-- Money that appears in or disappears with an inventory that is not a player's (a drop nobody picked up), for the ledger of rsg-economy.
-- Moving money out of a pocket is a transfer, so without this it would vanish unseen. before, after: from Cash.held, nil for nothing.
function Cash.note(before, after, reason)
    for account in pairs(ACCOUNTS) do
        local amount = (after and after[account] or 0) - (before and before[account] or 0)
        if amount ~= 0 then TriggerEvent('rsg-core:server:offlineMoneyChanged', '', account, amount, reason, 'rsg-inventory') end
    end
end

AddEventHandler('rsg-core:server:moneyChanged', function(src, account, balance)
    if ACCOUNTS[account] then Cash.sync(src, account, balance) end
end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src) last[src] = nil end)
AddEventHandler('playerDropped', function() last[source] = nil end)
