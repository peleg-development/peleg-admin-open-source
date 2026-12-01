# Build a custom admin page

A custom page lives in its own FiveM resource. Peleg Admin adds a sidebar entry and opens the page inside the main panel.

## 1. Create the resource

Create a folder named `my-admin-page` under `resources` using the layout below.

```text
my-admin-page/
  fxmanifest.lua
  server.lua
  web/index.html
```

Your manifest should contain the following entries.

```lua
fx_version 'cerulean'
game 'gta5'

dependency 'peleg-admin'
server_script 'server.lua'

ui_page 'web/index.html'
files { 'web/index.html' }
```

Use this HTML to verify that your page loads.

```html
<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Server tools</title>
  </head>
  <body>
    <h1>Server tools</h1>
    <p>This page is ready for your tools.</p>
  </body>
</html>
```

## 2. Register the page

Register the page from the server script.

```lua
local thisResource = GetCurrentResourceName()

AddEventHandler('onServerResourceStart', function(resourceName)
    if resourceName ~= thisResource and resourceName ~= 'peleg-admin' then return end
    if GetResourceState(thisResource) ~= 'started' then return end

    local ok, err = exports['peleg-admin']:ApiRegisterCustomPage({
        id = 'server-tools',
        label = 'Server tools',
        icon = 'fa-solid fa-wrench',
        permission = 'admin.menu',
        ui = 'web/index.html',
        order = 900,
    })
    if not ok then
        print(('[%s] Custom page registration failed: %s'):format(thisResource, err))
    end
end)
```

Add `ensure my-admin-page` after `ensure peleg-admin` in `server.cfg`. Open `/adminmenu` and look for **Server tools**. The example registers the page when either resource starts. Peleg Admin removes the page when its owner stops.

## Page options

| Field | Meaning |
| --- | --- |
| `id` | Unique page ID. Start with a letter or digit and use lowercase letters, digits, hyphens, and underscores |
| `label` | Sidebar label |
| `ui` | Relative path to the UI file inside the hosting resource. Include the file and any assets in that resource's manifest |
| `permission` | Server-side visibility grant. Defaults to `admin.menu` |
| `icon` | Font Awesome class. Defaults to `fa-solid fa-puzzle-piece` |
| `order` | Sidebar sort value. Defaults to `1000` |
| `resource` | Optional name of an already started resource that hosts the UI. Defaults to the resource registering it |

## Add interactive actions

Add your own client `RegisterNUICallback` handlers and call them from the custom page with `fetch` against your resource's NUI endpoint. Forward privileged operations to your own server handler. Check `ApiHasPermission(source, permission)` on the server, validate the input, and reply to the NUI request on both success and failure. Page visibility controls who sees the link. The server handler controls who can perform each operation.

If the page is missing, check the registration message in FXServer, the file's exact path and case, and the viewer's grant. For the related exports, see the [Lua API](API.md).
