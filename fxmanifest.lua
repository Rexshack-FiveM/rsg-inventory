fx_version 'cerulean'
game 'gta5'
name 'rsg-inventory'
version '2.1.0'
repository 'https://github.com/Rexshack-FiveM/rsg-inventory'
description 'RSG grid inventory'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/items.lua' }
client_script 'client/main.lua'
server_scripts { '@oxmysql/lib/MySQL.lua', 'server/container.lua', 'server/main.lua' }
ui_page 'html/index.html'
files { 'html/*', 'html/images/*.webp', 'locales/*.json' }
dependency 'rsg-core'
