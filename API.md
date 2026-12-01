# Peleg Admin Lua API

Add `dependency 'peleg-admin'` to the manifest of the resource using these exports. Use client exports in client scripts and server exports in server scripts.

## Client exports

```lua
local admin = exports['peleg-admin']
admin:ApiOpenAdminPanel()
admin:ApiNotify('Welcome back', 'info')
```

| Export | Result |
| --- | --- |
| `ApiIsAdminPanelOpen()` | Whether the local main panel is open |
| `ApiIsQuickMenuOpen()` | Whether the local quick menu is open |
| `ApiOpenAdminPanel()` | Requests main panel access from the server |
| `ApiCloseAdminPanel()` | Closes the local main panel |
| `ApiToggleAdminPanel()` | Closes the open main panel or requests access |
| `ApiOpenQuickMenu()` | Requests quick menu access from the server |
| `ApiCloseQuickMenu()` | Closes the local quick menu |
| `ApiNotify(message, type?)` | Displays a local notification |

These exports return booleans. An open or toggle request returning `true` means the client sent the request. The server decides access.

## Server exports

```lua
local function canSpawnVehicle(playerId)
    return exports['peleg-admin']:ApiHasPermission(playerId, 'vehicle.spawn')
end
```

For server events or callbacks, use the connected player's server ID from the event or callback. Check the permission before reading sensitive data or changing server state.

| Export | Result |
| --- | --- |
| `ApiHasPermission(playerId, permission)` | Boolean. Checks the permission and staff duty state |
| `ApiGetAdminGroups()` | Group table keyed by group ID |
| `ApiGetFrameworkGroups()` | Array of configured framework group names |
| `ApiGetAdminList()` | Array of administrator records |
| `ApiCreateAdminGroup(name, permissions, color?, frameworkGroup?)` | Boolean success |
| `ApiUpdateAdminGroup(groupId, name, permissions, color?, frameworkGroup?)` | Boolean success |
| `ApiDeleteAdminGroup(groupId)` | Boolean success |
| `ApiAddAdmin(identifier, groupName)` | Boolean success. Assigns an existing group to the identifier |
| `ApiRemoveAdmin(identifier)` | Boolean success |
| `ApiReloadPermissions()` | Boolean success |
| `ApiRegisterCustomPage(page)` | Boolean success and optional error string |
| `ApiUnregisterCustomPage(id)` | Boolean success and optional error string |
| `ApiGetCustomPages(playerId)` | Array of pages available to that player |
| `ApiListCustomPages()` | Array of all registered pages |

For group mutations, pass permissions as an array of strings, for example `{'admin.menu', 'report.view'}`. The optional framework group maps a Peleg Admin role to a role provided by your framework. Group and admin mutation exports are for trusted server code. Protect any client-facing route you build around them.

See [custom pages](CUSTOM_PAGES.md) for a full registration example.
