Config = {
    Slots = 30, MaxWeight = 30000, HotbarSlots = 5,
    StashSlots = 50, StashWeight = 100000,
    DropDistance = 2.0, DropLifetime = 600, -- seconds
    DropModel = 'prop_paper_bag_small', -- false draws a marker instead
    Starter = { water = 3, bread = 3, bandage = 2, phone = 1 },
    ImagePath = 'images/', -- or a web address ending in /
    SaveInterval = 10, -- seconds between saving changed stashes
    AutoDatabase = true, -- false: import sql/rsg-inventory.sql yourself
    CloseOnUse = true, -- close the inventory after using an item; an item's own close = false/true wins
    UseExpired = false, -- can items with 0 durability still be used
    AllowPushToTalkWhileOpen = true,
    PushToTalkControls = { 249 }, -- INPUT_PUSH_TO_TALK
    WeaponWheel = false, -- false: weapons only come from the inventory
    SearchJobs = { police = 0 }, -- job = minimum grade that may always search players
    SearchDistance = 2.0,
    HandsUpKey = 'X', -- '' leaves /handsup unbound
    HotbarKey = 'Z', -- shows the hotbar
    ItemAlerts = true, -- "+2 Water" notices on screen when your items change while the inventory is closed
    ReloadKey = 'R',
    DetonateControl = 47, -- INPUT_DETONATE (G): sets off the sticky bombs a player has thrown
    DirtyItem = 'dirty_money', -- the same for dirty money, which crimes pay (rsg-core Config.DirtyMoney, needs rsg-core 2.22.0); false hides it
    CashItem = 'money', -- the item that is the player's rsg-core cash; false turns this off (needs rsg-core 2.3.1)
}

-- Vehicle storage by GetVehicleType. Types not listed have none.
Config.Trunk = {
    automobile = { slots = 30, weight = 60000 },
    bike = { slots = 5, weight = 10000 },
    boat = { slots = 20, weight = 40000 },
    trailer = { slots = 50, weight = 200000 },
}
Config.Glovebox = {
    automobile = { slots = 5, weight = 5000 },
    boat = { slots = 5, weight = 5000 },
    heli = { slots = 5, weight = 5000 },
    plane = { slots = 5, weight = 5000 },
}
Config.PersistVehicles = false -- true saves trunks and gloveboxes by plate
Config.Dumpsters = { 'prop_dumpster_01a', 'prop_dumpster_02a', 'prop_dumpster_02b', 'prop_dumpster_3a', 'prop_dumpster_4a', 'prop_dumpster_4b' }
Config.DumpsterSlots, Config.DumpsterWeight = 15, 100000
Config.MaxDumpsters = 200 -- dumpster stashes that may exist at once (the server cannot see props, so this limits abuse)
Config.DumpsterGrid = 2.0 -- metres: dumpsters closer than this share one stash

-- Stashes opened with the inventory key at coords. owner = true gives each character its own.
-- groups = { job = minimum grade }.
Config.Stashes = {
    policelocker = { label = 'Personal locker', coords = vector3(452.3, -991.4, 30.7), radius = 2.0, owner = true, slots = 70, weight = 70000, groups = { police = 0 } },
    policeevidence = { label = 'Evidence', coords = vector3(458.97, -982.79, 30.68), radius = 2.0, slots = 100, weight = 500000, groups = { police = 1 } },
    emslocker = { label = 'Personal locker', coords = vector3(301.3, -600.23, 43.28), radius = 2.0, owner = true, slots = 70, weight = 70000, groups = { ambulance = 0 } },
}

-- currency: 'cash', 'bank' or an item name. Item count = stock (nil is unlimited).
Config.Shops = {
    general = {
        label = 'Shop', blip = { sprite = 59, colour = 69 }, currency = 'cash',
        locations = { vector3(25.7, -1347.3, 29.49), vector3(-3038.71, 585.9, 7.9), vector3(-3241.47, 1001.14, 12.83), vector3(1728.66, 6414.16, 35.03),
            vector3(1697.99, 4924.4, 42.06), vector3(1961.48, 3739.96, 32.34), vector3(547.79, 2671.79, 42.15), vector3(2679.25, 3280.12, 55.24),
            vector3(2557.94, 382.05, 108.62), vector3(373.55, 325.56, 103.56) },
        items = { { name = 'water', price = 5 }, { name = 'bread', price = 4 }, { name = 'bandage', price = 25 }, { name = 'backpack', price = 150 },
            { name = 'cigarette_pack', price = 10 }, -- 20 cigarettes, opened and smoked with rsg-smoking
            -- ingredients for cooking at home (rsg-cooking)
            { name = 'egg', price = 1 }, { name = 'milk', price = 2 }, { name = 'cheese', price = 5 }, { name = 'flour', price = 3 }, { name = 'pasta', price = 3 },
            { name = 'rice', price = 3 }, { name = 'tomato', price = 1 }, { name = 'onion', price = 1 }, { name = 'potato', price = 1 }, { name = 'lettuce', price = 2 },
            { name = 'minced_beef', price = 8 }, { name = 'chicken_breast', price = 5 } },
    },
    tools = {
        label = 'YouTool', blip = { sprite = 402, colour = 69 }, currency = 'cash',
        locations = { vector3(2748.0, 3473.0, 55.67), vector3(342.99, -1298.26, 32.51) },
        items = { { name = 'lockpick', price = 10 }, { name = 'phone', price = 300, count = 20 },
            { name = 'toolbox', price = 2500, metadata = { durability = 100 } }, -- ten repairs of your own car (rsg-mechanic 1.4.0)
            { name = 'blowtorch', price = 250 }, -- for the Paleto Bay bank heist (rsg-paletoheist)
            { name = 'drone', price = 1500 }, -- camera drone (rsg-drone)
            { name = 'security_camera', price = 600 } }, -- for a home or business (rsg-cctv)
    },
    -- Opened by talking to the seed seller of rsg-outdoorweed, so it has no place of its own.
    weedseeds = {
        label = 'Seeds and supplies', currency = 'cash', locations = {},
        items = { { name = 'weed_seed', price = 20 }, { name = 'plant_food', price = 30 },
            { name = 'watering_can', price = 75, metadata = { durability = 100, weight = 5600 } } }, -- full
    },
    ammunation = {
        label = 'Ammu-Nation', bench = true, blip = { sprite = 110, colour = 69 }, currency = 'cash',
        locations = { vector3(-662.18, -934.961, 21.829), vector3(810.25, -2157.6, 29.62), vector3(1693.44, 3760.16, 34.71), vector3(-330.24, 6083.88, 31.45),
            vector3(252.63, -50.0, 69.94), vector3(22.56, -1109.89, 29.8), vector3(2567.69, 294.38, 108.73), vector3(-1117.58, 2698.61, 18.55), vector3(842.44, -1033.42, 28.19) },
        items = { { name = 'ammo_9', price = 5 }, { name = 'weapon_knife', price = 200 }, { name = 'weapon_bat', price = 100 },
            { name = 'weapon_pistol', price = 1000 }, { name = 'at_flashlight', price = 150 }, { name = 'at_flashlight_rifle', price = 200 }, { name = 'at_grip', price = 250 },
            -- Sights, suppressors and larger magazines come from the weapons plant too. Without it, add for example { name = 'at_scope', price = 1200 }.
            -- Every other weapon comes from the weapons plant (rsg-weaponplant), sticky bombs too. Without it: { name = 'weapon_stickybomb', price = 250 },
            { name = 'sleeping_gas', price = 300 } }, -- for the jewel store heist (rsg-jewelheist)
    },
    armory = {
        label = 'Police Armory', bench = true, currency = 'bank', groups = { police = 0 },
        locations = { vector3(451.51, -979.44, 30.68) },
        items = { { name = 'ammo_9', price = 2 }, { name = 'weapon_nightstick', price = 50 }, { name = 'weapon_stungun', price = 150 }, { name = 'weapon_flashlight', price = 50 },
            { name = 'weapon_pistol', price = 250, metadata = { serial = 'POL' } }, { name = 'at_suppressor', price = 300, grade = 1 },
            { name = 'police_drone', price = 750 } }, -- scans people for wanted suspects (rsg-drone)
    },
}
Config.ShopDistance = 2.0

-- The gun workbench: a button in every shop above that has bench = true. Players put parts on their weapons there and colour them.
-- Parts that the shop sells can be bought and fitted in one go; other parts have to be in the player's pockets.
Config.Gunbench = {
    AddParts = true, -- add the default parts (sql/add-gun-parts.sql) at every start when they are missing; false after you deleted some of them
    -- The game's colours for ordinary weapons (id 0 to 7), with the price of a coat of paint. Take a line out to not offer it.
    Tints = { { id = 0, price = 50 }, { id = 1, price = 250 }, { id = 2, price = 1500 }, { id = 3, price = 250 }, { id = 4, price = 250 }, { id = 5, price = 250 }, { id = 6, price = 250 }, { id = 7, price = 1500 } },
}

-- Crafting benches. Ingredients are taken when crafting finishes; time is in ms per craft.
Config.Crafting = {
    workbench = {
        label = 'Workbench', groups = nil, blip = { sprite = 566, colour = 47 },
        locations = { vector3(1179.6, -3112.8, 6.03) },
        recipes = {
            { name = 'lockpick', count = 1, time = 3000, ingredients = { scrap = 2 } },
            { name = 'bandage', count = 2, time = 2000, ingredients = { cloth = 2 } },
        },
    },
}
Config.CraftDistance = 2.0
Config.LogAlertCount = 100 -- Discord log: moving, dropping, giving, buying or crafting this many at once is marked as a warning

-- Infinite-ammo cross-check: hits landed with the equipped firearm are compared with the ammo the client reported spent.
-- More than PerShot hits per reported shot plus Slack, inside one Window, flags the player to rsg-anticheat as "ammo".
Config.AmmoCheck = { Enabled = true, Window = 120, PerShot = 8, Slack = 20, Weight = 3 }
