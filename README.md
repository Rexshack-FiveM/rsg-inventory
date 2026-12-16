# rsg-inventory

> **For FiveM for GTA V Enhanced only.** Not tested on FiveM Legacy, and not for RedM.

Grid inventory with weight, stacks, split, hotbar, give, ground drops and stashes.

Requires oxmysql and rsg-core. Add `ensure rsg-inventory` to server.cfg after its dependencies. Tables are created automatically; `sql/rsg-inventory.sql` is the manual option.

Settings and items: `shared/items.lua`. Item images are WebP files in `html/images`, 96x96, named after the item (e.g. `water.webp`). Keys: TAB opens, 1-5 uses the hotbar (rebindable in game settings).

See DOCS.md for the API.

Double click uses an item, right click moves it to or from an open stash or drop.
