# Peleg Admin web panel

This is the optional browser panel. It uses the same admin accounts and game database as the FiveM resource.

## Install

1. Install the FiveM resource and start it once so its database tables exist.
2. Install Nginx and PHP-FPM 8.2 or later with `pdo_mysql`. Copy this directory to your web host.
3. From the `html` directory, copy `storage/config.example.php` to `storage/config.php`. Enter the database connection and your framework. Keep the config readable by PHP-FPM and out of the public directory.
4. Run `php bin/migrate.php` from `html`. It creates the web settings and login rate-limit tables.
5. Include [peleg-admin.nginx.conf](peleg-admin.nginx.conf) inside your site's HTTPS server block. Set `root` to the absolute path of `html/public` and change `fastcgi_pass` to your PHP-FPM socket. Run `nginx -t` before reloading Nginx.
6. In the FiveM panel, set a web username and password for your existing admin account. The CLI also accepts a password on standard input. Run it from `html` and use your preferred secret manager to supply the password.

   ```sh
   php bin/create-admin.php --identifier=license:YOUR_LICENSE_HERE --username=your-admin-name
   ```

7. Open the HTTPS site and sign in. Check that a limited staff account can open its permitted pages and that protected routes reject requests without a session.

The built web UI is included. To rebuild it with Node.js 22 or later, run `npm ci` and `npm run build` from `html/frontend`.

## Database connections and custom schemas

Serve the PHP entry point over HTTPS. The panel checks the web server's TLS state before it starts a session. When a reverse proxy sits in front of Nginx, use HTTPS on the connection to this site's Nginx server block as well.

For MySQL on another host, set `db.host` to the name on its certificate and set `db.ssl_ca` to the trusted CA file readable by PHP. Configure the database account to require SSL. The panel and migration command use the same connection settings. A database on `127.0.0.1`, `::1`, or `localhost` can use the local connection without a CA. Give the panel a dedicated database account scoped to the game and panel tables it uses.

After upgrading, standard framework schemas use their built-in mappings. If your installation uses custom tables or columns, have a panel owner with the global wildcard grant review the previous mappings and submit them again through the player, Peleg, or inventory settings API. Only mappings saved by an owner after the upgrade take effect. An inventory-system selection that supplies only the system name preserves the owner's mappings.
