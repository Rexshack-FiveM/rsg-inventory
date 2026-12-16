Config = {
    Slots = 30, MaxWeight = 30000, HotbarSlots = 5,
    StashSlots = 50, StashWeight = 100000,
    DropDistance = 2.0, DropLifetime = 600, -- seconds
    Starter = { water = 3, bread = 3, bandage = 2 },
}
Items = {
    water   = { label = 'Water', weight = 500, stack = 10, use = { thirst = 30 } },
    bread   = { label = 'Bread', weight = 200, stack = 10, use = { hunger = 25 } },
    bandage = { label = 'Bandage', weight = 100, stack = 10, use = { health = 25 } },
    phone   = { label = 'Phone', weight = 300, stack = 1 },
    lockpick = { label = 'Lockpick', weight = 100, stack = 5 },
}
