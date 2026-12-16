# rsg-inventory documentation

> **For FiveM for GTA V Enhanced only.** Not tested on FiveM Legacy, and not for RedM.

## Overview
Grid inventory with weight, stacks, split, hotbar, give, ground drops and stashes.

## Configuration
Settings and items: `shared/items.lua`. Keys: TAB opens, 1-5 uses the hotbar (rebindable in game settings).

## API
Server exports: `AddItem(src, name, count)`, `RemoveItem`, `GetItemCount(src, name)`, `OpenStash(src, id)` (check access before calling).

Server event: `rsg-inventory:server:itemUsed (src, name, slot)`. Command (ace restricted): `/giveitem`.

## Database
`rsg_stashes` (player items are stored with the character)

## Languages
en, de, el, es, fr, ja, nl, pl, pt-br, ro

## Known limitations
Not yet run on a live Enhanced server. Item labels are not translated.
