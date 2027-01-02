# rsg-inventory 2.23.0

> **For FiveM for GTA V Enhanced only.** Not tested on FiveM Legacy, and not for RedM.

Grid inventory with weight, stacks and item metadata, a hotbar, timed item use with decay and durability, weapons as items (ammo, serials, wear, attachments), shops, crafting benches, stashes (shared, job, personal, temporary), vehicle trunks and gloveboxes, dumpsters, bags, ground drops, giving, searching players, hooks for other resources and Discord logging.

Your cash is an item too. Requires oxmysql and rsg-core 2.3.1 or later. Add `ensure rsg-inventory` to server.cfg after its dependencies. Tables are created automatically (and the default items added the first time); `sql/rsg-inventory.sql` and `sql/rsg-inventory-items.sql` are the manual option.

Settings: `shared/config.lua`. Items are stored in the database: admins add and remove them in game with `/createitem`, `/itemset` and `/deleteitem`, with no restart. Item images are WebP files in `html/images`, 96x96, named after the item (e.g. `water.webp`).

Keys (rebindable in game settings): TAB opens, 1-5 use the hotbar, Z shows the hotbar, R reloads, X raises your hands. Double click uses an item, right click opens a menu, Ctrl+click moves it to or from the other side, Shift+drag moves half a stack.

See DOCS.md for configuration, the API and hooks.

## 2.5.1: hands-up key
The default hands-up key moved from H to X, the key most players expect. Players who already bound a key keep it; change it in the game key settings or with `Config.HandsUpKey`.

## Notifications (2.6.0)
Messages to the player now use rsg-core's notification system (needs rsg-core 2.11.0 or newer): each one has a type (info, success, warning or error) and, where it helps, an icon, and players can review them with `/notifications` or silence the quiet ones with `/dnd`. No settings or behaviour changed.

## Weapon HUD support (2.7.0)
New client export `GetItemLabel(name)`, used by the rsg-hud weapon display.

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

- More realistic default weights (grams): bread 400, bandage 50, phone 200, lockpick 50, outfit bag 2000, backpack 900, 9mm round 12. The other items were already realistic.
- A server that already has items keeps its old weights. Run `sql/update-item-weights.sql` once on the database, then restart rsg-inventory. Weights you changed yourself are not touched.

## 2.9.0: thrown weapons (sticky bombs)

- New item `weapon_stickybomb` (600 g, stacks to 5), sold at Ammu-Nation for $250 (until 2.15.0, see there). Use it to hold it, throw it, press `G` (`Config.DetonateControl`) to set off all bombs you have out. To stop selling them, take the entry out of `Config.Shops.ammunation`.
- Every bomb thrown is taken from the inventory by the server.
- With rsg-anticheat you need 1.3.0 or newer: older versions ban whoever uses one.
- A server that already has items gets the new one from rsg-securityvan, or by running `sql/add-sticky-bomb.sql` once.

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

## 2.23.0: items from ox_inventory and QBCore

The import also reads the item files of other frameworks: `data/items.lua` and `data/weapons.lua` of ox_inventory (also used by Qbox and ESX servers), and `qb-core/shared/items.lua` of QBCore. Copy the file into `itemfiles` and use `/importitems items.lua`, or paste its contents in the admin menu (rsg-admin 1.17.0).

- Taken over: name, label, weight, description, stacking, picture name, minutes until it goes off, food and drink (ox_inventory), weapons with their ammunition.
- Not taken over: what an item does through code of the other framework, and attachments, thrown weapons, launchers and money. The preview lists every item that needs such code, that has no weight, or that is skipped and why.
- Pictures: copy theirs into `html/images` and restart the resource. PNG works too. Until then an item shows an icon.

## 2.24.0: gun workbench

- Ammu-Nation and the Police Armory have a **Gun workbench** button. It shows the weapons you carry, the parts that fit each one, and eight colours.
- Parts sold at that counter can be bought and fitted in one go. Parts you already have are fitted for free, and can be taken off one by one.
- Ten kinds of parts: pistol and rifle flashlights, foregrip, weapon sight, long range scope, suppressors for pistols, rifles and shotguns, and larger magazines for pistols and rifles. Ammu-Nation sells the flashlights and the foregrip. rsg-weaponplant 1.3.0 makes the rest.
- A larger magazine really holds more: reloading fills it. Taking it off gives back the rounds that no longer fit.
- A weapon has one part in each place. A new part swaps with the old one, which goes back to your pockets.
- Colours cost $250, gold and platinum $1,500, back to black $50 (`Config.Gunbench.Tints`), before tax.
- The parts are added by themselves on a server that already has items, and the old pistol flashlight and suppressor now fit more guns. Parts you changed yourself are left alone.

Not tested in game yet.

## 2.25.0: vending machine items
- 7 new items with pictures for rsg-vending: `ecola` and `sprunk` (350 g), `coffee` and `hot_chocolate` (250 g), `crisps` and `chocolate_bar` (50 g), `sweets` (45 g). They fill hunger or thirst.
- A server that already has items gets them from rsg-vending, or by running `sql/add-vending.sql` once.

## 2.26.0: cigarettes and joints
- The general shops sell a pack of cigarettes for $10. rsg-smoking opens it (20 cigarettes) and lets players smoke them. If you keep your own config, add `{ name = 'cigarette_pack', price = 10 }` to a shop.
- New items with pictures: `cigarette_pack` (25 g), `cigarette` (1 g) and `weed_joint` (1 g, the joint of rsg-weedshop). A server that already has items gets them from rsg-smoking, or by running `sql/add-smoking.sql` once.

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

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
