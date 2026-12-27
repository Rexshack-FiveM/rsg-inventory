-- Table definitions. Keep sql/rsg-inventory.sql in step with this list.
local SCHEMA = {
    'CREATE TABLE IF NOT EXISTS rsg_stashes (id VARCHAR(60) NOT NULL PRIMARY KEY, items LONGTEXT NOT NULL)',
    'CREATE TABLE IF NOT EXISTS rsg_items (name VARCHAR(50) NOT NULL PRIMARY KEY, label VARCHAR(100) NOT NULL, weight INT NOT NULL, stack INT NOT NULL, description VARCHAR(1000) NULL, image VARCHAR(200) NULL, degrade INT NULL, data LONGTEXT NULL)',
}

-- The default items are added once, while the table is empty (sql/rsg-inventory-items.sql, one statement per line).
local function seedItems()
    if (MySQL.scalar.await('SELECT COUNT(*) FROM rsg_items') or 0) > 0 then return end
    local raw = LoadResourceFile(GetCurrentResourceName(), 'sql/rsg-inventory-items.sql')
    if not raw then return end
    local n = 0
    for line in raw:gmatch('[^\r\n]+') do
        if line:sub(1, 2) ~= '--' and line:find('%S') then
            MySQL.query.await(line)
            n = n + 1
        end
    end
    print(('^2[rsg-inventory] added %d default items^0'):format(n))
end

-- The parts of the gun workbench for a server that already had items. Existing items are left alone.
local function addParts()
    local raw = LoadResourceFile(GetCurrentResourceName(), 'sql/add-gun-parts.sql') or ''
    for line in raw:gmatch('[^\r\n]+') do
        if line:sub(1, 2) ~= '--' and line:find('%S') then MySQL.query.await(line) end
    end
end

function EnsureDatabase()
    for _, query in ipairs(SCHEMA) do
        local ok, err = pcall(MySQL.query.await, query)
        if not ok then
            print(('^1[rsg-inventory] database setup failed: %s^0'):format(err))
            return false
        end
    end
    local ok, err = pcall(seedItems)
    if not ok then
        print(('^1[rsg-inventory] adding the default items failed: %s^0'):format(err))
        return false
    end
    if Config.Gunbench.AddParts then
        ok, err = pcall(addParts)
        if not ok then print(('^1[rsg-inventory] adding the weapon parts failed: %s^0'):format(err)) end
    end
    print('^2[rsg-inventory] database tables ready^0')
    return true
end
