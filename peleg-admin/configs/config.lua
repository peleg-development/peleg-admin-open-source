-----------------------------------------------
-- NOTE: admin panel command is /adminmenu
-- NOTE: quick panel command is /admin
-----------------------------------------------

Config                = {}
Config.Locale         =
'en' -- Available locale files: locales/en.lua, locales/es.lua, locales/he.lua, locales/pt.lua, locales/fr.lua, locales/bg.lua, locales/ru.lua

Config.EnableKeybinds = true
Config.AdminMenuKey   = 'F5'
Config.NoClipKey      = 'F4'
Config.ReportsSystem  = true -- enabled or disabled

Config.AdminDuty      = {
    Enabled = true,      -- Enable/disable admin duty system entirely
    DefaultOnDuty = true -- Default duty state for admins when they join (true = on duty)
}

Config.Medical  = {
    ReviveAdapters = {
        { resources = { 'wasabi_ambulance' },                                        type = 'export',      export = 'RevivePlayer' },
        { resources = { 'qb-ambulancejob', 'qbx_ambulancejob', 'qbx-ambulancejob' }, type = 'clientEvent', event = 'hospital:client:Revive' },
        { resources = { 'esx_ambulancejob' },                                        type = 'clientEvent', event = 'esx_ambulancejob:revive' }
    }
}

Config.Comserve = {
    Enabled = true,
    DefaultTasks = 10,
    MinTasks = 1,
    MaxTasks = 250,
    TeleportOnAssign = true,
    ReturnLocation = { x = 240.2202, y = -933.62, z = 30.69, h = 144.25 }, -- Used only when a pre-comserve location could not be captured.
    TeleportEachTask = false,
    ActionDurationMs = 4500,
    AnimationScenario = 'WORLD_HUMAN_JANITOR',
    InteractionRadius = 2.0,
    MaxDistance = 140.0,
    DistancePenalty = {
        Enabled = true,
        ExtraTasks = 2,
        CooldownMs = 15000
    },
    Clothing = {
        RestoreOnFinish = true,
        Male = {
            Components = {
                { componentId = 3,  drawable = 66, texture = 0, palette = 0 },
                { componentId = 4,  drawable = 39, texture = 0, palette = 0 },
                { componentId = 6,  drawable = 25, texture = 0, palette = 0 },
                { componentId = 8,  drawable = 15, texture = 0, palette = 0 },
                { componentId = 11, drawable = 66, texture = 0, palette = 0 }
            },
            Props = {
                { propId = 0, drawable = -1, texture = 0 }
            }
        },
        Female = {
            Components = {
                { componentId = 3,  drawable = 88, texture = 0, palette = 0 },
                { componentId = 4,  drawable = 41, texture = 0, palette = 0 },
                { componentId = 6,  drawable = 25, texture = 0, palette = 0 },
                { componentId = 8,  drawable = 6,  texture = 0, palette = 0 },
                { componentId = 11, drawable = 59, texture = 0, palette = 0 }
            },
            Props = {
                { propId = 0, drawable = -1, texture = 0 }
            }
        }
    },
    Locations = {
        { x = 3090.4307, y = -4728.7891, z = 15.2626, h = 239.4440 },
        { x = 3084.2620, y = -4745.8662, z = 15.2663, h = 159.9435 },
        { x = 3084.2620, y = -4745.8662, z = 15.2663, h = 159.9435 },
        { x = 3089.3000, y = -4775.9653, z = 15.2616, h = 222.9062 },
        { x = 3104.7908, y = -4776.2788, z = 15.2601, h = 264.3808 },
        { x = 3106.7791, y = -4790.2114, z = 15.2507, h = 164.2940 },
        { x = 3087.2227, y = -4801.4004, z = 15.2616, h = 115.6126 },
        { x = 3070.8496, y = -4788.5220, z = 15.2630, h = 34.4790 },
        { x = 3060.3831, y = -4757.6362, z = 15.2627, h = 18.6150 },
        { x = 3057.9734, y = -4731.3936, z = 15.2616, h = 323.8403 }
    }
}


Config.DefualtGarage =
'pillboxgarage' -- incase your garage system is using diffrent garages change this to ur main one..


Config.DefaultPermissionLevel   = 'user' -- Default Permission Level
Config.GroupPermissions         = {      -- Defualt Created Groups if u delete them ingame they wont come back until all db is cleared
    ['user'] = {
        'player.report'
    },

    ['helper'] = {
        -- Basic
        'admin.menu',
        'admin.view',
        'player.report',
        'self.heal',
        'self.noclip',
        'self.godmode',
        'player.feed',
        -- Limited player mgmt
        'player.list',
        'player.info',
        'player.spectate',
        'player.teleport.marker',
    },

    ['moderator'] = {
        -- All helper permissions
        'admin.menu',
        'admin.view',
        'player.report',
        'self.heal',
        'self.armor',
        'self.noclip',
        'self.godmode',

        -- Extended player mgmt
        'player.list',
        'player.info',
        'player.teleport.to',
        'player.teleport.marker',
        'player.bring',
        'player.goto',
        'player.spectate',
        'player.freeze',
        'player.kick',
        'player.warn',
        'admin.warn',
        'player.message',
        'player.cuff',
        'player.heal',
        'player.revive',
        'admin.jail',
        'admin.jail.remove',
        'player.comserve',
        'player.comserve.remove',
        'player.clothing',

        -- Basic vehicle mgmt
        'vehicle.spawn',
        'vehicle.delete',
        'vehicle.repair',
        'vehicle.give',
        'vehicle.remove',

        -- Reports
        'report.view',
        'report.handle',
        'report.respond',

        -- Server basics
        'server.announce',
    },

    ['admin'] = {
        -- All moderator permissions + advanced
        'admin.menu',
        'admin.view',
        'player.*',
        'vehicle.*',
        'item.*',
        'money.*',
        'weapon.*',
        'ban.add',
        'ban.remove',
        'ban.view',
        'ban.edit',
        'ban.temp',
        'report.*',
        'server.announce',
        'server.weather',
        'server.time',
        'dev.coords',
        'dev.invisible',
        'dev.godmode',
        'dev.superjump',
        'dev.fastrun',
        'self.infiniteammo',
        'self.noragdoll',
        'self.nightvision',
        'self.thermalvision',
        'vehicle.engine',
        'vehicle.licenseplate',
        'vehicle.performance',
    },

    ['superadmin'] = {
        -- Most perms except critical admin management
        'admin.menu',
        'admin.view',
        'player.*',
        'vehicle.*',
        'item.*',
        'money.*',
        'weapon.*',
        'ban.*',
        'report.*',
        'server.*',
        'dev.*',
        'admin.add',
        'admin.edit',
        'admin.admins.manage',
        'admin.groups.create',
        'admin.groups.edit',
        'admin.logs.view',
        'admin.console',
    },

    ['owner'] = {
        '*',
        'web.passwords', -- All permissions
    }
}

Config.DefaultGroupFrameworkMap = {
    owner = 'god',
    ['superadmin'] = 'admin',
    admin = 'admin',
    moderator = 'mod',
    helper = 'mod',
    user = 'user',
    ['super admin'] = 'admin'
}

Config.FrameworkGroupOptions    = {
    qb = { 'god', 'admin', 'mod', 'user' },
    qbx = { 'god', 'admin', 'mod', 'user' },
    esx = { 'superadmin', 'admin', 'mod', 'user' },
    vrp = { 'admin', 'moderator', 'user' },
    standalone = { 'owner', 'admin', 'mod', 'user' },
    default = { 'god', 'admin', 'mod', 'user' }
}

Config.CommandPermissions       = {
    -- Punishment
    ['ban']         = 'ban.add',
    ['kick']        = 'player.kick',

    -- Player mgmt
    ['bring']       = 'player.bring',
    ['goto']        = 'player.goto',
    ['spec']        = 'player.spectate',
    ['spectate']    = 'player.spectate',
    ['freeze']      = 'player.freeze',
    ['revive']      = 'player.revive',
    ['heal']        = 'player.heal',
    ['slay']        = 'player.slap',
    ['kill']        = 'player.slap',

    -- Self/dev
    ['god']         = 'dev.godmode',
    ['invisible']   = 'dev.invisible',
    ['noclip']      = 'self.noclip',
    ['tpm']         = 'player.teleport.marker',

    -- Items/Money/Vehicles
    ['giveitem']    = 'item.give',
    ['givemoney']   = 'money.give',
    ['givevehicle'] = 'vehicle.give',
    ['car']         = 'vehicle.spawn,vehicle.givekeys',
    ['dv']          = 'vehicle.delete',
    ['setmodel']    = 'player.setmodel',
    ['setammo']     = 'player.setammo',

    -- Server
    ['announce']    = 'server.announce',
    ['weather']     = 'server.weather',
    ['time']        = 'server.time',
    ['screenshot']  = 'player.screenshot',
    ['cleararea']   = 'dev.clear_area',

    -- Admin mgmt (placeholders)
    ['setjob']      = 'admin.setjob',
    ['setrank']     = 'admin.edit',
}

-- Default Permissions ( DO NOT EDIT THIS )
Config.Permissions              = {
    -- Basic Access
    ['basic'] = {
        'admin.menu',
        'admin.view',
        'player.report',
        'self.heal',
        'self.armor',
        'self.noclip',
        'self.godmode',
        'self.infiniteammo',
        'self.noragdoll',
        'self.nightvision',
        'self.thermalvision',
    },

    -- Player Management
    ['player_management'] = {
        'player.list',
        'player.info',
        'player.teleport.to',
        'player.teleport.marker',
        'player.bring',
        'player.goto',
        'player.spectate',
        'player.freeze',
        'player.kick',
        'player.warn',
        'admin.warn',
        'player.heal',
        'player.revive',
        'player.slap',
        'player.burn',
        'player.screenshot',
        'player.message',
        'player.cuff',
        'player.setmodel',
        'player.feed',
        'player.clothing',
        'player.setammo',
        'admin.jail',
        'admin.jail.remove',
        'admin.givemoney',
        "admin.setjob",
        'player.comserve',
        'player.comserve.remove',
    },

    -- Vehicle Management
    ['vehicle_management'] = {
        'vehicle.spawn',
        'vehicle.delete',
        'vehicle.repair',
        'vehicle.flip',
        'vehicle.give',
        'vehicle.list',
        'vehicle.manage_all',
        'vehicle.give',
        'vehicle.remove',
        'vehicle.clean',
        'vehicle.engine',
        'vehicle.licenseplate',
        'vehicle.performance',
        'vehicle.givekeys'
    },

    -- Inventory & Money Management
    ['inventory_management'] = {
        'item.give',
        'item.remove',
        'item.view',
        'money.give',
        'money.remove',
        'weapon.give',
        'weapon.remove',
    },

    -- Punishment System
    ['punishment_system'] = {
        'ban.add',
        'ban.remove',
        'ban.view',
        'ban.edit',
        'ban.temp',
        'ban.permanent',
        'ban.offline',
        'player.comserve',
        'player.comserve.remove',

    },

    -- Report Management
    ['report_management'] = {
        'report.view',
        'report.handle',
        'report.delete',
        'report.assign',
        'report.respond',
    },

    -- Server Management
    ['server_management'] = {
        'server.announce',
        'server.weather',
        'server.time',
        'server.restart',
        'server.resource.start',
        'server.resource.stop',
        'server.resource.restart',
        'server.logs',
        'server.stats',
    },

    -- Admin Management
    ['admin_management'] = {
        'admin.add',
        'admin.remove',
        'admin.edit',
        'web.passwords',
        'admin.groups.create',
        'admin.groups.edit',
        'admin.groups.delete',
        'admin.permissions.view',
        'admin.logs.view',
        'admin.admins.manage',
        'admin.console',
    },

    -- Development / Debug
    ['development'] = {
        'dev.coords',
        'dev.debug',
        'dev.invisible',
        'dev.godmode',
        'dev.speed',
        'dev.clear_area',
        'dev.entity_info',
        'dev.superjump',
        'dev.fastrun',
    }
}

-- Framework configuration
-- Options: 'standalone', 'esx', 'qb', 'qbx', 'vrp', 'auto'
Config.Framework                = 'auto'
-- Inventory system configuration
-- Options: 'qb', 'esx', 'qbx', 'ox_inv', 'vrp', 'qs_inv', 'auto'
Config.InventorySystem          = 'auto'

Config.PlayerManagement         = {
    EnableJobManagement = false,  -- vRP only
    EnableGangManagement = false, -- vRP only
    EnableGroupManagement = true, -- vRP only
    JobEditorMode = 'auto',       -- auto = ESX uses text input, others use select. Options: auto, select, input
    GangEditorMode = 'auto',      -- auto = ESX uses text input, others use select. Options: auto, select, input
    VrpGroupTypes = {},           -- empty = all discovered vRP groups
    VrpOxMoneyItems = {
        cash = 'money',
        crypto = 'dirty_money'
    }
}

Config.DefaultWeather           = 'CLEAR'
Config.DefaultTime              = { hour = 12, minute = 0 }

Config.SecureServe              = false -- set true if you have SecureServe
Config.Debug                    = false
