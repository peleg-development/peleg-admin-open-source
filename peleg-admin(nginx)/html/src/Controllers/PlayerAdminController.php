<?php
declare(strict_types=1);

namespace Peleg\Controllers;

use Peleg\App;
use Peleg\Auth\AuthSession;
use Peleg\Auth\Authorization;
use Peleg\Config\DbConfigRepository;
use Peleg\Db\Schema;
use Peleg\Framework\FrameworkResolver;
use Peleg\Framework\InventoryRepository;
use Peleg\Framework\PlayersRepository;
use Peleg\Http\Request;
use Peleg\Http\Response;
use Peleg\Logs\AuditLogger;
use Peleg\Security\Csrf;
use Peleg\Support\SqlIdentifier;

final class PlayerAdminController
{
    private App $app;
    private DbConfigRepository $configs;
    private PlayersRepository $players;
    private AuditLogger $audit;

    public function __construct(App $app)
    {
        $this->app = $app;
        $this->configs = new DbConfigRepository();
        $this->players = new PlayersRepository();
        $this->audit = new AuditLogger();
    }

    /**
     * @param array<string, string> $params
     */
    public function updateJob(Request $request, array $params): Response
    {
        if (!$this->requireAuth('players.manage')) {
            return $this->authErrorResponse();
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $license = isset($params['license']) ? trim((string)$params['license']) : '';
        if ($license === '') {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $data = $request->json();
        $job = is_array($data) && isset($data['job']) && is_string($data['job']) ? trim($data['job']) : '';
        $grade = $this->maybeIntFromData($data, 'grade');
        if ($job === '') {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);
        $framework = $this->resolveFramework($cfg);
        $playersCfg = isset($cfg['players']) && is_array($cfg['players']) ? $cfg['players'] : [];

        if ($framework === 'esx') {
            return $this->updateEsxJob($pdo, $playersCfg, $license, $job, $grade, $request, $serverId);
        }

        if ($framework === 'qb' || $framework === 'qbox') {
            return $this->updateQbJob($pdo, $playersCfg, $license, $job, $grade, $request, $serverId, $framework);
        }

        return Response::json(['ok' => false, 'error' => 'unsupported_framework'], 422);
    }

    /**
     * @param array<string, string> $params
     */
    public function updateGang(Request $request, array $params): Response
    {
        if (!$this->requireAuth('players.manage')) {
            return $this->authErrorResponse();
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $license = isset($params['license']) ? trim((string)$params['license']) : '';
        if ($license === '') {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $data = $request->json();
        $gang = is_array($data) && isset($data['gang']) && is_string($data['gang']) ? trim($data['gang']) : '';
        $grade = $this->maybeIntFromData($data, 'grade');

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);
        $framework = $this->resolveFramework($cfg);
        $playersCfg = isset($cfg['players']) && is_array($cfg['players']) ? $cfg['players'] : [];

        if ($framework === 'esx') {
            return $this->updateEsxGang($pdo, $playersCfg, $license, $gang, $grade, $request, $serverId);
        }

        if ($framework === 'qb' || $framework === 'qbox') {
            return $this->updateQbGang($pdo, $playersCfg, $license, $gang, $grade, $request, $serverId, $framework);
        }

        return Response::json(['ok' => false, 'error' => 'unsupported_framework'], 422);
    }

    /**
     * @param array<string, string> $params
     */
    public function updateMoney(Request $request, array $params): Response
    {
        if (!$this->requireAuth('players.manage')) {
            return $this->authErrorResponse();
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $license = isset($params['license']) ? trim((string)$params['license']) : '';
        if ($license === '') {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $data = $request->json();
        $mode = is_array($data) && isset($data['mode']) && is_string($data['mode']) ? strtolower(trim($data['mode'])) : 'set';
        if (!in_array($mode, ['set', 'add', 'remove'], true)) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }
        $money = $this->parseMoneyInput($data);
        if (count($money) === 0) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);
        $framework = $this->resolveFramework($cfg);
        $playersCfg = isset($cfg['players']) && is_array($cfg['players']) ? $cfg['players'] : [];

        if ($framework === 'esx') {
            return $this->updateEsxMoney($pdo, $playersCfg, $license, $money, $mode, $request, $serverId);
        }

        if ($framework === 'qb' || $framework === 'qbox') {
            return $this->updateQbMoney($pdo, $playersCfg, $license, $money, $mode, $request, $serverId, $framework);
        }

        return Response::json(['ok' => false, 'error' => 'unsupported_framework'], 422);
    }

    /**
     * @param array<string, string> $params
     */
    public function updateInventory(Request $request, array $params): Response
    {
        if (!$this->requireAuth('players.manage')) {
            return $this->authErrorResponse();
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $license = isset($params['license']) ? trim((string)$params['license']) : '';
        if ($license === '') {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $data = $request->json();
        $action = is_array($data) && isset($data['action']) && is_string($data['action']) ? strtolower(trim($data['action'])) : 'add';
        if (!in_array($action, ['add', 'remove', 'set'], true)) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }
        $name = is_array($data) && isset($data['name']) && is_string($data['name']) ? trim($data['name']) : '';
        $amount = $this->maybeIntFromData($data, 'amount');
        if ($name === '' || $amount === null || $amount <= 0) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $metadata = $this->parseMetadata($data);
        if ($metadata === false) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);
        $inventoryCfg = isset($cfg['inventory']) && is_array($cfg['inventory']) ? $cfg['inventory'] : [];
        $playersCfg = isset($cfg['players']) && is_array($cfg['players']) ? $cfg['players'] : [];

        $system = $this->resolveInventorySystem($pdo, $inventoryCfg);
        if ($system === 'ox_inventory') {
            return $this->updateOxInventory($pdo, $inventoryCfg, $playersCfg, $license, $name, $amount, $action, $metadata, $request, $serverId);
        }
        if ($system === 'qb-inventory' || $system === 'qs-inventory') {
            return $this->updateQbInventory($pdo, $inventoryCfg, $playersCfg, $license, $name, $amount, $action, $metadata, $request, $serverId, $system);
        }

        return Response::json(['ok' => false, 'error' => 'unsupported_inventory'], 422);
    }

    /**
     * @param array<string, mixed> $cfg
     */
    private function resolveFramework(array $cfg): string
    {
        $framework = $this->app->frameworkName();
        if (isset($cfg['framework']) && is_array($cfg['framework']) && isset($cfg['framework']['name']) && is_string($cfg['framework']['name'])) {
            $framework = trim($cfg['framework']['name']);
        }
        return FrameworkResolver::normalize($framework);
    }

    /**
     * @param array<string, mixed> $inventoryCfg
     */
    private function resolveInventorySystem(\PDO $pdo, array $inventoryCfg): string
    {
        $name = '';
        if (isset($inventoryCfg['name']) && is_string($inventoryCfg['name'])) {
            $name = trim($inventoryCfg['name']);
        }
        $name = InventoryRepository::normalizeName($name);
        if ($name !== '') {
            return $name;
        }

        $table = $this->cleanIdentifier($inventoryCfg['table'] ?? null);
        if ($table !== null && Schema::tableExists($pdo, $table)) {
            return 'qb-inventory';
        }
        if (Schema::tableExists($pdo, 'ox_inventory')) {
            return 'ox_inventory';
        }
        if (Schema::tableExists($pdo, 'players')) {
            $cols = Schema::columns($pdo, 'players');
            if (in_array('inventory', $cols, true) || in_array('items', $cols, true)) {
                return 'qb-inventory';
            }
        }
        return '';
    }

    /**
     * @param array<string, mixed> $config
     */
    private function resolveTable(\PDO $pdo, array $config, string $defaultTable): ?string
    {
        $table = $this->cleanIdentifier($config['table'] ?? null);
        if ($table !== null && Schema::tableExists($pdo, $table)) {
            return $table;
        }
        if (Schema::tableExists($pdo, $defaultTable)) {
            return $defaultTable;
        }
        return null;
    }

    /**
     * @param array<int, string> $columns
     * @param array<int, string|null> $candidates
     */
    private function pickColumn(array $columns, array $candidates): ?string
    {
        foreach ($candidates as $candidate) {
            $candidate = $this->cleanIdentifier($candidate);
            if ($candidate !== null && in_array($candidate, $columns, true)) {
                return $candidate;
            }
        }
        return null;
    }

    private function cleanIdentifier(mixed $value): ?string
    {
        if (!is_string($value)) {
            return null;
        }
        $value = SqlIdentifier::normalize($value);
        if ($value === '' || !SqlIdentifier::isValid($value)) {
            return null;
        }
        return $value;
    }

    /**
     * @param array<int, string> $matchCols
     * @return array{sql:string,params:array<string, mixed>}
     */
    private function buildMatch(array $matchCols, string $identifier): array
    {
        $conditions = [];
        $params = [];
        foreach ($matchCols as $idx => $col) {
            $param = ':val' . $idx;
            $conditions[] = SqlIdentifier::quote($col) . ' = ' . $param;
            $params[$param] = $identifier;
        }
        return ['sql' => implode(' OR ', $conditions), 'params' => $params];
    }

    /**
     * @param array<int, string> $select
     * @param array<string, mixed> $params
     * @return array<string, mixed>|null
     */
    private function fetchRow(\PDO $pdo, string $table, array $select, string $whereSql, array $params): ?array
    {
        $select = array_values(array_unique(array_filter($select, static fn (?string $value): bool => $value !== null)));
        if (count($select) === 0) {
            return null;
        }

        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table) . ' WHERE ' . $whereSql . ' LIMIT 1';
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $row = $stmt->fetch();
        return is_array($row) ? $row : null;
    }

    /**
     * @param array<string, mixed> $config
     * @param array<int, string> $selectCols
     * @return array{table:string,where_sql:string,params:array<string, mixed>,row:array<string, mixed>,license_col:?string}|null
     */
    private function loadQbPlayer(\PDO $pdo, array $config, string $identifier, array $selectCols): ?array
    {
        $table = $this->resolveTable($pdo, $config, 'players');
        if ($table === null) {
            return null;
        }

        $cols = Schema::columns($pdo, $table);
        $licenseCol = $this->pickColumn($cols, [$config['license_column'] ?? null, 'license']);
        $citizenIdCol = $this->pickColumn($cols, [$config['citizenid_column'] ?? null, 'citizenid']);
        $identifierCol = $this->pickColumn($cols, [
            $config['identifier_column'] ?? null,
            $licenseCol,
            $citizenIdCol,
            'license',
            'citizenid',
        ]);

        $matchCols = array_values(array_unique(array_filter([$licenseCol, $citizenIdCol, $identifierCol], static fn (?string $value): bool => $value !== null)));
        if (count($matchCols) === 0) {
            return null;
        }

        $match = $this->buildMatch($matchCols, $identifier);
        $row = $this->fetchRow($pdo, $table, array_merge($selectCols, $matchCols), $match['sql'], $match['params']);
        if (!is_array($row)) {
            return null;
        }

        return [
            'table' => $table,
            'where_sql' => $match['sql'],
            'params' => $match['params'],
            'row' => $row,
            'license_col' => $licenseCol,
        ];
    }

    /**
     * @param array<string, mixed> $config
     * @param array<int, string> $selectCols
     * @return array{table:string,where_sql:string,params:array<string, mixed>,row:array<string, mixed>,identifier_col:?string,license_col:?string}|null
     */
    private function loadEsxUser(\PDO $pdo, array $config, string $identifier, array $selectCols): ?array
    {
        $table = $this->resolveTable($pdo, $config, 'users');
        if ($table === null) {
            return null;
        }

        $cols = Schema::columns($pdo, $table);
        $identifierCol = $this->pickColumn($cols, [$config['identifier_column'] ?? null, 'identifier', 'license']);
        if ($identifierCol === null) {
            return null;
        }

        $licenseCol = $this->pickColumn($cols, [$config['license_column'] ?? null, 'license']);
        $matchCols = array_values(array_unique(array_filter([$identifierCol, $licenseCol], static fn (?string $value): bool => $value !== null)));

        $match = $this->buildMatch($matchCols, $identifier);
        $row = $this->fetchRow($pdo, $table, array_merge($selectCols, $matchCols), $match['sql'], $match['params']);
        if (!is_array($row)) {
            return null;
        }

        return [
            'table' => $table,
            'where_sql' => $match['sql'],
            'params' => $match['params'],
            'row' => $row,
            'identifier_col' => $identifierCol,
            'license_col' => $licenseCol,
        ];
    }
    private function updateQbJob(
        \PDO $pdo,
        array $config,
        string $identifier,
        string $job,
        ?int $grade,
        Request $request,
        int $serverId,
        string $framework
    ): Response {
        $cols = Schema::columns($pdo, $this->resolveTable($pdo, $config, 'players') ?? 'players');
        $jobCol = $this->pickColumn($cols, [$config['job_column'] ?? null, 'job']);
        $jobGradeCol = $this->pickColumn($cols, [$config['job_grade_column'] ?? null, 'job_grade']);
        if ($jobCol === null && $jobGradeCol === null) {
            return Response::json(['ok' => false, 'error' => 'unsupported_operation'], 422);
        }

        $selectCols = array_values(array_filter([$jobCol, $jobGradeCol], static fn (?string $value): bool => $value !== null));
        $player = $this->loadQbPlayer($pdo, $config, $identifier, $selectCols);
        if ($player === null) {
            return Response::json(['ok' => false, 'error' => 'not_found'], 404);
        }

        $updates = [];
        $params = $player['params'];
        if ($jobCol !== null) {
            $payload = $this->buildJobPayload($player['row'][$jobCol] ?? null, $job, $grade);
            $updates[] = SqlIdentifier::quote($jobCol) . ' = :job';
            $params[':job'] = $payload;
        }
        if ($jobGradeCol !== null && $grade !== null) {
            $updates[] = SqlIdentifier::quote($jobGradeCol) . ' = :grade';
            $params[':grade'] = $grade;
        }
        if (count($updates) === 0) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $sql = 'UPDATE ' . SqlIdentifier::quote($player['table']) . ' SET ' . implode(', ', $updates) .
            ' WHERE ' . $player['where_sql'] . ' LIMIT 1';
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);

        $this->logAudit($pdo, $serverId, 'players.update_job', $identifier, $request, [
            'framework' => $framework,
            'job' => $job,
            'grade' => $grade,
        ]);

        return Response::json(['ok' => true]);
    }

    private function updateEsxJob(
        \PDO $pdo,
        array $config,
        string $identifier,
        string $job,
        ?int $grade,
        Request $request,
        int $serverId
    ): Response {
        $cols = Schema::columns($pdo, $this->resolveTable($pdo, $config, 'users') ?? 'users');
        $jobCol = $this->pickColumn($cols, [$config['job_column'] ?? null, 'job']);
        $jobGradeCol = $this->pickColumn($cols, [$config['job_grade_column'] ?? null, 'job_grade']);
        if ($jobCol === null && $jobGradeCol === null) {
            return Response::json(['ok' => false, 'error' => 'unsupported_operation'], 422);
        }

        $selectCols = array_values(array_filter([$jobCol, $jobGradeCol], static fn (?string $value): bool => $value !== null));
        $player = $this->loadEsxUser($pdo, $config, $identifier, $selectCols);
        if ($player === null) {
            return Response::json(['ok' => false, 'error' => 'not_found'], 404);
        }

        $updates = [];
        $params = $player['params'];
        if ($jobCol !== null) {
            $updates[] = SqlIdentifier::quote($jobCol) . ' = :job';
            $params[':job'] = $job;
        }
        if ($jobGradeCol !== null && $grade !== null) {
            $updates[] = SqlIdentifier::quote($jobGradeCol) . ' = :grade';
            $params[':grade'] = $grade;
        }
        if (count($updates) === 0) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $sql = 'UPDATE ' . SqlIdentifier::quote($player['table']) . ' SET ' . implode(', ', $updates) .
            ' WHERE ' . $player['where_sql'] . ' LIMIT 1';
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);

        $this->logAudit($pdo, $serverId, 'players.update_job', $identifier, $request, [
            'framework' => 'esx',
            'job' => $job,
            'grade' => $grade,
        ]);

        return Response::json(['ok' => true]);
    }

    private function updateQbGang(
        \PDO $pdo,
        array $config,
        string $identifier,
        string $gang,
        ?int $grade,
        Request $request,
        int $serverId,
        string $framework
    ): Response {
        $cols = Schema::columns($pdo, $this->resolveTable($pdo, $config, 'players') ?? 'players');
        $gangCol = $this->pickColumn($cols, [$config['gang_column'] ?? null, 'gang']);
        $gangGradeCol = $this->pickColumn($cols, [$config['gang_grade_column'] ?? null, 'gang_grade']);
        if ($gangCol === null && $gangGradeCol === null) {
            return Response::json(['ok' => false, 'error' => 'unsupported_operation'], 422);
        }

        $selectCols = array_values(array_filter([$gangCol, $gangGradeCol], static fn (?string $value): bool => $value !== null));
        $player = $this->loadQbPlayer($pdo, $config, $identifier, $selectCols);
        if ($player === null) {
            return Response::json(['ok' => false, 'error' => 'not_found'], 404);
        }

        $updates = [];
        $params = $player['params'];
        if ($gangCol !== null) {
            $payload = $this->buildGangPayload($player['row'][$gangCol] ?? null, $gang, $grade);
            $updates[] = SqlIdentifier::quote($gangCol) . ' = :gang';
            $params[':gang'] = $payload;
        }
        if ($gangGradeCol !== null && $grade !== null) {
            $updates[] = SqlIdentifier::quote($gangGradeCol) . ' = :grade';
            $params[':grade'] = $grade;
        }
        if (count($updates) === 0) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $sql = 'UPDATE ' . SqlIdentifier::quote($player['table']) . ' SET ' . implode(', ', $updates) .
            ' WHERE ' . $player['where_sql'] . ' LIMIT 1';
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);

        $this->logAudit($pdo, $serverId, 'players.update_gang', $identifier, $request, [
            'framework' => $framework,
            'gang' => $gang === '' ? 'none' : $gang,
            'grade' => $grade,
        ]);

        return Response::json(['ok' => true]);
    }

    private function updateEsxGang(
        \PDO $pdo,
        array $config,
        string $identifier,
        string $gang,
        ?int $grade,
        Request $request,
        int $serverId
    ): Response {
        $cols = Schema::columns($pdo, $this->resolveTable($pdo, $config, 'users') ?? 'users');
        $gangCol = $this->pickColumn($cols, [$config['gang_column'] ?? null, 'gang', 'job2']);
        $gangGradeCol = $this->pickColumn($cols, [$config['gang_grade_column'] ?? null, 'gang_grade', 'job2_grade']);
        if ($gangCol === null && $gangGradeCol === null) {
            return Response::json(['ok' => false, 'error' => 'unsupported_operation'], 422);
        }

        $selectCols = array_values(array_filter([$gangCol, $gangGradeCol], static fn (?string $value): bool => $value !== null));
        $player = $this->loadEsxUser($pdo, $config, $identifier, $selectCols);
        if ($player === null) {
            return Response::json(['ok' => false, 'error' => 'not_found'], 404);
        }

        $updates = [];
        $params = $player['params'];
        if ($gangCol !== null) {
            $updates[] = SqlIdentifier::quote($gangCol) . ' = :gang';
            $params[':gang'] = $gang === '' ? 'none' : $gang;
        }
        if ($gangGradeCol !== null && $grade !== null) {
            $updates[] = SqlIdentifier::quote($gangGradeCol) . ' = :grade';
            $params[':grade'] = $grade;
        }
        if (count($updates) === 0) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $sql = 'UPDATE ' . SqlIdentifier::quote($player['table']) . ' SET ' . implode(', ', $updates) .
            ' WHERE ' . $player['where_sql'] . ' LIMIT 1';
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);

        $this->logAudit($pdo, $serverId, 'players.update_gang', $identifier, $request, [
            'framework' => 'esx',
            'gang' => $gang === '' ? 'none' : $gang,
            'grade' => $grade,
        ]);

        return Response::json(['ok' => true]);
    }

    private function updateQbMoney(
        \PDO $pdo,
        array $config,
        string $identifier,
        array $money,
        string $mode,
        Request $request,
        int $serverId,
        string $framework
    ): Response {
        $cols = Schema::columns($pdo, $this->resolveTable($pdo, $config, 'players') ?? 'players');
        $moneyCol = $this->pickColumn($cols, [$config['money_column'] ?? null, 'money']);
        if ($moneyCol === null) {
            return Response::json(['ok' => false, 'error' => 'unsupported_operation'], 422);
        }

        $player = $this->loadQbPlayer($pdo, $config, $identifier, [$moneyCol]);
        if ($player === null) {
            return Response::json(['ok' => false, 'error' => 'not_found'], 404);
        }

        $current = $this->decodeMoney($player['row'][$moneyCol] ?? null);
        $next = $this->applyMoneyChanges($current, $money, $mode);

        $sql = 'UPDATE ' . SqlIdentifier::quote($player['table']) . ' SET ' . SqlIdentifier::quote($moneyCol) . ' = :money ' .
            'WHERE ' . $player['where_sql'] . ' LIMIT 1';
        $params = $player['params'];
        $params[':money'] = json_encode($next, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);

        $this->logAudit($pdo, $serverId, 'players.update_money', $identifier, $request, [
            'framework' => $framework,
            'mode' => $mode,
            'money' => $money,
        ]);

        return Response::json(['ok' => true]);
    }

    private function updateEsxMoney(
        \PDO $pdo,
        array $config,
        string $identifier,
        array $money,
        string $mode,
        Request $request,
        int $serverId
    ): Response {
        $cols = Schema::columns($pdo, $this->resolveTable($pdo, $config, 'users') ?? 'users');
        $accountsCol = $this->pickColumn($cols, [$config['accounts_column'] ?? null, 'accounts']);
        $moneyCol = $this->pickColumn($cols, [$config['money_column'] ?? null, 'money', 'cash']);
        $bankCol = $this->pickColumn($cols, [$config['bank_column'] ?? null, 'bank']);
        $blackCol = $this->pickColumn($cols, [$config['black_money_column'] ?? null, 'black_money']);

        if ($accountsCol === null && $moneyCol === null && $bankCol === null && $blackCol === null) {
            return Response::json(['ok' => false, 'error' => 'unsupported_operation'], 422);
        }

        $selectCols = array_values(array_filter([$accountsCol, $moneyCol, $bankCol, $blackCol], static fn (?string $value): bool => $value !== null));
        $player = $this->loadEsxUser($pdo, $config, $identifier, $selectCols);
        if ($player === null) {
            return Response::json(['ok' => false, 'error' => 'not_found'], 404);
        }

        $updates = [];
        $params = $player['params'];

        $normalized = $this->normalizeEsxMoneyKeys($money);
        if ($accountsCol !== null) {
            $accounts = $this->decodeAccounts($player['row'][$accountsCol] ?? null);
            $accounts = $this->applyAccountChanges($accounts, $normalized, $mode);
            $updates[] = SqlIdentifier::quote($accountsCol) . ' = :accounts';
            $params[':accounts'] = json_encode($accounts, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
        }

        if ($moneyCol !== null && isset($normalized['cash'])) {
            $current = $this->numericFromRow($player['row'][$moneyCol] ?? null);
            $updates[] = SqlIdentifier::quote($moneyCol) . ' = :money';
            $params[':money'] = $this->applyScalarMoneyChange($current, $normalized['cash'], $mode);
        }

        if ($bankCol !== null && isset($normalized['bank'])) {
            $current = $this->numericFromRow($player['row'][$bankCol] ?? null);
            $updates[] = SqlIdentifier::quote($bankCol) . ' = :bank';
            $params[':bank'] = $this->applyScalarMoneyChange($current, $normalized['bank'], $mode);
        }

        if ($blackCol !== null && isset($normalized['black_money'])) {
            $current = $this->numericFromRow($player['row'][$blackCol] ?? null);
            $updates[] = SqlIdentifier::quote($blackCol) . ' = :black_money';
            $params[':black_money'] = $this->applyScalarMoneyChange($current, $normalized['black_money'], $mode);
        }

        if (count($updates) === 0) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $sql = 'UPDATE ' . SqlIdentifier::quote($player['table']) . ' SET ' . implode(', ', $updates) .
            ' WHERE ' . $player['where_sql'] . ' LIMIT 1';
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);

        $this->logAudit($pdo, $serverId, 'players.update_money', $identifier, $request, [
            'framework' => 'esx',
            'mode' => $mode,
            'money' => $normalized,
        ]);

        return Response::json(['ok' => true]);
    }
    private function updateQbInventory(
        \PDO $pdo,
        array $inventoryCfg,
        array $playersCfg,
        string $identifier,
        string $item,
        int $amount,
        string $action,
        array|null $metadata,
        Request $request,
        int $serverId,
        string $system
    ): Response {
        $table = $this->resolveTable($pdo, $inventoryCfg, 'players');
        if ($table === null) {
            return Response::json(['ok' => false, 'error' => 'unsupported_operation'], 422);
        }

        $cols = Schema::columns($pdo, $table);
        $inventoryCol = $this->pickColumn($cols, [
            $inventoryCfg['inventory_column'] ?? null,
            $inventoryCfg['items_column'] ?? null,
            $inventoryCfg['data_column'] ?? null,
            'inventory',
            'items',
        ]);
        if ($inventoryCol === null) {
            return Response::json(['ok' => false, 'error' => 'unsupported_operation'], 422);
        }

        $matchCols = array_values(array_unique(array_filter([
            $this->pickColumn($cols, [$inventoryCfg['owner_column'] ?? null, $inventoryCfg['license_column'] ?? null, $playersCfg['license_column'] ?? null, 'license']),
            $this->pickColumn($cols, [$inventoryCfg['citizenid_column'] ?? null, $playersCfg['citizenid_column'] ?? null, 'citizenid']),
            $this->pickColumn($cols, [$playersCfg['identifier_column'] ?? null, 'identifier']),
        ], static fn (?string $value): bool => $value !== null)));

        if (count($matchCols) === 0) {
            return Response::json(['ok' => false, 'error' => 'unsupported_operation'], 422);
        }

        $match = $this->buildMatch($matchCols, $identifier);
        $row = $this->fetchRow($pdo, $table, array_merge([$inventoryCol], $matchCols), $match['sql'], $match['params']);
        if (!is_array($row)) {
            return Response::json(['ok' => false, 'error' => 'not_found'], 404);
        }

        $payload = $row[$inventoryCol] ?? null;
        [$nextPayload, $updatedItems] = $this->applyInventoryChange($payload, $item, $amount, $action, $metadata);
        if ($nextPayload === null) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $sql = 'UPDATE ' . SqlIdentifier::quote($table) . ' SET ' . SqlIdentifier::quote($inventoryCol) . ' = :inv ' .
            'WHERE ' . $match['sql'] . ' LIMIT 1';
        $params = $match['params'];
        $params[':inv'] = $nextPayload;
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);

        $this->logAudit($pdo, $serverId, 'players.update_inventory', $identifier, $request, [
            'system' => $system,
            'action' => $action,
            'item' => $item,
            'amount' => $amount,
        ]);

        return Response::json(['ok' => true, 'items' => $updatedItems]);
    }

    private function updateOxInventory(
        \PDO $pdo,
        array $inventoryCfg,
        array $playersCfg,
        string $identifier,
        string $item,
        int $amount,
        string $action,
        array|null $metadata,
        Request $request,
        int $serverId
    ): Response {
        $table = $this->resolveTable($pdo, $inventoryCfg, 'ox_inventory');
        if ($table === null) {
            return Response::json(['ok' => false, 'error' => 'unsupported_operation'], 422);
        }

        $cols = Schema::columns($pdo, $table);
        $ownerCol = $this->pickColumn($cols, [$inventoryCfg['owner_column'] ?? null, 'owner']);
        $dataCol = $this->pickColumn($cols, [$inventoryCfg['data_column'] ?? null, $inventoryCfg['items_column'] ?? null, 'data', 'items']);
        $nameCol = $this->pickColumn($cols, [$inventoryCfg['name_column'] ?? null, 'name']);
        if ($ownerCol === null || $dataCol === null) {
            return Response::json(['ok' => false, 'error' => 'unsupported_operation'], 422);
        }

        $player = $this->players->findProfile($pdo, $this->resolveFramework([]), $identifier, $playersCfg);
        $owners = $this->ownerCandidates($player);
        if (count($owners) === 0) {
            $owners = [$identifier];
        }

        $conditions = [];
        $params = [];
        foreach ($owners as $idx => $owner) {
            $param = ':o' . $idx;
            $conditions[] = SqlIdentifier::quote($ownerCol) . ' = ' . $param;
            $params[$param] = $owner;
        }
        $where = implode(' OR ', $conditions);
        if ($nameCol !== null) {
            $where = '(' . $where . ') AND ' . SqlIdentifier::quote($nameCol) . ' = :invname';
            $params[':invname'] = 'player';
        }

        $row = $this->fetchRow($pdo, $table, [$dataCol], $where, $params);
        if (!is_array($row)) {
            return Response::json(['ok' => false, 'error' => 'not_found'], 404);
        }

        $payload = $row[$dataCol] ?? null;
        [$nextPayload, $updatedItems] = $this->applyInventoryChange($payload, $item, $amount, $action, $metadata);
        if ($nextPayload === null) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $sql = 'UPDATE ' . SqlIdentifier::quote($table) . ' SET ' . SqlIdentifier::quote($dataCol) . ' = :inv ' .
            'WHERE ' . $where . ' LIMIT 1';
        $params[':inv'] = $nextPayload;
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);

        $this->logAudit($pdo, $serverId, 'players.update_inventory', $identifier, $request, [
            'system' => 'ox_inventory',
            'action' => $action,
            'item' => $item,
            'amount' => $amount,
        ]);

        return Response::json(['ok' => true, 'items' => $updatedItems]);
    }

    /**
     * @return array{0:?string,1:array<int, array<string, mixed>>}
     */
    private function applyInventoryChange(mixed $payload, string $item, int $amount, string $action, ?array $metadata): array
    {
        $decoded = $payload;
        if (is_string($decoded)) {
            $json = json_decode($decoded, true);
            if (is_array($json)) {
                $decoded = $json;
            }
        }

        $containerKey = null;
        $items = [];
        if (is_array($decoded) && isset($decoded['items']) && is_array($decoded['items'])) {
            $containerKey = 'items';
            $items = $decoded['items'];
        } elseif (is_array($decoded)) {
            $items = $decoded;
        }

        if (!is_array($items)) {
            $items = [];
        }

        $items = $this->normalizeItemList($items);
        $items = $this->mutateItems($items, $item, $amount, $action, $metadata);

        if ($containerKey !== null) {
            if (!is_array($decoded)) {
                $decoded = [];
            }
            $decoded[$containerKey] = array_values($items);
            return [json_encode($decoded, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE), $items];
        }

        return [json_encode(array_values($items), JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE), $items];
    }

    /**
     * @param array<int, mixed> $items
     * @return array<int, array<string, mixed>>
     */
    private function normalizeItemList(array $items): array
    {
        $out = [];
        foreach ($items as $item) {
            if (is_array($item)) {
                $out[] = $item;
            }
        }
        return $out;
    }

    /**
     * @param array<int, array<string, mixed>> $items
     * @return array<int, array<string, mixed>>
     */
    private function mutateItems(array $items, string $name, int $amount, string $action, ?array $metadata): array
    {
        $matchIndex = null;
        foreach ($items as $idx => $item) {
            if (!isset($item['name']) || !is_string($item['name'])) {
                continue;
            }
            if (trim($item['name']) !== $name) {
                continue;
            }
            if (!$this->metadataMatches($metadata, $item)) {
                continue;
            }
            $matchIndex = $idx;
            break;
        }

        if ($matchIndex === null) {
            if ($action === 'remove') {
                return $items;
            }
            $newItem = [
                'name' => $name,
                'amount' => $amount,
            ];
            $slot = $this->nextSlot($items);
            if ($slot !== null) {
                $newItem['slot'] = $slot;
            }
            if (is_array($metadata)) {
                if ($this->itemsUseInfo($items)) {
                    $newItem['info'] = $metadata;
                } else {
                    $newItem['metadata'] = $metadata;
                }
            }
            $items[] = $newItem;
            return $items;
        }

        $current = $this->getItemAmount($items[$matchIndex]);
        if ($action === 'add') {
            $next = $current + $amount;
        } elseif ($action === 'remove') {
            $next = $current - $amount;
        } else {
            $next = $amount;
        }

        if ($next <= 0) {
            unset($items[$matchIndex]);
            return array_values($items);
        }

        $this->setItemAmount($items[$matchIndex], $next);
        return $items;
    }

    private function itemsUseInfo(array $items): bool
    {
        foreach ($items as $item) {
            if (isset($item['info']) && is_array($item['info'])) {
                return true;
            }
        }
        return false;
    }

    private function metadataMatches(?array $metadata, array $item): bool
    {
        if ($metadata === null) {
            return true;
        }
        $candidate = null;
        if (isset($item['metadata']) && is_array($item['metadata'])) {
            $candidate = $item['metadata'];
        } elseif (isset($item['info']) && is_array($item['info'])) {
            $candidate = $item['info'];
        }
        if ($candidate === null) {
            return false;
        }
        return $candidate == $metadata;
    }

    private function nextSlot(array $items): ?int
    {
        $max = null;
        foreach ($items as $item) {
            if (!isset($item['slot']) || !is_numeric($item['slot'])) {
                continue;
            }
            $slot = (int)$item['slot'];
            if ($max === null || $slot > $max) {
                $max = $slot;
            }
        }
        if ($max === null) {
            return null;
        }
        return $max + 1;
    }

    /**
     * @param array<string, mixed> $item
     */
    private function getItemAmount(array $item): int
    {
        if (isset($item['amount']) && is_numeric($item['amount'])) {
            return (int)$item['amount'];
        }
        if (isset($item['count']) && is_numeric($item['count'])) {
            return (int)$item['count'];
        }
        if (isset($item['qty']) && is_numeric($item['qty'])) {
            return (int)$item['qty'];
        }
        return 0;
    }

    /**
     * @param array<string, mixed> $item
     */
    private function setItemAmount(array &$item, int $amount): void
    {
        if (array_key_exists('amount', $item)) {
            $item['amount'] = $amount;
            return;
        }
        if (array_key_exists('count', $item)) {
            $item['count'] = $amount;
            return;
        }
        if (array_key_exists('qty', $item)) {
            $item['qty'] = $amount;
            return;
        }
        $item['amount'] = $amount;
    }
    private function buildJobPayload(mixed $current, string $job, ?int $grade): string
    {
        $payload = [];
        if (is_string($current) && trim($current) !== '') {
            $decoded = json_decode($current, true);
            if (is_array($decoded)) {
                $payload = $decoded;
            }
        } elseif (is_array($current)) {
            $payload = $current;
        }

        $payload['name'] = $job;
        if (!isset($payload['label']) || !is_string($payload['label']) || trim($payload['label']) === '') {
            $payload['label'] = $job;
        }
        if ($grade !== null) {
            if (isset($payload['grade']) && is_array($payload['grade'])) {
                $payload['grade']['level'] = $grade;
                if (!isset($payload['grade']['name'])) {
                    $payload['grade']['name'] = (string)$grade;
                }
            } else {
                $payload['grade'] = $grade;
            }
        }

        return json_encode($payload, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
    }

    private function buildGangPayload(mixed $current, string $gang, ?int $grade): string
    {
        $payload = [];
        if (is_string($current) && trim($current) !== '') {
            $decoded = json_decode($current, true);
            if (is_array($decoded)) {
                $payload = $decoded;
            }
        } elseif (is_array($current)) {
            $payload = $current;
        }

        $name = $gang === '' ? 'none' : $gang;
        $payload['name'] = $name;
        if (!isset($payload['label']) || !is_string($payload['label']) || trim($payload['label']) === '') {
            $payload['label'] = $name === 'none' ? 'No Gang' : $name;
        }
        if ($grade !== null) {
            if (isset($payload['grade']) && is_array($payload['grade'])) {
                $payload['grade']['level'] = $grade;
                if (!isset($payload['grade']['name'])) {
                    $payload['grade']['name'] = (string)$grade;
                }
            } else {
                $payload['grade'] = $grade;
            }
        }

        return json_encode($payload, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
    }

    /**
     * @return array<string, float>
     */
    private function decodeMoney(mixed $value): array
    {
        $decoded = null;
        if (is_string($value) && trim($value) !== '') {
            $decoded = json_decode($value, true);
        } elseif (is_array($value)) {
            $decoded = $value;
        }
        if (!is_array($decoded)) {
            return [];
        }
        $out = [];
        foreach ($decoded as $key => $amount) {
            if (!is_string($key) || !is_numeric($amount)) {
                continue;
            }
            $out[$key] = (float)$amount;
        }
        return $out;
    }

    /**
     * @param array<string, float> $current
     * @param array<string, float> $changes
     * @return array<string, float>
     */
    private function applyMoneyChanges(array $current, array $changes, string $mode): array
    {
        foreach ($changes as $key => $value) {
            $existing = $current[$key] ?? 0.0;
            if ($mode === 'add') {
                $next = $existing + $value;
            } elseif ($mode === 'remove') {
                $next = $existing - $value;
            } else {
                $next = $value;
            }
            if ($next < 0) {
                $next = 0;
            }
            $current[$key] = $next;
        }
        return $current;
    }

    /**
     * @param array<string, mixed>|null $data
     * @return array<string, float>
     */
    private function parseMoneyInput(?array $data): array
    {
        if (!is_array($data) || !isset($data['money']) || !is_array($data['money'])) {
            return [];
        }
        $out = [];
        foreach ($data['money'] as $key => $value) {
            if (!is_string($key) || !is_numeric($value)) {
                continue;
            }
            $out[$key] = (float)$value;
        }
        return $out;
    }

    /**
     * @param array<string, float> $money
     * @return array<string, float>
     */
    private function normalizeEsxMoneyKeys(array $money): array
    {
        $out = [];
        foreach ($money as $key => $value) {
            $key = strtolower(trim($key));
            if ($key === 'money' || $key === 'cash') {
                $out['cash'] = $value;
                continue;
            }
            if ($key === 'bank') {
                $out['bank'] = $value;
                continue;
            }
            if ($key === 'black_money' || $key === 'dirty') {
                $out['black_money'] = $value;
            }
        }
        return $out;
    }

    /**
     * @return array<int, array<string, mixed>>|array<string, mixed>
     */
    private function decodeAccounts(mixed $value): array
    {
        if (is_string($value) && trim($value) !== '') {
            $decoded = json_decode($value, true);
            if (is_array($decoded)) {
                return $decoded;
            }
        }
        if (is_array($value)) {
            return $value;
        }
        return [];
    }

    /**
     * @param array<int, array<string, mixed>>|array<string, mixed> $accounts
     * @param array<string, float> $changes
     * @return array<int, array<string, mixed>>|array<string, mixed>
     */
    private function applyAccountChanges(array $accounts, array $changes, string $mode): array
    {
        $isList = array_keys($accounts) === array_keys(array_values($accounts));
        if ($isList) {
            foreach ($accounts as &$account) {
                if (!is_array($account)) {
                    continue;
                }
                $name = '';
                if (isset($account['name']) && is_string($account['name'])) {
                    $name = strtolower(trim($account['name']));
                } elseif (isset($account['account']) && is_string($account['account'])) {
                    $name = strtolower(trim($account['account']));
                }
                if ($name === '') {
                    continue;
                }
                $key = $name === 'money' ? 'cash' : $name;
                if (!isset($changes[$key])) {
                    continue;
                }
                $current = $this->numericFromRow($account['money'] ?? 0);
                $account['money'] = $this->applyScalarMoneyChange($current, $changes[$key], $mode);
            }
            return $accounts;
        }

        foreach ($changes as $key => $value) {
            $current = $this->numericFromRow($accounts[$key] ?? 0);
            $accounts[$key] = $this->applyScalarMoneyChange($current, $value, $mode);
        }
        return $accounts;
    }

    private function numericFromRow(mixed $value): float
    {
        if (is_numeric($value)) {
            return (float)$value;
        }
        return 0.0;
    }

    private function applyScalarMoneyChange(float $current, float $value, string $mode): float
    {
        if ($mode === 'add') {
            $next = $current + $value;
        } elseif ($mode === 'remove') {
            $next = $current - $value;
        } else {
            $next = $value;
        }
        if ($next < 0) {
            $next = 0;
        }
        return $next;
    }

    /**
     * @param array<string, mixed>|null $data
     * @return array<string, mixed>|false|null
     */
    private function parseMetadata(?array $data)
    {
        if (!is_array($data) || !array_key_exists('metadata', $data)) {
            return null;
        }
        $meta = $data['metadata'];
        if ($meta === null) {
            return null;
        }
        if (is_array($meta)) {
            return $meta;
        }
        if (is_string($meta)) {
            $meta = trim($meta);
            if ($meta === '') {
                return null;
            }
            $decoded = json_decode($meta, true);
            if (is_array($decoded)) {
                return $decoded;
            }
            return false;
        }
        return false;
    }

    /**
     * @param array<string, mixed>|null $data
     */
    private function maybeIntFromData(?array $data, string $key): ?int
    {
        if (!is_array($data) || !array_key_exists($key, $data)) {
            return null;
        }
        $value = $data[$key];
        if ($value === null || $value === '') {
            return null;
        }
        if (is_numeric($value)) {
            return (int)$value;
        }
        return null;
    }

    /**
     * @param array<string, mixed>|null $player
     * @return array<int, string>
     */
    private function ownerCandidates(?array $player): array
    {
        $candidates = [];
        if (!is_array($player)) {
            return $candidates;
        }
        foreach (['license', 'citizenid', 'identifier'] as $key) {
            if (isset($player[$key]) && is_string($player[$key]) && trim($player[$key]) !== '') {
                $candidates[] = trim($player[$key]);
            }
        }
        return array_values(array_unique($candidates));
    }

    private function requireAuth(string $permission): bool
    {
        if (!AuthSession::isLoggedIn()) {
            return false;
        }
        return Authorization::can($permission);
    }

    private function authErrorResponse(): Response
    {
        if (!AuthSession::isLoggedIn()) {
            return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
        }
        return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
    }

    /**
     * @param array<string, mixed> $meta
     */
    private function logAudit(\PDO $pdo, int $serverId, string $action, string $identifier, Request $request, array $meta): void
    {
        try {
            $this->audit->log(
                $pdo,
                $serverId,
                AuthSession::adminId(),
                $action,
                $identifier,
                null,
                $request->ip(),
                $meta
            );
        } catch (\Throwable $e) {
        }
    }
}
