fx_version 'cerulean'
game 'gta5'
author 'FEX'
version '1.0.0'
shared_scripts { '@ox_lib/init.lua', 'config.lua' }
client_script 'client.lua'
server_script 'server.lua'
dependencies { 'ox_lib', '/onesync' }
ui_page 'audio/index.html'
files { 'audio/index.html', 'audio/fex.wav' }
