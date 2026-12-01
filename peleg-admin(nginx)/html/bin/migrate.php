<?php
declare(strict_types=1);

if (PHP_SAPI !== 'cli') {
    http_response_code(404);
    exit;
}

require __DIR__ . '/../src/Bootstrap.php';

use Peleg\Config\LocalConfig;
use Peleg\Db\Connection;
use Peleg\Db\Migrator;

$root = dirname(__DIR__);
$config = LocalConfig::load($root);

if (!isset($config['db']) || !is_array($config['db'])) {
    fwrite(STDERR, "Missing DB config in storage/config.php.\n");
    exit(1);
}

try {
    $pdo = Connection::connect($config['db']);
} catch (Throwable $e) {
    fwrite(STDERR, "DB connection failed: " . $e->getMessage() . "\n");
    exit(1);
}

$migrator = new Migrator($pdo, $root . DIRECTORY_SEPARATOR . 'migrations');
$ran = $migrator->runPending();

if (count($ran) === 0) {
    fwrite(STDOUT, "No pending migrations.\n");
    exit(0);
}

foreach ($ran as $name) {
    fwrite(STDOUT, "Applied: {$name}\n");
}


