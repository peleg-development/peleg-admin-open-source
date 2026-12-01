<?php
declare(strict_types=1);

namespace Peleg\Db;

final class Connection
{
    /**
     * @param array{host:string,port:int|numeric-string,database:string,username:string,password:string,charset?:string} $db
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
        $pdo = new \PDO($dsn, $username, $password, [
            \PDO::ATTR_ERRMODE => \PDO::ERRMODE_EXCEPTION,
            \PDO::ATTR_DEFAULT_FETCH_MODE => \PDO::FETCH_ASSOC,
            \PDO::ATTR_EMULATE_PREPARES => false,
        ]);

        return $pdo;
    }
}


