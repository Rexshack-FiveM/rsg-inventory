-- Other resources can watch or cancel inventory actions. A hook that returns false cancels the action.
-- Events: openInventory, swapItems, buyItem, craftItem, createItem, usingItem.
Hooks = {}
local list, nextId = {}, 0

local function matches(id, pattern) return id ~= nil and tostring(id):find(pattern) ~= nil end

local function allowed(h, payload)
    local o = h.options
    if o.itemFilter then
        local name = payload.item and (type(payload.item) == 'table' and payload.item.name or payload.item)
        if not name or not o.itemFilter[name] then return false end
    end
    if o.inventoryFilter then
        for _, pattern in ipairs(o.inventoryFilter) do
            -- swapItems has two inventories and no inventoryId, so each one is checked by itself
            if matches(payload.inventoryId, pattern) or matches(payload.fromInventory, pattern) or matches(payload.toInventory, pattern) then return true end
        end
        return false
    end
    return true
end

-- Returns false if any hook cancelled. A createItem hook may return a table to replace the metadata.
function Hooks.run(event, payload)
    local result = true
    for _, h in pairs(list[event] or {}) do
        if allowed(h, payload) then
            local ok, res = pcall(h.fn, payload)
            if not ok then print(('^1[rsg-inventory] %s hook from %s failed: %s^0'):format(event, h.resource, res))
            elseif res == false then return false
            elseif type(res) == 'table' then result = res end
        end
    end
    return result
end

exports('RegisterHook', function(event, fn, options)
    nextId = nextId + 1
    list[event] = list[event] or {}
    list[event][nextId] = { fn = fn, options = options or {}, resource = GetInvokingResource() or GetCurrentResourceName() }
    return nextId
end)

-- With no id, removes every hook the calling resource registered.
local function remove(id, resource)
    for _, hooks in pairs(list) do
        for hid, h in pairs(hooks) do
            if hid == id or (not id and h.resource == resource) then hooks[hid] = nil end
        end
    end
end
exports('RemoveHooks', function(id) remove(id, GetInvokingResource()) end)
AddEventHandler('onResourceStop', function(res) remove(nil, res) end)
