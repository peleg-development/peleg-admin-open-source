<?php
declare(strict_types=1);

namespace Peleg\Db;

final class Connection
{
    /**
     * @param array{host:string,port:int|numeric-string,database:string,username:string,password:string,charset?:string,ssl_ca?:string} $db
     */
    public static function connect(array $db): \PDO
    {
        $host = (string)($db['host'] ?? '');
        $port = (int)($db['port'] ?? 3306);
        $database = (string)($db['database'] ?? '');
        $username = (string)($db['username'] ?? '');
        $password = (string)($db['password'] ?? '');
        $charset = (string)($db['charset'] ?? 'utf8mb4');

        $dsn = sprintf('mysql:host=%s;port=%d;dbname=%s;charset=%s', $host, $port, $database, $charset);
        $options = [
            \PDO::ATTR_ERRMODE => \PDO::ERRMODE_EXCEPTION,
            \PDO::ATTR_DEFAULT_FETCH_MODE => \PDO::FETCH_ASSOC,
            \PDO::ATTR_EMULATE_PREPARES => false,
        ];
        $ca = trim((string)($db['ssl_ca'] ?? ''));
        $loopback = in_array(strtolower($host), ['localhost', '127.0.0.1', '::1'], true);
        if ($ca === '' && !$loopback) {
            throw new \RuntimeException('Remote database connections require db.ssl_ca.');
        }
        if ($ca !== '') {
            if (!is_file($ca) || !is_readable($ca)) {
                throw new \RuntimeException('Database CA certificate is unreadable.');
            }
            $options[\PDO::MYSQL_ATTR_SSL_CA] = $ca;
            $options[\PDO::MYSQL_ATTR_SSL_VERIFY_SERVER_CERT] = true;
        }

        $pdo = new \PDO($dsn, $username, $password, $options);
        if ($ca !== '') {
            $cipher = $pdo->query("SHOW SESSION STATUS LIKE 'Ssl_cipher'")->fetchColumn(1);
            if (!is_string($cipher) || $cipher === '') {
                throw new \RuntimeException('Database TLS was not negotiated.');
            }
        }
        return $pdo;
    }
}


