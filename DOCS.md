# rsg-inventory 0.1.0 - Technical Documentation

> **Platform: FiveM for GTA V Enhanced only.** You need the Enhanced server (Cfx Server, `cfx-server`), and players need GTA V Enhanced and the FiveM for GTA V Enhanced client. This is not built for FiveM Legacy. Enhanced is in early access, and the framework has not yet been tested on a live server.

## Summary
Slot and weight based inventory with drag and drop, hotbar, giving, ground drops and stashes. All changes are made on the server.

| | |
|---|---|
| Version | 0.1.0 |
| Platform | FiveM for GTA V Enhanced (not Legacy) |
| Dependencies | rsg-core, oxmysql |
| Optional | None |
| Database tables | rsg_stashes |
| Exports | AddItem, RemoveItem, GetItemCount, HasItem, CanCarryItem, OpenStash |
| Commands | inventory, hotbar1-5 (key mappings) |
| Interface | NUI grid |

## Contents
1. [Installation](#1-installation)
2. [Architecture](#2-architecture)
3. [How it works](#3-how-it-works)
4. [Configuration](#4-configuration)
5. [Items and commands](#5-items-and-commands)
6. [Exports](#6-exports)
7. [Events and callbacks](#7-events-and-callbacks)
8. [Data and database](#8-data-and-database)
9. [Security](#9-security)
10. [Integration examples](#10-integration-examples)
11. [Localisation](#11-localisation)
12. [Server owner how-tos](#12-server-owner-how-tos)
13. [Troubleshooting](#13-troubleshooting)
14. [Known limitations](#14-known-limitations)

## 1. Installation
Start `ensure rsg-inventory` after rsg-core. Item images are in `html/images`. The table is created automatically; manual option: `Config.AutoCreateTables = false` and import `sql/rsg-inventory.sql`.

## 2. Architecture
| File | Side | Purpose |
|---|---|---|
| config.lua | shared | Settings |
| shared/container.lua | server | Item list logic |
| server/main.lua | server | Exports, moves, drops, stashes, starter items |
| client/main.lua | client | Keys, NUI, drop markers |
| html/ | NUI | Interface |

## 3. How it works
TAB opens the inventory, plus the nearest ground drop within reach. Drag to move, stack or swap; the amount box splits stacks. Right-click or keys 1-5 use an item. Drag to Ground to drop. Drops expire after `DropLifetime` minutes from creation, or when emptied.

## 4. Configuration
| Option | Default | Description |
|---|---|---|
| AutoCreateTables | true | Create table on start |
| PlayerSlots | 40 | Inventory slots |
| PlayerMaxWeight | 30000 | Grams |
| HotbarSlots | 5 | Hotbar size |
| OpenKey | TAB | Default key (players can rebind) |
| DropSlots | 30 | Slots per drop |
| DropMaxWeight | 100000 | Grams per drop |
| DropLifetime | 15 | Minutes |
| Reach | 3.0 | Metres (server allows 1.0 extra) |
| AllowPushToTalkWhileOpen | true | Push-to-talk works with the UI open |
| PushToTalkControls | { 249 } | Controls left enabled |

## 5. Items and commands
| Item | Effect |
|---|---|
| water | +30 thirst, consumed |
| bread | +30 hunger, consumed |
| bandage | +25 health, consumed |
| phone, lockpick | No use action |

Commands `inventory` and `hotbar1` to `hotbar5` are bound to keys.

## 6. Exports
All server side.
- `AddItem(src, name, amount, info, slot)` returns ok, reason (invalid, too_heavy, occupied, no_space)
- `RemoveItem(src, name, amount, slot)` returns boolean
- `GetItemCount(src, name)` returns number
- `HasItem(src, name, amount)` returns boolean
- `CanCarryItem(src, name, amount)` returns boolean
- `OpenStash(src, id, { slots, maxWeight, label, coords })` returns boolean. Size and label apply when the stash is first loaded.

```lua
exports['rsg-inventory']:AddItem(src, 'water', 2)
```

## 7. Events and callbacks
| Name | Direction | Server checks |
|---|---|---|
| rsg-inventory:server:open | internal | logged in, drop in reach |
| rsg-inventory:server:close | internal | none |
| rsg-inventory:server:move | internal | open session, reach, slots, amounts, weight |
| rsg-inventory:server:use | internal | item exists and is useable, 1s cooldown |
| rsg-inventory:server:give | internal | same bucket, distance, amount, receiver space |
| rsg-inventory:client:open, update, drops, heal | internal | to client |

NUI callbacks: close, move, use, give.

## 8. Data and database
Player items: `rsg_characters.inventory`, a JSON list of `{ slot, name, amount, info }`. Stashes: `rsg_stashes` (id, items), saved on each change. Drops are held in memory only.

## 9. Security
The client only asks; the server validates. Stashes can only be opened through the server export, so the calling resource must check job or ownership first.

## 10. Integration examples
```lua
-- server: police-only locker. The event name is a placeholder.
local Core = exports['rsg-core']:GetCoreObject()
RegisterNetEvent('myjob:server:openLocker', function()
    local src = source
    local player = Core.Functions.GetPlayer(src)
    local locker = vector3(452.6, -980.0, 30.7) -- example position
    if not player or player.PlayerData.job.name ~= 'police' then return end
    if #(GetEntityCoords(GetPlayerPed(src)) - locker) > 3.0 then return end
    exports['rsg-inventory']:OpenStash(src, 'police_locker', { slots = 60, label = 'Locker', coords = locker })
end)

-- server: a new useable item (define 'repairkit' in rsg-core/shared/items.lua)
Core.Functions.CreateUseableItem('repairkit', function(src, item)
    exports['rsg-inventory']:RemoveItem(src, 'repairkit', 1, item.slot)
end)
```

## 11. Localisation
en, de, el, es, fr, ja, nl, pl, pt-br, ro. Set with `setr rsg_locale de` in server.cfg (default en). Translations are machine-written and not checked by native speakers.

## 12. Server owner how-tos
Change capacity in config.lua. Replace the placeholder icons with 64px or larger PNGs using the same file names.

## 13. Troubleshooting
| Problem | Cause / fix |
|---|---|
| TAB does nothing | Character not logged in, or the key was rebound in FiveM settings |
| Missing icon | File name must match `image` in items.lua |

## 14. Known limitations
- Not yet run on a live FiveM for GTA V Enhanced server.
- FiveM Legacy is not a target and is not supported.
- No weapons or ammo yet.
- Drops and unsaved player items are lost if the server crashes; drops also vanish on restart.
- Drops show a marker only, no prop. The hotbar has no on-screen display.
- Key mapping descriptions are English only.

Support: https://rexshack.tebex.store
