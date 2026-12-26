fx_version 'cerulean'
game 'gta5'
name 'rsg-fishing'
author 'RexShack'
version '1.0.2'
repository 'https://github.com/Rexshack-FiveM/rsg-fishing'
description 'RSG fishing for FiveM for GTA V Enhanced: fish from the shore or from a boat, reel the fish in, sell the catch by weight and hold the server record'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/fish.lua', 'shared/places.lua' }
client_scripts { 'shared/reel.lua', 'client/main.lua', 'client/fishing.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@rsg-core/shared/economy.lua', 'shared/reel.lua', 'server/main.lua', 'server/fishing.lua', 'server/boats.lua', 'server/market.lua' }
ui_page 'html/index.html'
files { 'html/*', 'html/images/*', 'locales/*.json' }
dependencies { 'rsg-core', 'rsg-inventory', 'oxmysql' }
