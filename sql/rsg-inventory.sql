-- Only needed with Config.AutoDatabase = false. The resource creates this table itself otherwise.
CREATE TABLE IF NOT EXISTS rsg_stashes (id VARCHAR(60) NOT NULL PRIMARY KEY, items LONGTEXT NOT NULL);
