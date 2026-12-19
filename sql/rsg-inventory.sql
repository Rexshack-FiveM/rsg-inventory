-- Only needed with Config.AutoDatabase = false. The resource creates these tables itself otherwise.
-- Import rsg-inventory-items.sql afterwards to add the default items.
CREATE TABLE IF NOT EXISTS rsg_stashes (id VARCHAR(60) NOT NULL PRIMARY KEY, items LONGTEXT NOT NULL);
CREATE TABLE IF NOT EXISTS rsg_items (name VARCHAR(50) NOT NULL PRIMARY KEY, label VARCHAR(100) NOT NULL, weight INT NOT NULL, stack INT NOT NULL, description VARCHAR(1000) NULL, image VARCHAR(200) NULL, degrade INT NULL, data LONGTEXT NULL);
