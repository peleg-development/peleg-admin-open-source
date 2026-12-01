<?php
declare(strict_types=1);

use Peleg\App;
use Peleg\Auth\Password;
use Peleg\Db\Schema;
use Peleg\Support\SqlIdentifier;

if (PHP_SAPI !== 'cli') {
    http_response_code(404);
    exit;
}

$root = dirname(__DIR__);
require $root . '/src/Bootstrap.php';

$options = getopt('', ['identifier:', 'username:']);
$identifier = trim((string)($options['identifier'] ?? ''));
$username = trim((string)($options['username'] ?? ''));
if ($identifier === '' || strlen($identifier) > 100 || strlen($username) < 3 || strlen($username) > 100
    || preg_match('/[[:cntrl:]]/', $username) === 1) {
    fwrite(STDERR, "Usage: php bin/create-admin.php --identifier=license:ID --username=owner (read password from stdin)\n");
    exit(1);
}

$password = rtrim((string)fgets(STDIN), "\r\n");
if (strlen($password) < 12 || strlen($password) > 256) {
    fwrite(STDERR, "Password must be 12 to 256 bytes.\n");
    exit(1);
}

try {
    $app = new App($root);
    $pdo = $app->db();
    $table = SqlIdentifier::quote($app->authUsersTable());
    $hash = Password::hash($password);
    $pdo->beginTransaction();

    $account = $pdo->prepare("SELECT id FROM {$table} WHERE identifier = :identifier LIMIT 1 FOR UPDATE");
    $account->execute([':identifier' => $identifier]);
    $id = $account->fetchColumn();
    if ($id === false) {
        throw new RuntimeException('Create the in-game admin account first.');
    }

    $duplicate = $pdo->prepare("SELECT 1 FROM {$table} WHERE username = :username AND id <> :id LIMIT 1");
    $duplicate->execute([':username' => $username, ':id' => $id]);
    if ($duplicate->fetchColumn() !== false) {
        throw new RuntimeException('Username already in use.');
    }

    $changes = 'username = :username, password = :password';
    if (Schema::hasColumn($pdo, $app->authUsersTable(), 'must_change_password')) {
        $changes .= ', must_change_password = 0';
    }
    $update = $pdo->prepare("UPDATE {$table} SET {$changes} WHERE id = :id");
    $update->execute([':username' => $username, ':password' => $hash, ':id' => $id]);
    $pdo->commit();
} catch (Throwable $error) {
    if (isset($pdo) && $pdo->inTransaction()) {
        $pdo->rollBack();
    }
    fwrite(STDERR, "Failed: " . $error->getMessage() . "\n");
    exit(1);
}

fwrite(STDOUT, "Updated web credentials for the existing administrator.\n");
