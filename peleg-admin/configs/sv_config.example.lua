SvConfig = {}

-- Default admin users (license/steam identifiers → permission level)
SvConfig.AdminUsers = {
    -- ['license:YOUR_LICENSE_HERE'] = 'owner',
}

-- Discord Bot Configuration
SvConfig.DiscordBot = {
    Enabled = false, -- Set to false if you don’t want to use the bot
    Token = '',
    GuildId = '',
}

SvConfig.DiscordSync = {
    Enabled = false,
    OnJoin = false,                -- sync when a player joins
    PollIntervalMinutes = 10,     -- periodic resync for online players
    MinPlayerSyncDelayMs = 35000,   -- minimum delay between player sync requests (protects Discord/API rate limits)
    MaxPlayerSyncDelayMs = 50000,  -- maximum delay between player sync requests when server has low player count
    IdleSyncDelayMs = 5000,       -- delay while there are no online players
    RevokeIfMissing = false,       -- remove admin if they no longer hold any mapped role
    PreferHighest = false,         -- pick the highest group among matches
    GroupOrder = { "owner","superadmin","admin","moderator","helper" } -- priority high→low
}

-- Discord Role Mapping (link FiveM groups to Discord roles)
SvConfig.DiscordRoles = {
    ["superadmin"] = "123456789012345678", -- Full permissions
    ["admin"]      = "234567890123456789", -- Standard admin
    ["moderator"]  = "345678901234567890", -- Moderation staff
    ["helper"]     = "456789012345678901", -- Entry-level staff
    ["user"]       = "567890123456789012"  -- Default player
}

-- Discord Webhook Configuration
SvConfig.Discord = {
    Enabled = true,
    DefaultColor = 3066993, -- Default color (green)
    FooterText = "PelegAdmin",
    IncludeTime = true,
    IncludeServerName = true,
    ServerName = "Your Server Name", -- Change this to your server name
    
    -- Example webhook URLs (replace with your actual Discord webhook URLs)
    -- You can get these from Discord by going to Server Settings > Integrations > Webhooks
    -- Example: "https://discord.com/api/webhooks/WEBHOOK_ID/WEBHOOK_TOKEN"
    
    -- Individual webhook URLs for different action types
    Webhooks = {
        -- Player Management Actions
        Ban = "",
        Unban = "",
        Kick = "",
        Warn = "",
        AdminJail = "",
        AdminUnjail = "",
        Heal = "",
        Revive = "",
        Teleport = "",
        Spectate = "",
        Freeze = "",
        Slap = "",
        Screenshot = "",
        
        -- Vehicle Actions
        VehicleSpawn = "",
        VehicleDelete = "",
        VehicleRepair = "",
        VehicleFlip = "",
        VehicleGive = "",
        
        -- Item & Money Actions
        GiveItem = "",
        RemoveItem = "",
        GiveMoney = "",
        RemoveMoney = "",
        GiveWeapon = "",
        RemoveWeapon = "",
        
        -- Server Management
        Announce = "",
        Weather = "",
        Time = "",
        ResourceStart = "",
        ResourceStop = "",
        ResourceRestart = "",
        
        -- Admin Management
        AdminAdd = "",
        AdminRemove = "",
        AdminEdit = "",
        AdminDuty = "",
        GroupCreate = "",
        GroupEdit = "",
        GroupDelete = "",
        
        -- Report System
        PlayerReport = "",
        ReportHandle = "",
        ReportDelete = "",
        ReportAssign = "",
        ReportTranscript = "",
        
        -- Self Options
        SelfOptions = "",
        
        -- Player Events
        PlayerDisconnect = "",
        
        -- Development & Debug
        DevCoords = "",
        DevDebug = "",
        DevInvisible = "",
        DevGodmode = "",
        DevSpeed = "",
        DevClearArea = "",
        
        -- General fallback for any actions not specified above
        General = ""
    },
    
    -- Color codes for different action types
    Colors = {
        Ban = 15158332,      -- Red
        Unban = 3066993,     -- Green
        Kick = 15105570,     -- Orange
        Warn = 16776960,     -- Yellow
        Heal = 3066993,      -- Green
        Revive = 3066993,    -- Green
        Teleport = 3447003,  -- Blue
        Spectate = 10181046, -- Purple
        Freeze = 7506394,    -- Light Blue
        AdminJail = 10181046, -- Purple
        AdminUnjail = 3066993, -- Green
        Slap = 15844367,     -- Gold
        Screenshot = 10181046, -- Purple
        
        VehicleSpawn = 7506394,   -- Light Blue
        VehicleDelete = 15158332, -- Red
        VehicleRepair = 3066993,  -- Green
        VehicleFlip = 15844367,   -- Gold
        VehicleGive = 3447003,    -- Blue
        
        GiveItem = 3066993,       -- Green
        RemoveItem = 15158332,    -- Red
        GiveMoney = 15844367,     -- Gold
        RemoveMoney = 15158332,   -- Red
        GiveWeapon = 15158332,    -- Red
        RemoveWeapon = 15158332,  -- Red
        
        Announce = 3447003,       -- Blue
        Weather = 7506394,        -- Light Blue
        Time = 10181046,          -- Purple
        ResourceStart = 3066993,  -- Green
        ResourceStop = 15158332,  -- Red
        ResourceRestart = 15105570, -- Orange
        
        AdminAdd = 3066993,       -- Green
        AdminRemove = 15158332,   -- Red
        AdminEdit = 15105570,     -- Orange
        AdminDuty = 3447003,      -- Blue
        GroupCreate = 3066993,    -- Green
        GroupEdit = 15105570,     -- Orange
        GroupDelete = 15158332,   -- Red
        
        PlayerReport = 16776960,  -- Yellow
        ReportHandle = 3066993,   -- Green
        ReportDelete = 15158332,  -- Red
        ReportAssign = 3447003,   -- Blue
        ReportTranscript = 10181046, -- Purple
        
        SelfOptions = 10181046,   -- Purple
        PlayerDisconnect = 9807270, -- Gray
        
        DevCoords = 10181046,     -- Purple
        DevDebug = 10181046,      -- Purple
        DevInvisible = 10181046,  -- Purple
        DevGodmode = 10181046,    -- Purple
        DevSpeed = 10181046,      -- Purple
        DevClearArea = 10181046,  -- Purple
        
        General = 3066993         -- Green
    },
    
    -- Action titles for Discord embeds
    Titles = {
        Ban = "Player Banned",
        Unban = "Player Unbanned", 
        Kick = "Player Kicked",
        Warn = "Player Warned",
        AdminJail = "Player Admin Jailed",
        AdminUnjail = "Admin Jail Removed",
        Heal = "Player Healed",
        Revive = "Player Revived",
        Teleport = "Player Teleported",
        Spectate = "Player Spectated",
        Freeze = "Player Frozen/Unfrozen",
        Slap = "Player Slapped",
        Screenshot = "Screenshot Taken",
        
        VehicleSpawn = "Vehicle Spawned",
        VehicleDelete = "Vehicle Deleted",
        VehicleRepair = "Vehicle Repaired",
        VehicleFlip = "Vehicle Flipped",
        VehicleGive = "Vehicle Given",
        
        GiveItem = "Item Given",
        RemoveItem = "Item Removed",
        GiveMoney = "Money Given",
        RemoveMoney = "Money Removed",
        GiveWeapon = "Weapon Given",
        RemoveWeapon = "Weapon Removed",
        
        Announce = "Server Announcement",
        Weather = "Weather Changed",
        Time = "Time Changed",
        ResourceStart = "Resource Started",
        ResourceStop = "Resource Stopped",
        ResourceRestart = "Resource Restarted",
        
        AdminAdd = "Admin Added",
        AdminRemove = "Admin Removed",
        AdminEdit = "Admin Edited",
        AdminDuty = "Admin Duty Toggled",
        GroupCreate = "Group Created",
        GroupEdit = "Group Edited",
        GroupDelete = "Group Deleted",
        
        PlayerReport = "Player Report",
        ReportHandle = "Report Handled",
        ReportDelete = "Report Deleted",
        ReportAssign = "Report Assigned",
        ReportTranscript = "Report Transcript",
        
        SelfOptions = "Self Options Used",
        PlayerDisconnect = "Player Disconnected",
        
        DevCoords = "Coordinates Displayed",
        DevDebug = "Debug Mode Toggled",
        DevInvisible = "Invisible Mode Toggled",
        DevGodmode = "God Mode Toggled",
        DevSpeed = "Speed Mode Toggled",
        DevClearArea = "Area Cleared",
        
        General = "Admin Action"
    }
}

-- Logging Configuration
SvConfig.Logging = {
    -- Enable/disable different logging types
    EnableDatabaseLogging = true,
    EnableDiscordLogging = true,
    
    -- Log levels
    LogLevels = {
        INFO = 1,
        WARNING = 2,
        ERROR = 3,
        CRITICAL = 4
    },
    
    -- Minimum log level to send to Discord
    MinDiscordLogLevel = 1, -- INFO and above
    
    -- Include additional information in logs
    IncludePlayerIdentifiers = true,
    IncludePlayerIpsInLogs = true,
    IncludePlayerCoords = false,
    IncludeTimestamp = true,
    IncludeServerInfo = true
}

SvConfig.AdminJail = {
    Enabled = true,
    Coords = { x = -522.0815, y = -989.0822, z = 24.0728, heading = 246.1323 },
    Bucket = math.random(1, 10000),
    EnforceIntervalMs = 10000,
    AllowedRadius = 25.0,
    TeleportBackOnLeaveRadius = true,
    DiscordWebhook = "",
    PermanentSeconds = 365 * 24 * 60 * 60,
}
