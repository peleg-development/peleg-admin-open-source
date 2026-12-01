<?php
declare(strict_types=1);

return [
    'db' => [
        'host' => '127.0.0.1',
        'port' => 3306,
        'database' => 'fivem',
        'username' => 'peleg_panel',
        'password' => '',
        'charset' => 'utf8mb4',
        'ssl_ca' => '', // For a remote MySQL host, enter the path to its trusted CA certificate.
    ],
    'server' => ['id' => 1],
    'framework' => ['name' => 'qb'],
    'auth' => ['users_table' => 'admin_users', 'groups_table' => 'admin_groups'],
    'security' => [
        'allowed_ips' => [],
        'session_timeout_minutes' => 120,
    ],
];
