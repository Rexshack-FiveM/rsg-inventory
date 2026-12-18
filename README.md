# rsg-inventory 2.2.0

> **For FiveM for GTA V Enhanced only.** Not tested on FiveM Legacy, and not for RedM.

Grid inventory with weight, stacks and item metadata, a hotbar, timed item use with decay and durability, weapons as items (ammo, serials, wear, attachments), shops, crafting benches, stashes (shared, job, personal, temporary), vehicle trunks and gloveboxes, dumpsters, bags, ground drops, giving, searching players, hooks for other resources and Discord logging.

Your cash is an item too. Requires oxmysql and rsg-core 2.3.1 or later. Add `ensure rsg-inventory` to server.cfg after its dependencies. Tables are created automatically; `sql/rsg-inventory.sql` is the manual option.

Settings: `shared/config.lua`. Items: `shared/items.lua`. Item images are WebP files in `html/images`, 96x96, named after the item (e.g. `water.webp`).

Keys (rebindable in game settings): TAB opens, 1-5 use the hotbar, Z shows the hotbar, R reloads, H raises your hands. Double click uses an item, right click opens a menu, Ctrl+click moves it to or from the other side, Shift+drag moves half a stack.

See DOCS.md for configuration, the API and hooks.
