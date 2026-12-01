<?php
declare(strict_types=1);

namespace Peleg;

use Peleg\Config\LocalConfig;
use Peleg\Db\Connection;

final class App
{
    private string $rootPath;
    /**
     * @var array<string, mixed>
     */
    private array $config;
    private ?\PDO $pdo = null;

    public function __construct(string $rootPath)
    {
        $this->rootPath = rtrim($rootPath, DIRECTORY_SEPARATOR);
        $this->config = LocalConfig::load($this->rootPath);
    }

    public function rootPath(): string
    {
        return $this->rootPath;
    }

    /**
     * @return array<string, mixed>
     */
    public function config(): array
    {
        return $this->config;
    }

    /**
     * @return array{host:string,port:int,database:string,username:string,password:string,charset:string,ssl_ca:string}
     */
    public function dbConfig(): array
    {
        $db = $this->config['db'] ?? null;
        if (!is_array($db)) {
            throw new \RuntimeException('db_not_configured');
        }

        return [
            'host' => (string)($db['host'] ?? ''),
            'port' => (int)($db['port'] ?? 3306),
            'database' => (string)($db['database'] ?? ''),
            'username' => (string)($db['username'] ?? ''),
            'password' => (string)($db['password'] ?? ''),
            'charset' => (string)($db['charset'] ?? 'utf8mb4'),
            'ssl_ca' => (string)($db['ssl_ca'] ?? ''),
        ];
    }

    public function db(): \PDO
    {
        if ($this->pdo instanceof \PDO) {
            return $this->pdo;
        }

        $db = $this->dbConfig();
        if ($db['host'] === '' || $db['database'] === '' || $db['username'] === '') {
            throw new \RuntimeException('db_not_configured');
        }

        $this->pdo = Connection::connect($db);
        return $this->pdo;
    }

    public function frameworkName(): string
    {
        $fw = $this->config['framework'] ?? null;
        if (is_array($fw) && isset($fw['name']) && is_string($fw['name'])) {
            return strtolower($fw['name']);
        }
        if (isset($this->config['framework']) && is_string($this->config['framework'])) {
            return strtolower((string)$this->config['framework']);
        }
        return 'esx';
    }

    public function authUsersTable(): string
    {
        $auth = $this->config['auth'] ?? null;
        if (is_array($auth) && isset($auth['users_table']) && is_string($auth['users_table']) && $auth['users_table'] !== '') {
            return (string)$auth['users_table'];
        }
        return 'admin_users';
    }

    public function authGroupsTable(): string
    {
        $auth = $this->config['auth'] ?? null;
        if (is_array($auth) && isset($auth['groups_table']) && is_string($auth['groups_table']) && $auth['groups_table'] !== '') {
            return (string)$auth['groups_table'];
        }
        return 'admin_groups';
    }

    public function serverId(): int
    {
        $server = $this->config['server'] ?? null;
        if (is_array($server) && isset($server['id'])) {
            return (int)$server['id'];
        }
        return 1;
    }

    public function sessionTimeoutSeconds(): int
    {
        $security = $this->config['security'] ?? null;
        if (is_array($security) && isset($security['session_timeout_minutes'])) {
            $minutes = (int)$security['session_timeout_minutes'];
            if ($minutes > 0) {
                return $minutes * 60;
            }
        }
        return 120 * 60;
    }
}


