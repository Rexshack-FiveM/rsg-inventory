fx_version 'cerulean'
game 'gta5'
name 'rsg-inventory'
version '2.28.0'
repository 'https://github.com/Rexshack-FiveM/rsg-inventory'
description 'RSG grid inventory'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua' }
client_scripts { 'client/main.lua', 'client/world.lua', 'client/thrown.lua', 'client/weapons.lua', 'client/progress.lua' }
server_scripts {
    '@oxmysql/lib/MySQL.lua', '@rsg-core/shared/economy.lua', 'server/database.lua', 'server/items.lua', 'server/luaitems.lua', 'server/itemfiles.lua', 'server/container.lua', 'server/hooks.lua', 'server/main.lua', 'server/cash.lua',
    'server/weapons.lua', 'server/thrown.lua', 'server/actions.lua', 'server/shops.lua', 'server/gunbench.lua', 'server/api.lua',
}
ui_page 'html/index.html'
files { 'html/*', 'html/images/*.*', 'locales/*.json' }
dependencies { 'rsg-core', 'oxmysql' }
