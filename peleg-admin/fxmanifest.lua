fx_version 'cerulean'

game 'gta5'

author 'Peleg'
description 'Advanced Admin Panel with Multi-Framework Support'
version '1.0.0'

ui_page 'src/web/build/index.html'

files {
    "src/renderer/module/*.js",
    "src/renderer/module/animation/tracks/*.js",
    "src/renderer/module/animation/*.js",
    "src/renderer/module/audio/*js",
    "src/renderer/module/cameras/*.js",
    "src/renderer/module/core/*.js",
    "src/renderer/module/extras/core/*.js",
    "src/renderer/module/extras/curves/*.js",
    "src/renderer/module/extras/objects/*.js",
    "src/renderer/module/extras/*.js",
    "src/renderer/module/geometries/*.js",
    "src/renderer/module/helpers/*.js",
    "src/renderer/module/lights/*.js",
    "src/renderer/module/loaders/*.js",
    "src/renderer/module/materials/*.js",
    "src/renderer/module/math/interpolants/*.js",
    "src/renderer/module/math/*.js",
    "src/renderer/module/objects/*.js",
    "src/renderer/module/renderers/shaders/*.js",
    "src/renderer/module/renderers/shaders/ShaderChunk/*.js",
    "src/renderer/module/renderers/shaders/ShaderLib/*.js",
    "src/renderer/module/renderers/webgl/*.js",
    "src/renderer/module/renderers/webvr/*.js",
    "src/renderer/module/renderers/*.js",
    "src/renderer/module/scenes/*.js",
    "src/renderer/module/textures/*.js",
    "src/renderer/script.js",
    'src/web/build/index.html',
    'src/web/build/assets/*.js',
    'src/web/build/assets/*.css',
    'src/web/build/assets/*.ttf',
    'src/web/build/assets/*.woff',
    'src/web/build/assets/*.woff2',
    'src/web/build/assets/*.svg',
    'src/web/build/assets/*.png',
    'src/web/build/assets/*.ico',
    'src/web/build/assets/*',
    'src/web/build/assets/**/*',
    'src/web/build/logo.png',
    'src/web/build/*.mp3'

}

shared_scripts {
    '@ox_lib/init.lua',
    'configs/config.lua',
    'configs/framework.lua',
    'src/shared/locale.lua',
    'locales/*.lua',
    'src/shared/utils.lua',
    'src/shared/callbacks.lua',
    'src/bridge/bridge.lua',
    'src/bridge/public.lua',
    'src/bridge/frameworks/vrp/00_init.lua',
    'src/bridge/frameworks/**/*.lua',
    'src/bridge/inventories/*.lua'

}

client_scripts {
    'src/client/main.lua',
    'src/client/api/*.lua',
    'src/client/common.lua',
    'src/client/commands.lua',
    'src/client/ui.lua',
    'src/client/modules/nui.lua',
    'src/client/modules/actions/*.lua',
    'src/client/modules/dashboard/*.lua',
    'src/client/modules/logs/*.lua',
    'src/client/modules/permissions/*.lua',
    'src/client/modules/players/*.lua',
    'src/client/modules/players/submodules/*.lua',
    'src/client/modules/reports/*.lua',
    'src/client/modules/self/main.lua',
    'src/client/modules/self/submodules/other.lua',
    'src/client/modules/self/submodules/noclip.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'configs/sv_config.lua',
    'src/server/main.lua',
    'src/server/api/*.lua',
    'src/server/common.lua',
    'src/server/modules/console.lua',
    'src/server/commands.lua',
    'src/server/modules/database.lua',
    'src/server/modules/events.lua',
    'src/server/modules/ban_manager.lua',
    'src/server/modules/dashboard/*.lua',
    'src/server/modules/logs/*.lua',
    'src/server/modules/logs/submodules/*.lua',
    'src/server/passwords.js',
    'src/server/modules/permissions/*.lua',
    'src/server/modules/permissions/submodules/*.lua',
    'src/server/modules/players/*.lua',
    'src/server/modules/players/submodules/*.lua',
    'src/server/modules/reports/*.lua',
    'src/server/modules/self/*.lua',
    'src/server/modules/self/submodules/*.lua',
    'src/server/version.lua'
}

dependencies {
    '/server:5848',
    '/onesync',
    'ox_lib',
    'oxmysql'
}

lua54 'yes'
