fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rsg-inventory'
author 'RexShack'
description 'Grid inventory for RSG Framework'
version '0.1.0'

shared_scripts { '@rsg-core/shared/locale.lua', 'locales/*.lua', 'config.lua' }
client_scripts { 'client/main.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', 'shared/container.lua', 'server/main.lua' }
ui_page 'html/index.html'
files { 'html/index.html', 'html/style.css', 'html/app.js', 'html/images/*.png' }
dependencies { 'rsg-core', 'oxmysql' }
