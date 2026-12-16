# rsg-inventory documentation

> **For FiveM for GTA V Enhanced only.** Not tested on FiveM Legacy, and not for RedM.

## Overview
Grid inventory with weight, stacks, split, hotbar, give, ground drops and stashes.

## Configuration
Settings and items: `shared/items.lua`. Keys: TAB opens, 1-5 uses the hotbar (rebindable in game settings).

## Item images
Put a WebP file in `html/images` named after the item, such as `water.webp`. To use a different file name, add `image = 'name.webp'` to the item in `shared/items.lua`. Images are 96x96 with a transparent background by default, and are shown at 96x96. Items without an image show their label. Restart the resource after adding images.

## API
Server exports: `AddItem(src, name, count)`, `RemoveItem`, `GetItemCount(src, name)`, `OpenStash(src, id)` (check access before calling).

Server event: `rsg-inventory:server:itemUsed (src, name, slot)`. Command (ace restricted): `/giveitem`.

## Database
`rsg_stashes` (player items are stored with the character)

## Languages
en, de, el, es, fr, ja, nl, pl, pt-br, ro

## Known limitations
Not yet run on a live Enhanced server. Item labels are not translated.

## Controls and rules
- Double click uses an item. Right click moves a stack to or from an open stash or drop. ESC or TAB closes.
- Downed players cannot use, move, drop or give items.
- A stash or drop closes if the player moves more than 5 m away from where it was opened.
