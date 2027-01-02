# rsg-inventory documentation (2.4.0)

> **For FiveM for GTA V Enhanced only.** Not tested on FiveM Legacy, and not for RedM.

## Overview
Grid inventory with weight, stacks and per-slot metadata. It covers the hotbar, timed item use, decay and durability, weapons as items (ammo, serials, wear, attachments), shops, crafting benches, stashes (shared, job, personal and temporary), vehicle trunks and gloveboxes, dumpsters, bags, ground drops, giving, searching players, confiscation, hooks for other resources, admin commands and Discord logging.

## Files
| File | Purpose |
| --- | --- |
| `shared/config.lua` | Settings, stashes, shops, crafting benches, vehicle storage sizes |
| `server/items.lua` | Loads item definitions from the `rsg_items` table, saves admin changes and sends them to players |
| `server/luaitems.lua` | Reads item files of ox_inventory and QBCore for an import |
| `server/itemfiles.lua` | Export and import of item definitions as files in `itemfiles` |
| `server/container.lua` | Slot, stack, weight and metadata rules (no game calls) |
| `server/main.lua` | Inventory registry, loading and saving, open inventories, drops, stashes |
| `server/actions.lua` | UI actions: open, move, drop, use, give, search |
| `server/weapons.lua` | Equip, ammo, reload, wear and attachments |
| `server/shops.lua` | Shops and crafting |
| `server/gunbench.lua` | Weapon parts and the gun workbench |
| `server/cash.lua` | Keeps the cash item and rsg-core cash in step |
| `server/hooks.lua` | RegisterHook / RemoveHooks |
| `server/api.lua` | Server exports and admin commands |
| `server/database.lua` | Table definitions and the default items |
| `client/*.lua` | Opening, keys, weapons, progress bar, drops, blips and markers |

## Configuration
Settings: `shared/config.lua`. Keys (rebindable in the game's key settings): TAB opens, 1-5 use the hotbar, Z shows the hotbar, R reloads, X raises hands. Key bindings do nothing while another script's page is open, so typing there no longer sets them off. `/search` searches the closest player.

| Option | Default | Description |
| --- | --- | --- |
| `Slots`, `MaxWeight` | 30, 30000 | Player inventory size (weight in grams) |
| `HotbarSlots` | 5 | Hotbar keys |
| `StashSlots`, `StashWeight` | 50, 100000 | Default stash size |
| `DropDistance`, `DropLifetime` | 2.0, 600 | Pick-up range and seconds before a drop vanishes |
| `DropModel` | `prop_paper_bag_small` | Prop for drops; `false` draws a marker |
| `ImagePath` | `images/` | Folder or web address for item images |
| `SaveInterval` | 10 | Seconds between saving changed stashes |
| `AutoDatabase` | true | Create the table on start |
| `CashItem` | `money` | Item that mirrors rsg-core cash; `false` turns it off |
| `DirtyItem` | `dirty_money` | Item that mirrors rsg-core dirty money; `false` turns it off |
| `CloseOnUse` | true | Close the inventory after using an item (not bags); an item's `close = false` keeps it open |
| `UseExpired` | false | Allow using items at 0 durability |
| `AllowPushToTalkWhileOpen` | true | Push-to-talk keeps working while the inventory is open |
| `PushToTalkControls` | `{ 249 }` | Controls left enabled while open |
| `WeaponWheel` | false | false: only inventory weapons can be held, and the weapon wheel is hidden |
| `SearchJobs` | `{ police = 0 }` | Jobs that may always search players |
| `HandsUpKey`, `HotbarKey`, `ReloadKey` | X, Z, R | Default keys |
| `Trunk`, `Glovebox` | by vehicle type | Storage size per `GetVehicleType`; types not listed have none |
| `PersistVehicles` | false | Save trunks and gloveboxes by plate and vehicle model (a copied plate on another model opens different storage) |
| `MaxDumpsters` | 200 | Dumpster stashes that may exist at once; the server cannot see props, so this limits abuse |
| `DumpsterGrid` | 2.0 | Metres: dumpsters closer than this share one stash |
| `Dumpsters` | 6 models | Props that open a dumpster stash |
| `Stashes`, `Shops`, `Crafting` | examples | See below |

The crafting bench location in the default config is an example. Move it before going live.

## Items
Items are stored in the `rsg_items` table, not in a file. The default items are added the first time the resource starts with an empty table (`sql/rsg-inventory-items.sql`). Admins change them while the server runs, and every change is saved and sent to all players at once, with no restart:
- `/createitem [name] [weight] [stack] [label]`: a simple item (the label may have spaces).
- `/itemset [name] {json}`: the whole definition as JSON, for anything beyond the basics. It replaces the item if it exists, for example `/itemset water {"label":"Water","weight":500,"stack":10,"use":{"thirst":30,"time":2500}}`. Positions in `prop` are written as `{"x":0.12,"y":0.008,"z":0.03}`.
- `/deleteitem [name]`: deletes a definition. Copies players already own stay in their inventories (shown by name) and work again if the item is re-created. The `Config.CashItem` item cannot be deleted.

Other resources can use the `AddItemDefinition`, `RemoveItemDefinition` and `ReloadItems` exports. `ReloadItems` re-reads the table after you edit it in the database by hand. Names use letters, digits, `_` and `-` (up to 50). Weapons and bags always have `stack = 1`, except thrown weapons.

A definition has these fields. Required: `label`, `weight` (grams), `stack`. Optional:
- `description`, `image` (file name or web address)
- `category` (optional, letters, digits, `_` or `-`; used by the rsg-admin item list, stored in the item data)
- `degrade`: minutes until durability reaches 0, counted from when the item was made
- `use = { hunger, thirst, health, time, anim = { dict, clip, flag }, prop = { model, bone, pos, rot }, consume, event, serverEvent }`. `consume` is 1 by default (take one), 0 keeps the item, a fraction such as 0.1 takes 10% durability. `event` is a client event and `serverEvent` a server event; both receive the item.
- `buttons = { { label = 'Read', event = 'my:client:read' } }`: extra right-click options that fire a client event with the slot.
- `container = { slots, weight, whitelist, blacklist }`: a bag. Bags cannot hold other bags.
- `weapon = { hash, ammo, clip, wear }`: a weapon. `ammo` is the ammo item, `clip` how much one reload loads, `wear` durability lost per shot. Thrown weapons: see 2.9.0.
- `component = { hash, weapons = { weapon_pistol = true } }`: an attachment, used while holding a matching weapon.

### Metadata
Each slot is `{ name, count, metadata }`. Items only stack when their metadata matches. Keys the inventory understands: `label`, `description`, `image`, `weight` (per item), `durability`, `expires`, `serial`, `ammo`, `components`, `container`. Show your own keys in the tooltip with the client export `DisplayMetadata`.

## Item images
Put a WebP file (PNG works too, with the `image` field) in `html/images` named after the item, such as `water.webp`. To use a different file name, add `image = 'name.webp'` to the item. Images are 96x96 with a transparent background. Items without an image show their label. Restart the resource after adding images.

## Stashes, shops and crafting
Stand at the location and press the inventory key. The key also opens, in this order: the glovebox (in a vehicle), a nearby drop, a stash, a shop, a crafting bench, the trunk (standing at the back of an unlocked vehicle), a dumpster.
- Stash: `{ label, coords, radius, slots, weight, owner, groups }`. `owner = true` gives every character its own copy. `groups = { police = 0 }` is job and minimum grade.
- Shop: `{ label, blip, currency, groups, locations, items }`. `currency` is `cash`, `bank` or an item name. Each item is `{ name, price, count (stock), metadata, grade, currency }`. Stock resets on restart. A weapon with `metadata = { serial = 'POL' }` gets a serial starting with POL.
- Crafting: `{ label, blip, groups, locations, recipes }`. Each recipe is `{ name, count, time (ms per craft), ingredients = { item = count } }`. Ingredients are taken when crafting finishes.

## Cash item
With `CashItem = 'money'` (needs rsg-core 2.3.1 or later), the player's rsg-core cash shows as an item. Putting it in a stash, dropping it, giving it or paying with it in a shop changes their cash, and `AddMoney`/`RemoveMoney` from any resource update the item. Bank money is not an item. Set `CashItem = false` to turn this off. Confiscating or clearing an inventory takes the cash with it.

## Weapons
Use a weapon item (hotbar or double click) to hold it, and again to put it away. Ammo lives in the weapon: use an ammo item or press R to load it from your inventory. Each shot lowers durability by `wear`; a broken weapon cannot be held. Attachments are items: use one while holding a matching weapon. Right click the weapon and choose Remove attachments to get them back. A held weapon is taken away if it leaves your inventory.

## Controls and rules
- Double click uses. Right click opens a menu. Ctrl+click moves to or from the other side. In a shop, all of these ask how many to buy. Shift+drag moves half a stack. Type an amount first to move, buy, give or drop that many.
- Timed use and crafting show a progress bar. X cancels.
- Downed players cannot use, move, drop or give items.
- Another inventory closes if the player moves away from it or changes routing bucket.
- Players can be searched with `/search` if they are downed or have their hands up, or by anyone with a job in `SearchJobs`.

## API
### Server exports
`inv` is a player's server id or an inventory id (such as `policeevidence` or a stash id from `CreateTemporaryStash`).

| Export | Returns |
| --- | --- |
| `AddItem(inv, name, count, metadata?, slot?)` | true, or false and a reason |
| `AddItemDefinition(name, definition)`, `RemoveItemDefinition(name)` | true, or false and a reason. Create, replace or delete an item definition (saved and sent to all players) |
| `ReloadItems()` | boolean. Re-reads every definition from `rsg_items` |
| `RemoveItem(inv, name, count, metadata?, slot?)` | boolean |
| `CanCarryItem(inv, name, count, metadata?)`, `CanCarryWeight(inv, grams)` | boolean |
| `GetItemCount(inv, name, metadata?)` | number |
| `Search(inv, 'count' or 'slots', name or names, metadata?)` | count, or list of `{ slot, name, count, metadata }` |
| `GetItem(inv, name, metadata?)` | definition plus `count` |
| `GetSlot(inv, slot)`, `GetSlotsWithItem(inv, name, metadata?)`, `GetEmptySlot(inv)` | slot data, list of slots, slot number |
| `SetMetadata(inv, slot, metadata)`, `SetDurability(inv, slot, 0-100)` | boolean |
| `SetMaxWeight(inv, grams)`, `SetSlotCount(inv, slots)` | boolean; `SetSlotCount` refuses to remove slots that hold items |
| `GetInventory(inv)`, `GetInventoryItems(inv)` | copies |
| `ClearInventory(inv, keep?)` | boolean; `keep` is an item name or list |
| `Items(name?)` | item definitions |
| `RegisterStash(id, label, slots, weight, owner?, groups?, coords?)` | boolean |
| `CreateTemporaryStash({ label, slots, maxWeight, items })` | id (not saved) |
| `ForceOpenInventory(src, 'stash' or 'player' or 'shop', id)` | boolean, no access checks |
| `OpenStash(src, id)` | boolean, no access checks (check before calling) |
| `CloseInventory(src)` | |
| `CustomDrop(label, items, coords, slots?, weight?, bucket?)` | drop id |
| `ConfiscateInventory(src)`, `ReturnInventory(src)` | boolean |
| `CreateUsableItem(name, function(src, item) end)` | boolean |
| `GetCurrentWeapon(src)` | `{ slot, name, metadata }` or nil |
| `RegisterHook(event, function(payload) end, options?)` | hook id |
| `RemoveHooks(id?)` | removes one hook, or all of the calling resource's |

### Hooks
Return `false` from a hook to cancel. Events and payloads:
- `openInventory { source, inventoryId, inventoryType }`
- `swapItems { source, fromInventory, toInventory, fromType, toType, fromSlot, toSlot, item, count }` (moves, drops and gives)
- `buyItem { source, shop, item, count, price, currency }`
- `craftItem { source, bench, item, count, recipe }`
- `usingItem { source, inventoryId, item, slot }`
- `createItem { inventoryId, item, count, metadata }`: return a table to replace the metadata.

`options = { itemFilter = { water = true }, inventoryFilter = { '^police' } }` limits which actions the hook sees.

```lua
exports['rsg-inventory']:RegisterHook('swapItems', function(p)
    if p.toType == 'drop' and p.item.name == 'phone' then return false end
end, { itemFilter = { phone = true } })
```

### Client exports
`GetPlayerItems()`, `GetItemCount(name, metadata?)`, `Search('count' or 'slots', name)`, `OpenInventory('stash' or 'shop' or 'crafting', id)`, `CloseInventory()`, `IsOpen()`, `GetCurrentWeapon()`, `GetItemLabel(name)`, `LendWeapon(weapon)` (see 2.18.0), `DisplayMetadata(key, label)` or `DisplayMetadata({ key = label })`.

### Events
Server event `rsg-inventory:server:itemUsed (src, name, slot, metadata)` fires for every use.

## Commands
Restricted (grant with `add_ace group.admin command allow`): `/giveitem [id] [item] [count]`, `/removeitem [id] [item] [count]`, `/createitem`, `/itemset`, `/deleteitem` (see Items), `/exportitems`, `/importitems` (see 2.22.0), `/clearinv [id]`, `/viewinv [id]`, `/takeinv [id]`, `/returninv [id]`, `/saveinv`.
Everyone: `/search`, `/handsup`, `/showhotbar`, `/reloadweapon`.

## Logging
Logs go through the shared webhook system of rsg-core, channel `inventory`. Set `set rsg_webhook_inventory "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg; the old `rsg_inventory_webhook` still works. Use `set`, not `setr`, so clients never see it. Entries are embeds for item moves between inventories, drops, gives, searches, purchases, crafting and admin commands. Moving, dropping, giving, buying or crafting `Config.LogAlertCount` (default 100) or more at once gets the warning colour. Use `/webhooktest inventory` to check it.

## Memory
Stashes, bags and vehicle storage nobody has used for 10 minutes are unloaded once saved; empty unsaved ones (dumpsters, unsaved trunks) are dropped. They load again when next opened.

## Database
`rsg_stashes` holds stashes, personal stashes, bags, confiscated items and (with `PersistVehicles`) trunks and gloveboxes. Player items are stored with the character. `rsg_items` holds the item definitions: `name`, `label`, `weight`, `stack`, `description`, `image`, `degrade`, and `data` (JSON for `use`, `buttons`, `close`, `container`, `weapon`, `component`). Both tables are created on start, and the default items are added when `rsg_items` is empty. Set `Config.AutoDatabase = false` to import `sql/rsg-inventory.sql` and then `sql/rsg-inventory-items.sql` yourself (the items file only adds missing items).

## Security
Transfers between two saved inventories (player, stash, bag, another player) save both straight away, source first, so a server crash can lose an item but never double it. Weapons (except thrown ones) and bags never stack.
The server checks every action: distance, routing bucket, job and grade, stock, money, weight, slots and timings for timed use. The client only reports ammo going down. Dumpsters cannot be checked against map props on the server, so a dumpster is a temporary stash where the player stands. `OpenStash` and `ForceOpenInventory` skip access checks, so the calling resource must check first.

## Languages
en, de, el, es, fr, ja, nl, pl, pt-br, ro

## Known limitations
Not yet run on a live Enhanced server. Item labels are not translated. Shop stock resets on restart. Only sticky bombs are set up as a thrown weapon.

## Upgrading from 2.1
Update rsg-core to 2.3.1 as well, for the cash item. Saved items keep working; old weapons get a serial the first time they are equipped. `OpenStash(src, id)` still works for stash ids you choose. `Config` moved to `shared/config.lua`.

## Changes in 2.4.1
- Deleting a character removes its stashes. Shop purchases re-check stock after hooks run, and an invalid slot is ignored.

## Infinite ammo cross-check (2.5.0)
Ammo is spent on the client, so the server compares the hits the equipped firearm lands (`weaponDamageEvent`) with the ammo the client reported spent. Far more hits than shots (`Config.AmmoCheck`: `Window` seconds, `PerShot` hits per shot allowed for shotgun pellets, `Slack`) flags the player to rsg-anticheat as `ammo`. It catches a client that hides its shots; it cannot stop one that only shoots at nothing.

## Colour blindness
Good and bad states use a teal and an orange (and a vermillion for solid buttons with white text) instead of green and red, so they stay apart for red-green colour blindness. State is also shown by a sign, symbol, label or position, not by colour alone.

## Hands-up key (2.5.1)
`Config.HandsUpKey` defaults to `X` (was `H`). FiveM remembers a key a player has already bound, so existing players keep H until they rebind it.

## Notifications (2.6.0)
Messages to the player now use rsg-core's notification system (needs rsg-core 2.11.0 or newer): each one has a type (info, success, warning or error) and, where it helps, an icon, and players can review them with `/notifications` or silence the quiet ones with `/dnd`. No settings or behaviour changed.

## Weapon HUD support (2.7.0)
The client export `GetItemLabel(name)` returns an item's label, so rsg-hud can name the weapon in hand.

## 2.7.1: fixes

- Job locked shops, crafting benches and stashes now close as soon as the player loses the job or grade (before, they stayed usable until the player walked away).
- The ground drop sync a client can request is limited to once every 5 seconds.

## 2.8.0: new look

- New interface: a status bar (name, ID, job, health, armour, food, water, cash, bank), weight bars, item names and stack weights on every slot, a condition line, and a details panel with the actions for the selected item. Shops show prices and totals; crafting shows what you have against what you need.
- Search (ignores accents and capitals) and a **sort** button. Sorting merges equal stacks and orders by type; the hotbar, the weapon in hand and an open bag do not move. The server does the sorting.
- Rarity: add `"rarity":"uncommon"`, `"rare"`, `"epic"` or `"legendary"` to an item's advanced data (rsg-admin item editor). The slot gets a tint and one to four diamonds.
- Appearance button: accent colour, slot size, centre or side layout, rarity colours on or off. Saved per player on their own PC. The side layout moves the panels to the right; it does not let you walk with the inventory open.
- Item notices (`+2 Water`) when your items change while the inventory is closed. Switch: `Config.ItemAlerts`.
- Drag an item well outside the panels to drop it. Items without a picture show an icon for their type.
- While you type in the search or amount box the game ignores keys (push-to-talk pauses until you leave the box).

## 2.8.1: realistic item weights

Default weights in grams, per single item:

| Item | Before | Now |
|---|---|---|
| `bread` | 200 | 400 |
| `bandage` | 100 | 50 |
| `phone` | 300 | 200 |
| `lockpick` | 100 | 50 |
| `outfitbag` | 1000 | 2000 |
| `backpack` | 500 | 900 |
| `ammo_9` | 8 | 12 |

The default items are only added while `rsg_items` is empty, so an existing server keeps its old weights. Run `sql/update-item-weights.sql` once on the database, then restart rsg-inventory. It changes an item only while it still has the old default weight, so weights set in the rsg-admin item editor are kept. A backpack someone already owns shows its new weight after its contents next change.

## 2.9.0: thrown weapons (sticky bombs)

- New item `weapon_stickybomb` (600 g, stacks to 5), sold at Ammu-Nation for $250 (until 2.15.0, see there). Use it to hold it, throw it, press `G` (`Config.DetonateControl`) to set off all bombs you have out. To stop selling them, take the entry out of `Config.Shops.ammunation`.
- Every bomb thrown is taken from the inventory by the server.
- With rsg-anticheat you need 1.3.0 or newer: older versions ban whoever uses one.
- A server that already has items gets the new one from rsg-securityvan, or by running `sql/add-sticky-bomb.sql` once.

### Thrown weapons
`weapon = { hash = 'WEAPON_STICKYBOMB', throwable = true, explosion = 2 }`. `explosion` is the game's number for the explosion type. Thrown weapons stack, and have no serial, durability or attachments. Another one, such as a grenade, also has to be added to `Config.ThrownWeapons` in rsg-anticheat.

The client reports a throw, and the server takes the item and notes that one bomb is out. Every explosion of that type uses one up; if it comes in before the report, the item is taken right then. An explosion with no bomb behind it is not real.
- Server export `UseThrown(src, explosionType, x, y, z)`: true when this explosion was paid for with an item. Meant for rsg-anticheat, once per explosion.
- Server export `HasThrown(src, weaponName)`: true when the player has one, has one lying somewhere, or was near a real blast in the last 30 seconds.
- Server event `rsg-inventory:server:blast (src, weaponName, position)`: a real bomb went off. It is not a net event, so clients cannot fire it.
- Throws are logged to Discord (`throw`).

In a vehicle `G` is also the default engine key of rsg-dealership; players can rebind that one in the game's key settings.

## 2.10.0: sleeping gas

- New item `sleeping_gas` (500 g, stacks to 5), sold at Ammu-Nation for $300 and used in rsg-jewelheist. To stop selling it, take the entry out of `Config.Shops.ammunation`.
- A server that already has items gets it from rsg-jewelheist, or by running `sql/add-sleeping-gas.sql` once.

## 2.11.0: blowtorch

- New item `blowtorch` (1,200 g, stacks to 2), sold at YouTool for $250 and used in rsg-paletoheist. To stop selling it, take the entry out of `Config.Shops.tools`.
- A server that already has items gets it from rsg-paletoheist, or by running `sql/add-blowtorch.sql` once.

## 2.11.1: fixes

- Using an item reads the slot again after the `usingItem` hook, so an item that was moved in the meantime is not used.
- The markers of shops, benches and stashes are only worked out again when the job or grade changes, not with every dollar or shot.

## 2.12.0: stun gun

- New item `weapon_stungun` (230 g), sold to officers in the Police Armory for $150. It needs no ammo; rsg-police keeps it loaded. To stop selling it, take the entry out of `Config.Shops.armory`.
- A server that already has items gets it from rsg-police, or by running `sql/add-stun-gun.sql` once.

## 2.13.0: drones

- New items `drone` (900 g), sold at YouTool for $1500, and `police_drone` (1,400 g), sold to officers in the Police Armory for $750. Both need rsg-drone to fly. To stop selling them, take the entries out of `Config.Shops.tools` and `Config.Shops.armory`.
- A server that already has items gets them from rsg-drone, or by running `sql/add-drones.sql` once.

## 2.14.0: hunting

- New items for rsg-hunting: `weapon_huntingrifle` (6,500 g), `ammo_rifle` (25 g), `elk_call` (100 g), the hides `pelt_deer` (4,000 g), `pelt_boar` (3,500 g), `pelt_coyote` (1,200 g) and `pelt_mtlion` (4,500 g), and `meat_deer`, `meat_boar`, `meat_coyote` and `meat_mtlion` (1,000 g each). They are sold and bought at the hunting camp, not in the shops here.
- A server that already has items gets them from rsg-hunting, or by running `sql/add-hunting.sql` once.

## 2.14.1: economy
Cash that is made or destroyed as an item is reported to rsg-economy: given or taken with the exports or the staff commands (reason `item`), and cash in a drop that nobody picked up (`lost:drop`). Moving cash between inventories stays neutral (`transfer:inventory`).

## 2.15.0: weapons plant

- Ammu-Nation sells only the pistol, 9mm rounds and things that are not firearms. Sticky bombs are out of `Config.Shops.ammunation`: they come from the weapons plant (rsg-weaponplant), like every other weapon. Without that resource, put `{ name = 'weapon_stickybomb', price = 250 }` back.
- New server event `rsg-inventory:server:weaponSold (src, shopId, itemName, serial)` for every weapon with a serial number that a shop sells.
- 23 new items: weapons from the SNS pistol (600 g) to the heavy sniper (13,500 g), and the ammunition `ammo_45` (21 g), `ammo_shell` (45 g) and `ammo_556` (12 g). A server that already has items gets them from rsg-weaponplant, or by running `sql/add-weapon-plant.sql` once.

## 2.16.0: fishing

- 18 new items with pictures for rsg-fishing: `fishing_rod` (600 g), `deepsea_rod` (1,800 g), `bait_worm` (5 g), `bait_shrimp` (15 g), `bait_squid` (40 g) and 13 kinds of fish. A fish weighs what it weighs: the weight is in its metadata. They are sold and bought at the tackle shops, not in the shops here.
- A server that already has items gets them from rsg-fishing, or by running `sql/add-fishing.sql` once.

## 2.17.0: security camera

- New item `security_camera` (450 g, stack 5), sold by YouTool for $600 (`Config.Shops.tools`), for rsg-cctv. It has no picture yet: put `security_camera.webp` in `html/images`.
- A server that already has items gets it from rsg-cctv, or by running `sql/add-security-camera.sql` once.

## 2.18.0: lent weapons

- New client export `LendWeapon(weapon)`: another resource can give the player one weapon that is not an item, such as the newspapers of rsg-newspaper. Without it the inventory takes such a weapon away. The resource gives and removes the weapon itself, and calls `LendWeapon()` when it is done; it also ends when that resource stops. A weapon the player equips from the inventory goes first.

## 2.19.0: dirty money
Dirty money (rsg-core 2.22.0) is an item too, `dirty_money`, like cash: it can be given away, dropped, hidden in a stash or trunk, and taken by the police in a search. It weighs nothing, like cash. `Config.DirtyItem` is the name of the item; `false` turns it off. The item is made when the resource starts; by hand: `sql/add-dirty-money.sql`. It cannot be deleted.

## 2.20.0: filed off serial numbers
A weapon with `metadata.filed = true`, such as those from the crates of rsg-smuggling, shows "Filed off" in place of its serial number. The inventory still keeps a hidden number to tell weapons apart; it is not in the register of rsg-weaponplant.

## 2.21.0: buying several at once

- In every shop, the Police Armory included, a player can choose how many to buy. Double click, right click and Buy, Ctrl+click or dragging the item opens a small window with minus and plus, a number box, 1, 10, 50 and Max, and the total price. Enter buys, Escape goes back. Max is what the money, weight, free slots and stock allow.
- The details panel of a shop item has the same buttons, and its Buy button shows the number and the total. The side layout has no details panel, so there it was only possible to buy one at a time.
- Weapons, bags and other things that do not stack are still bought one by one with these shortcuts. Type a number in the details panel to buy more.
- The number goes back to 1 when another item is selected in a shop, so an amount meant for rounds is never used for pistols.

## 2.21.1: custom number plates
A car that gets another number plate (rsg-dealership 1.15.0, rsg-mechanic 1.3.0) keeps what is in its trunk and glovebox.

## 2.22.0: export and import of items

- `/exportitems [file]` saves every item definition in `itemfiles/<file>.json` in this resource. Without a name the file gets the date and time. A file with the same name is replaced.
- `/importitems [file]` shows what is new, changed, the same or not valid, and changes nothing. The names and reasons are in the server console. `/importitems [file] new` adds only the new items; `/importitems [file] all` also updates the changed ones.
- The Items tab of rsg-admin 1.16.0 has the same as Export and Import buttons, where the contents can also be copied and pasted.
- An import never deletes an item. Before it changes anything, it saves the items you have as `itemfiles/before-import-<date>.json`.
- No restart is needed. Pictures are not in the file: copy those in `html/images` yourself.

### File format
`{ "format": "rsg-items", "version": 1, "items": { "water": { "label": "Water", "weight": 500, "stack": 10, "use": { ... } } } }`, one item per line. An item has the fields listed under Items. When you write a file yourself, only the names with their definitions, or a list of definitions with a `name`, also works. For files of other frameworks see 2.23.0.

- Every item passes the same checks as `/itemset`. Items that are not valid are skipped, the rest is imported. A name that differs from an existing one only in capitals is not valid, because the database sees them as the same item.
- All items of one import are saved together: if the database refuses one, none is changed.
- Putting back a `before-import` file with `all` restores the changed items. Items that the import added stay; delete them with `/deleteitem`.
- The files are at most 5 MB and are never sent to players. `before-import` files are left out of git.

### Server exports
- `ExportItems(file?)`: `{ ok, file, count, text }`, or `{ ok = false, reason }`.
- `ImportItems(from, mode)`: `from` is `{ file = name }` or `{ text = json }`, `mode` is `'preview'`, `'new'` or `'all'`. Returns `{ ok, added, changed, same, bad, backup }`: `added` and `changed` are lists of names (with `'new'`, the changed ones are listed but not saved), `same` a number, `bad` a list of `{ name, reason }`, `backup` the file name. Or `{ ok = false, reason }`. They check no permissions, so the calling resource must.

Both commands are restricted, like `/itemset`, and are written to the Discord log (channel `inventory`).

## 2.23.0: items from ox_inventory and QBCore

The import also reads the item files of other frameworks: `data/items.lua` and `data/weapons.lua` of ox_inventory (also used by Qbox and ESX servers), and `qb-core/shared/items.lua` of QBCore. Copy the file into `itemfiles` and use `/importitems items.lua`, or paste its contents in the admin menu (rsg-admin 1.17.0).

- Taken over: name, label, weight, description, stacking, picture name, minutes until it goes off, food and drink (ox_inventory), weapons with their ammunition.
- Not taken over: what an item does through code of the other framework, and attachments, thrown weapons, launchers and money. The preview lists every item that needs such code, that has no weight, or that is skipped and why.
- Pictures: copy theirs into `html/images` and restart the resource. PNG works too. Until then an item shows an icon.

How it is translated (`server/luaitems.lua`):
- The Lua in the file is never run, only its tables, texts and numbers are read. Functions, exports and variables are left out. A file can be 1 MB at most.
- ox_inventory food and drink: 200000 of `status.hunger` or `status.thirst` is 20 here. Time, animation, prop and `consume` come along. QBCore keeps food and drink in other resources, so set those in the item form.
- An item that does not stack there has a stack of 1, others 100, ammunition 250. Neither framework writes down a number.
- Weapon names become small letters. When you have `ammo_9`, `ammo_45`, `ammo_shell`, `ammo_556` or `ammo_rifle`, the weapons use those and their own version of it is skipped. Other ammunition is imported. Rounds per reload are estimates by weapon; wear is that of ox_inventory, or 0.05.
- QBCore gives every weapon a weight of 1000 g. Check weights after an import.
- An item you already have only gets their label, weight, stack, description and minutes until it goes off, and only with `all`. What it does, its picture and its weapon settings stay yours.
- `ImportItems` also returns `format` (`'rsg'`, `'ox'` or `'qb'`), `noweight` and `nouse` (lists of new items without a weight, and new items that need code).

## 2.24.0: gun workbench

A button in every shop with `bench = true` (`server/gunbench.lua`, `html/bench.js`). The shop has to be open, so its distance and job checks apply; every request is checked on the server.

- `Config.Gunbench.AddParts`: runs `sql/add-gun-parts.sql` at every start (needs `AutoDatabase`), which adds missing parts and changes nothing else. Set it to false after deleting some of them, or they come back. By hand: run that file once and restart.
- `Config.Gunbench.Tints`: `{ id, price }`. `id` is the game's colour number, 0 to 7. Prices go through rsg-economy (`service`), reason `service:gunbench`, `refund:gunbench` when the weapon is gone after paying.
- The workbench sells the parts that are in the shop's `items` for cash or bank, with their `grade` and stock. Other parts show "Not sold here" until the player has one.

An attachment is `component = { hash, place, weapons }`:
- `weapons` has one entry for each weapon it fits: `true` (uses `hash`), the name of another component, or `{ hash = 'COMPONENT_SMG_CLIP_02', clip = 60 }`. `clip` is the number of rounds with this part.
- `place` is `sight`, `muzzle`, `magazine`, `grip`, `light` or `barrel`. Without it, the place is worked out from the component name.
- For no colours on a weapon: `tints = false` in its `weapon` data. Weapons without ammunition have none.

Metadata of a weapon: `components` (item names) and `tint` (left out for black). A change of a held weapon hands it out again, so the event `rsg-inventory:client:component` is gone.

Discord log (channel `inventory`): event `gunbench`, for every part fitted at the workbench and every colour.

Weights in grams: pistol flashlight 120, rifle flashlight 150, foregrip 120, weapon sight 250, long range scope 700, suppressors 280 (pistol), 500 (rifle) and 900 (shotgun), magazines 120 (pistol) and 250 (rifle). Fitted parts do not add to the weight of the weapon.

The components were checked against the game's weapon data. To check in game: the number of rounds in the larger magazines (`clip`), which are not in that data, and how the colours look.

## 2.25.0: vending machine items
- 7 new items with pictures for rsg-vending: `ecola` and `sprunk` (350 g), `coffee` and `hot_chocolate` (250 g), `crisps` and `chocolate_bar` (50 g), `sweets` (45 g). They fill hunger or thirst.
- A server that already has items gets them from rsg-vending, or by running `sql/add-vending.sql` once.

## 2.26.0: cigarettes and joints
- The general shops sell a pack of cigarettes for $10. rsg-smoking opens it (20 cigarettes) and lets players smoke them. If you keep your own config, add `{ name = 'cigarette_pack', price = 10 }` to a shop.
- New items with pictures: `cigarette_pack` (25 g), `cigarette` (1 g) and `weed_joint` (1 g, the joint of rsg-weedshop). A server that already has items gets them from rsg-smoking, or by running `sql/add-smoking.sql` once.

## 2.26.1: object gizmo
The inventory, hotbar, hands-up and reload keys do nothing while a player places a prop with rsg-gizmo.

## 2.26.2: fix
`inventoryFilter` of the server export `RegisterHook` now also works for `swapItems`. Before, such a hook was never called, so a resource that used it to protect a stash did not protect it.

## 2.27.0: plushies
- 9 new items with pictures for the claw crane of rsg-arcade: `plush_purple`, `plush_green`, `plush_blue`, `plush_orange`, `plush_yellow` and `plush_red` (250 g), `plush_wasabi` (300 g), `plush_princess` (350 g) and `plush_master` (400 g). They cannot be used or sold to a shop.
- A server that already has items gets them from rsg-arcade, or by running `sql/add-arcade.sql` once.

## 2.28.0: toolbox
- New item `toolbox` (5,000 g, does not stack), sold at YouTool for $2,500. rsg-mechanic 1.4.0 lets players repair their own vehicle with it, ten times. The durability in the inventory shows how much is left: 10% per use.
- If you keep your own config, add `{ name = 'toolbox', price = 2500, metadata = { durability = 100 } }` to `Config.Shops.tools`.
- A server that already has items gets it from rsg-mechanic, or by running `sql/add-toolbox.sql` once.

## 2.29.0: outdoor weed
- New items with pictures: `weed_seed` (1 g), `plant_food` (250 g) and `watering_can` (600 g empty, 5,600 g full, does not stack). rsg-outdoorweed uses them.
- New shop `weedseeds` without a place of its own: seeds $20, plant food $30, a full watering can $75. The seller of rsg-outdoorweed opens it. If you keep your own config, copy `weedseeds` from `Config.Shops`.
- A server that already has items gets them from rsg-outdoorweed, or by running `sql/add-outdoorweed.sql` once.

## 2.30.0: cooking at home
- 12 ingredients with pictures, sold in the general shops: `egg` (60 g), `milk` (520 g), `cheese` and `potato` and `chicken_breast` (200 g), `flour`, `pasta`, `rice` and `minced_beef` (500 g), `tomato` (120 g), `onion` (150 g), `lettuce` (300 g). If you keep your own config, copy them from `Config.Shops.general`.
- 9 meals with pictures (`meal_...`, 220 to 550 g), cooked with rsg-cooking and eaten from the inventory.
- A server that already has items gets them from rsg-cooking, or by running `sql/add-cooking.sql` once.
