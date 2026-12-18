-- Table definitions. Keep sql/rsg-inventory.sql in step with this list.
local SCHEMA = {
    'CREATE TABLE IF NOT EXISTS rsg_stashes (id VARCHAR(60) NOT NULL PRIMARY KEY, items LONGTEXT NOT NULL)',
}

function EnsureDatabase()
    for _, query in ipairs(SCHEMA) do
        local ok, err = pcall(MySQL.query.await, query)
        if not ok then
            print(('^1[rsg-inventory] database setup failed: %s^0'):format(err))
            return false
        end
    end
    print('^2[rsg-inventory] database tables ready^0')
    return true
end
