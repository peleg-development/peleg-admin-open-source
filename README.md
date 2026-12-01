## CaesarGuard

CaesarGuard is a FiveM and RedM anti-cheat with server-side protection and a dashboard for reviewing detection evidence. [Learn more at CaesarGuard](https://caesarguard.com/)

# Peleg Admin

Peleg Admin is an MIT-licensed FiveM administration panel. It includes in-game player management, reports, moderation, vehicles, audit logs, and an optional browser-based panel.

[Download the latest release](https://github.com/peleg-development/peleg-admin-open-source/releases/latest)

## Preview

[![Watch the Peleg Admin preview on YouTube](https://i.ytimg.com/vi/mR9BPSUhq7g/hqdefault.jpg)](https://www.youtube.com/watch?v=mR9BPSUhq7g)

## Install on FiveM

1. Run a current FiveM server artifact with OneSync and a MySQL or MariaDB database. Install and configure your framework, inventory, [oxmysql](https://github.com/overextended/oxmysql), and [ox_lib](https://github.com/overextended/ox_lib).
2. Copy the `peleg-admin` folder from this repository into your server's `resources` directory. Keep the folder name `peleg-admin`. The built in-game UI is included.
3. In that folder, copy `configs/sv_config.example.lua` to `configs/sv_config.lua`. Set your FiveM license identifier under `SvConfig.AdminUsers`.

   ```lua
   SvConfig.AdminUsers = {
       ['license:YOUR_LICENSE_HERE'] = 'owner',
   }
   ```

4. Leave framework and inventory detection on `auto` or select your installed adapters in `configs/config.lua`. The framework adapters cover QBCore, Qbox, ESX, and vRP. Start your framework and inventory before Peleg Admin.
5. Add the following startup entries in `server.cfg`. Peleg Admin creates its tables and adds missing indexes at first start. Its database connection needs schema creation and alteration privileges for that step.

   ```cfg
   ensure oxmysql
   ensure ox_lib
   ensure peleg-admin
   ```

6. Join with the owner account. Use `/adminmenu` for the main panel or `/admin` for the quick menu. Try the same commands as a regular player to confirm access is blocked. Install [screenshot-basic](https://github.com/citizenfx/screenshot-basic) before Peleg Admin if you want the staff screenshot action.

## Permissions and upgrades

- Use exact grants such as `vehicle.spawn`, namespace grants such as `report.*`, and `*` for full access. Give staff only the permissions they need.
- Keep the server config and web database config private. Both files are ignored by Git. For an existing installation, preserve your private server config and move any bootstrap admins from the old shared `Config.AdminUsers` into `SvConfig.AdminUsers`.
- Back up the database before upgrading. Start the resource against a staging copy first, review custom roles, and test with an owner, a limited staff account, and a regular player.
- Review existing staff groups for unintended `*` grants and former staff for elevated framework roles. New framework grants are recorded in the resource's persistent KVP storage for later revocation. Older assignments have no ownership record, so resolve them against your staff roster. Keep that storage when updating the resource.

## Guides

- [Public Lua API](API.md)
- [Build a custom admin page](CUSTOM_PAGES.md)
- [Install the optional Nginx web panel](peleg-admin%28nginx%29/README.md)

## Build the in-game UI from source

Use Node.js 22 or later. Build from the repository root with these commands.

```sh
cd peleg-admin/src/web
npm ci
npm run build
```

The FiveM manifest serves `peleg-admin/src/web/build`.

## License

Peleg Admin's own code is released under the [MIT License](LICENSE). See [third-party notices](THIRD_PARTY_NOTICES.md) for bundled code and external dependencies.
