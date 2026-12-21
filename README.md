# rsg-inventory 2.3.0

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
