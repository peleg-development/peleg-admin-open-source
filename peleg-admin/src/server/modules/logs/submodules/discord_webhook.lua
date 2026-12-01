---@class DiscordWebhook
DiscordWebhook = {}

/**
 * Send a Discord webhook message
 * @param actionType string - The type of action (e.g., 'Ban', 'Kick', etc.)
 * @param adminName string - Name of the admin performing the action
 * @param targetName string - Name of the target player (if applicable)
 * @param reason string - Reason for the action
 * @param additionalData table - Additional data to include in the embed
 */
function DiscordWebhook.Send(actionType, adminName, targetName, reason, additionalData)
    if not SvConfig.Discord.Enabled then
        return
    end
    
    local webhookUrl = SvConfig.Discord.Webhooks[actionType] or SvConfig.Discord.Webhooks.General
    if not webhookUrl or webhookUrl == "" then
        print("^3[DEBUG] No webhook URL configured for action: " .. actionType .. "^7")
        return
    end
    
    -- Validate webhook URL format (more flexible)
    if not webhookUrl:match("^https://discord%.com/api/webhooks/%d+/[%w%-_%.]+$") then
        print("^1[ERROR] Invalid Discord webhook URL format for action: " .. actionType .. "^7")
        return
    end
    
    local color = SvConfig.Discord.Colors[actionType] or SvConfig.Discord.DefaultColor
    local title = SvConfig.Discord.Titles[actionType] or "Admin Action"

    local function normalizeFieldName(value)
        local fieldName = tostring(value or "Details")
        if #fieldName > 256 then
            fieldName = fieldName:sub(1, 253) .. "..."
        end
        return fieldName
    end

    local function normalizeFieldValue(value)
        local text = tostring(value or "")
        if #text > 1000 then
            text = text:sub(1, 997) .. "..."
        end
        return text
    end
    
    -- Build fields array for better organization
    local fields = {}
    
    -- Admin information field
    if adminName then
        local adminValue = "```yaml\nName: " .. adminName .. "\n```"
        if additionalData and additionalData["Admin Identifiers"] then
            adminValue = adminValue .. "\n" .. additionalData["Admin Identifiers"]
        end
        table.insert(fields, {
            name = "👤 **ADMIN**",
            value = adminValue,
            inline = true
        })
    end
    
    -- Target information field (show target even if it's the same as admin)
    if targetName and targetName ~= "" then
        local targetValue = "```yaml\nName: " .. targetName .. "\n```"
        if additionalData and additionalData["Target Identifiers"] then
            targetValue = targetValue .. "\n" .. additionalData["Target Identifiers"]
        end
        table.insert(fields, {
            name = "🎯 **TARGET**", 
            value = targetValue,
            inline = true
        })
    end
    
    -- Action details
    if reason and reason ~= "" then
        table.insert(fields, {
            name = "📋 **ACTION DETAILS**",
            value = "```\n" .. reason .. "\n```",
            inline = false
        })
    end
    
    -- Additional data fields (excluding identifier fields as they're now in the main fields)
    if additionalData and type(additionalData) == "table" then
        local dataFields = {}
        local additionalIsArray = type(additionalData[1]) == "table"

        local function pushDataField(key, value, inlineOverride)
            if #fields + #dataFields >= 25 then
                return false
            end
            if value == nil or value == "" then
                return true
            end

            local fieldName = normalizeFieldName(key)
            local formattedValue = normalizeFieldValue(value)
            if not formattedValue:match("^`") then
                formattedValue = "`" .. formattedValue .. "`"
            end

            dataFields[#dataFields + 1] = {
                name = fieldName,
                value = formattedValue,
                inline = inlineOverride ~= nil and inlineOverride or (#formattedValue <= 64)
            }

            return true
        end

        if additionalIsArray then
            for _, item in ipairs(additionalData) do
                if type(item) == "table" then
                    local key = item.name or item.key or "Details"
                    local value = item.value
                    if not pushDataField(key, value, item.inline) then
                        break
                    end
                end
            end
        else
            for key, value in pairs(additionalData) do
                if key ~= "Admin Identifiers" and key ~= "Target Identifiers" then
                    if not pushDataField(key, value, nil) then
                        break
                    end
                end
            end
        end

        -- Add data fields if any exist
        if #dataFields > 0 then
            for _, field in ipairs(dataFields) do
                if #fields >= 25 then
                    break
                end
                table.insert(fields, field)
            end
        end
    end
    
    -- Build the embed
    local embed = {
        title = title,
        description = nil,
        color = color,
        fields = fields
    }
    
    -- Add timestamp if enabled
    if SvConfig.Discord.IncludeTime then
        local time = os.time()
        local timeTable = os.date("!*t", time)
        embed.timestamp = string.format("%04d-%02d-%02dT%02d:%02d:%02dZ", 
            timeTable.year, timeTable.month, timeTable.day, 
            timeTable.hour, timeTable.min, timeTable.sec)
    end
    
    -- Add footer
    if SvConfig.Discord.FooterText then
        embed.footer = {
            text = SvConfig.Discord.FooterText
        }
    end
    
    -- Add server name if enabled
    if SvConfig.Discord.IncludeServerName and SvConfig.Discord.ServerName then
        embed.author = {
            name = SvConfig.Discord.ServerName
        }
    end
    
    -- Prepare the webhook payload
    local payload = {
        embeds = {embed},
        allowed_mentions = { parse = {} }
    }
    
    -- Send the webhook
    local payloadJson = json.encode(payload)
    
    PerformHttpRequest(webhookUrl, function(err, text, headers)
        if err < 200 or err >= 300 then
            print("^1[ERROR] Failed to send Discord webhook for action: " .. actionType .. " - Error: " .. tostring(err) .. "^7")
        else
            print("^2[SUCCESS] Discord webhook sent for action: " .. actionType .. "^7")
        end
    end, 'POST', payloadJson, { ['Content-Type'] = 'application/json' })
end

/**
 * Log admin action with proper formatting
 * @param actionType string - The type of action
 * @param adminId number - Admin player ID
 * @param targetId number - Target player ID (optional)
 * @param reason string - Reason for action (optional)
 * @param additionalData table - Additional data (optional)
 */
function DiscordWebhook.LogAction(actionType, adminId, targetId, reason, additionalData)
    if not SvConfig.Discord.Enabled then
        return
    end
    
    local adminName = "Console"
    local targetName = nil
    
    -- Get admin name
    if adminId and adminId > 0 then
        adminName = GetPlayerName(adminId) or "Unknown Admin"
    end
    
    -- Get target name
    if targetId and targetId > 0 then
        targetName = GetPlayerName(targetId) or "Unknown Player"
    end
    
    -- Send to Discord
    DiscordWebhook.Send(actionType, adminName, targetName, reason, additionalData)
end

/**
 * Log admin action with string identifiers instead of player IDs
 * @param actionType string - The type of action
 * @param adminIdentifier string - Admin identifier
 * @param targetIdentifier string - Target identifier (optional)
 * @param reason string - Reason for action (optional)
 * @param additionalData table - Additional data (optional)
 */
function DiscordWebhook.LogActionByIdentifier(actionType, adminIdentifier, targetIdentifier, reason, additionalData)
    if not SvConfig.Discord.Enabled then
        return
    end
    local adminName = "Console"
    local targetName = nil
    
    -- Get admin name from identifier
    if adminIdentifier and adminIdentifier ~= "" then
        -- Try to find online player first
        local players = GetPlayers()
        for _, playerId in ipairs(players) do
            local identifiers = GetPlayerIdentifiers(playerId)
            for _, identifier in ipairs(identifiers) do
                if identifier == adminIdentifier then
                    adminName = GetPlayerName(playerId) or "Unknown Admin"
                    break
                end
            end
        end
        
        -- If not found online, check database for offline players
        if adminName == "Console" and Database then
            -- Try to find player by license identifier in peleg_player_data
            local playerData = Database.fetchSingle("SELECT data FROM peleg_player_data WHERE license = ? LIMIT 1", {adminIdentifier})
            if playerData and playerData.data then
                local success, parsed = pcall(json.decode, playerData.data)
                if success and parsed and parsed.name then
                    adminName = parsed.name
                end
            end
            
            -- If not found by license, try to find by any identifier in the data
            if adminName == "Console" then
                local playerData = Database.fetchSingle("SELECT data FROM peleg_player_data WHERE data LIKE ? LIMIT 1", {'%"' .. adminIdentifier .. '"%'})
                if playerData and playerData.data then
                    local success, parsed = pcall(json.decode, playerData.data)
                    if success and parsed and parsed.name then
                        adminName = parsed.name
                    end
                end
            end
            
            -- Try to find by Steam identifier specifically
            if adminName == "Console" and adminIdentifier:match("steam:") then
                local steamId = adminIdentifier:gsub("steam:", "")
                local playerData = Database.fetchSingle("SELECT data FROM peleg_player_data WHERE data LIKE ? LIMIT 1", {'%"steam":"' .. steamId .. '"%'})
                if playerData and playerData.data then
                    local success, parsed = pcall(json.decode, playerData.data)
                    if success and parsed and parsed.name then
                        adminName = parsed.name
                    end
                end
            end
            
            -- If still not found, use identifier as fallback
            if adminName == "Console" then
                adminName = "Offline Admin (" .. adminIdentifier .. ")"
            end
        end
    end
    
    -- Get target name from identifier
    if targetIdentifier and targetIdentifier ~= "" then
        -- Try to find online player first
        local players = GetPlayers()
        for _, playerId in ipairs(players) do
            local identifiers = GetPlayerIdentifiers(playerId)
            for _, identifier in ipairs(identifiers) do
                if identifier == targetIdentifier then
                    targetName = GetPlayerName(playerId) or "Unknown Player"
                    break
                end
            end
        end
        
        -- If not found online, check database for offline players
        if not targetName and Database then
            -- Try to find player by license identifier in peleg_player_data
            local playerData = Database.fetchSingle("SELECT data FROM peleg_player_data WHERE license = ? LIMIT 1", {targetIdentifier})
            if playerData and playerData.data then
                local success, parsed = pcall(json.decode, playerData.data)
                if success and parsed and parsed.name then
                    targetName = parsed.name
                end
            end
            
            -- If not found by license, try to find by any identifier in the data
            if not targetName then
                local playerData = Database.fetchSingle("SELECT data FROM peleg_player_data WHERE data LIKE ? LIMIT 1", {'%"' .. targetIdentifier .. '"%'})
                if playerData and playerData.data then
                    local success, parsed = pcall(json.decode, playerData.data)
                    if success and parsed and parsed.name then
                        targetName = parsed.name
                    end
                end
            end
            
            -- Try to find by Steam identifier specifically
            if not targetName and targetIdentifier:match("steam:") then
                local steamId = targetIdentifier:gsub("steam:", "")
                local playerData = Database.fetchSingle("SELECT data FROM peleg_player_data WHERE data LIKE ? LIMIT 1", {'%"steam":"' .. steamId .. '"%'})
                if playerData and playerData.data then
                    local success, parsed = pcall(json.decode, playerData.data)
                    if success and parsed and parsed.name then
                        targetName = parsed.name
                    end
                end
            end
            
            -- If still not found, use identifier as fallback
            if not targetName then
                targetName = "Offline Player (" .. targetIdentifier .. ")"
            end
        end
    end
    
    -- Ensure additionalData exists
    additionalData = additionalData or {}
    
    -- Send to Discord
    DiscordWebhook.Send(actionType, adminName, targetName, reason, additionalData)
end

/**
 * Log server action (no specific target)
 * @param actionType string - The type of action
 * @param adminId number - Admin player ID
 * @param reason string - Reason for action (optional)
 * @param additionalData table - Additional data (optional)
 */
function DiscordWebhook.LogServerAction(actionType, adminId, reason, additionalData)
    DiscordWebhook.LogAction(actionType, adminId, nil, reason, additionalData)
end

/**
 * Log self action (admin performing action on themselves)
 * @param actionType string - The type of action
 * @param adminId number - Admin player ID
 * @param reason string - Reason for action (optional)
 * @param additionalData table - Additional data (optional)
 */
function DiscordWebhook.LogSelfAction(actionType, adminId, reason, additionalData)
    local adminName = GetPlayerName(adminId) or "Unknown Admin"
    DiscordWebhook.Send(actionType, adminName, adminName, reason, additionalData)
end

/**
 * Test Discord webhook functionality
 * @param actionType string - Action type to test
 */
function DiscordWebhook.TestWebhook(actionType)
    if not SvConfig.Discord.Enabled then
        print("^1[ERROR] Discord webhooks are disabled^7")
        return
    end
    
    local webhookUrl = SvConfig.Discord.Webhooks[actionType] or SvConfig.Discord.Webhooks.General
    if not webhookUrl or webhookUrl == "" then
        print("^1[ERROR] No webhook URL configured for action: " .. actionType .. "^7")
        return
    end
    
    if not webhookUrl:match("^https://discord%.com/api/webhooks/%d+/[%w%-_%.]+$") then
        return
    end
    print("^3[DEBUG] Testing webhook for action: " .. actionType .. "^7")
    
    -- First test with a simple message
    local simplePayload = {
        content = "Test message from PelegAdmin - " .. actionType
    }
    
    print("^3[DEBUG] Testing simple payload first...^7")
    PerformHttpRequest(webhookUrl, function(err, text, headers)
        if err < 200 or err >= 300 then
            print("^1[ERROR] Simple webhook test failed - Error: " .. tostring(err) .. "^7")
        else
            print("^2[SUCCESS] Simple webhook test passed^7")
            -- Now test the full embed
            print("^3[DEBUG] Testing full embed payload...^7")
            DiscordWebhook.Send(actionType, "Test Admin", "Test Player", "Test reason for debugging", {
                ["Item Name"] = "weapon_pistol",
                ["Amount"] = "1",
                ["Location"] = "Admin Office",
                ["Server Time"] = os.date("%H:%M:%S"),
                ["Action ID"] = "TEST_" .. os.time(),
                ["Admin Identifiers"] = "**Steam:** `1100001xxxxxx`\n**License:** `32debnfsxxxxx`\n**Discord:** `123456789`",
                ["Target Identifiers"] = "**Steam:** `1100001yyyyyy`\n**License:** `32debnfsyyyyy`\n**Discord:** `987654321`"
            })
        end
    end, 'POST', json.encode(simplePayload), { ['Content-Type'] = 'application/json' })
end

-- Export the module
_G.DiscordWebhook = DiscordWebhook
