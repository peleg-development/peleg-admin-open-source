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
use Peleg\Http\Request;
use Peleg\Http\Response;
use Peleg\Support\SqlIdentifier;

final class StatsController
{
    private App $app;
    private DbConfigRepository $configs;

    public function __construct(App $app)
    {
        $this->app = $app;
        $this->configs = new DbConfigRepository();
    }

    /**
     * @param array<string, string> $params
     */
    public function list(Request $request, array $params): Response
    {
        if (!AuthSession::isLoggedIn()) {
            return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
        }
        if (!Authorization::can('players.view')) {
            return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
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
        $inventoryCfg = isset($cfg['inventory']) && is_array($cfg['inventory']) ? $cfg['inventory'] : [];
        $pelegCfg = isset($cfg['peleg']) && is_array($cfg['peleg']) ? $cfg['peleg'] : [];

        $players = $this->fetchPlayersWithMoney($pdo, $framework, $playersCfg);
        $identifiers = $this->fetchPelegIdentifiers($pdo, $pelegCfg);
        foreach ($players as &$player) {
            $license = isset($player['license']) && is_string($player['license']) ? $player['license'] : '';
            if ($license !== '' && isset($identifiers[$license]) && is_array($identifiers[$license])) {
                $player['identifiers'] = $identifiers[$license];
            } else {
                $player['identifiers'] = null;
            }
        }
        unset($player);

        $inventorySystem = $this->resolveInventorySystem($pdo, $inventoryCfg);
        $playerIndex = $this->buildPlayerIndex($players);
        [$duplicates, $duplicateCounts] = $this->findDuplicateSerials(
            $pdo,
            $inventorySystem,
            $playersCfg,
            $inventoryCfg,
            $playerIndex
        );

        foreach ($players as &$player) {
            $key = $this->playerKey($player);
            $player['duplicate_serials'] = $key !== '' && isset($duplicateCounts[$key]) ? $duplicateCounts[$key] : 0;
        }
        unset($player);

        return Response::json([
            'ok' => true,
            'framework' => $framework,
            'inventory_system' => $inventorySystem,
            'players' => $players,
            'duplicates' => $duplicates,
        ]);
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
            if ($table === 'vrp_user_data' || $table === 'vrp_users') {
                return 'vrp';
            }
            return 'qb-inventory';
        }
        if (Schema::tableExists($pdo, 'vrp_user_data')) {
            return 'vrp';
        }
        if (Schema::tableExists($pdo, 'vrp_users')) {
            $cols = Schema::columns($pdo, 'vrp_users');
            if (in_array('inventory', $cols, true) || in_array('items', $cols, true) || in_array('data', $cols, true)) {
                return 'vrp';
            }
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
     * @param array<string, mixed> $playersCfg
     * @return array<int, array<string, mixed>>
     */
    private function fetchPlayersWithMoney(\PDO $pdo, string $framework, array $playersCfg): array
    {
        if ($framework === 'esx') {
            return $this->fetchEsxPlayers($pdo, $playersCfg);
        }
        if ($framework === 'qb' || $framework === 'qbox') {
            return $this->fetchQbPlayers($pdo, $playersCfg, $framework);
        }
        if ($framework === 'vrp') {
            return $this->fetchVrpPlayers($pdo, $playersCfg);
        }
        return [];
    }
    /**
     * @param array<string, mixed> $config
     * @return array<int, array<string, mixed>>
     */
    private function fetchQbPlayers(\PDO $pdo, array $config, string $framework): array
    {
        $table = $this->resolveTable($pdo, $config, 'players');
        if ($table === null) {
            return [];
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
        $nameCol = $this->pickColumn($cols, [$config['name_column'] ?? null, 'name']);
        $charinfoCol = $this->pickColumn($cols, [$config['charinfo_column'] ?? null, 'charinfo']);
        $firstnameCol = $this->pickColumn($cols, [$config['firstname_column'] ?? null, 'firstname']);
        $lastnameCol = $this->pickColumn($cols, [$config['lastname_column'] ?? null, 'lastname']);
        $moneyCol = $this->pickColumn($cols, [$config['money_column'] ?? null, 'money']);

        $select = array_values(array_unique(array_filter([
            $licenseCol,
            $citizenIdCol,
            $identifierCol,
            $nameCol,
            $charinfoCol,
            $firstnameCol,
            $lastnameCol,
            $moneyCol,
            $this->pickColumn($cols, ['cash']),
            $this->pickColumn($cols, ['bank']),
            $this->pickColumn($cols, ['crypto']),
            $this->pickColumn($cols, ['black_money']),
        ], static fn (?string $value): bool => $value !== null)));

        if (count($select) === 0) {
            return [];
        }

        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table);
        $rows = $pdo->query($sql)->fetchAll();

        $items = [];
        foreach ($rows as $row) {
            if (!is_array($row)) {
                continue;
            }

            $license = $licenseCol !== null ? $this->stringFromRow($row, $licenseCol) : '';
            $citizenId = $citizenIdCol !== null ? $this->stringFromRow($row, $citizenIdCol) : '';
            $identifier = $identifierCol !== null ? $this->stringFromRow($row, $identifierCol) : '';
            if ($identifier === '') {
                $identifier = $license !== '' ? $license : ($citizenId !== '' ? $citizenId : '');
            }
            if ($identifier === '') {
                continue;
            }

            $display = $this->resolveDisplayName($row, $nameCol, $firstnameCol, $lastnameCol, $charinfoCol, $identifier);
            $money = $this->decodeQbMoney($row, $moneyCol);
            $total = $this->sumMoney($money);

            $items[] = [
                'identifier' => $identifier,
                'license' => $license !== '' ? $license : $identifier,
                'citizenid' => $citizenId !== '' ? $citizenId : null,
                'display_name' => $display,
                'framework' => $framework,
                'money' => count($money) > 0 ? $money : null,
                'money_total' => $total,
                'duplicate_serials' => 0,
            ];
        }

        return $items;
    }

    /**
     * @param array<string, mixed> $config
     * @return array<int, array<string, mixed>>
     */
    private function fetchEsxPlayers(\PDO $pdo, array $config): array
    {
        $table = $this->resolveTable($pdo, $config, 'users');
        if ($table === null) {
            return [];
        }

        $cols = Schema::columns($pdo, $table);
        $identifierCol = $this->pickColumn($cols, [$config['identifier_column'] ?? null, 'identifier', 'license']);
        if ($identifierCol === null) {
            return [];
        }
        $licenseCol = $this->pickColumn($cols, [$config['license_column'] ?? null, 'license']);
        $firstnameCol = $this->pickColumn($cols, [$config['firstname_column'] ?? null, 'firstname']);
        $lastnameCol = $this->pickColumn($cols, [$config['lastname_column'] ?? null, 'lastname']);
        $nameCol = $this->pickColumn($cols, [$config['name_column'] ?? null, 'name']);
        $accountsCol = $this->pickColumn($cols, [$config['accounts_column'] ?? null, 'accounts']);
        $moneyCol = $this->pickColumn($cols, [$config['money_column'] ?? null, 'money', 'cash']);
        $bankCol = $this->pickColumn($cols, [$config['bank_column'] ?? null, 'bank']);
        $blackCol = $this->pickColumn($cols, [$config['black_money_column'] ?? null, 'black_money']);

        $select = array_values(array_unique(array_filter([
            $identifierCol,
            $licenseCol,
            $firstnameCol,
            $lastnameCol,
            $nameCol,
            $accountsCol,
            $moneyCol,
            $bankCol,
            $blackCol,
        ], static fn (?string $value): bool => $value !== null)));

        if (count($select) === 0) {
            return [];
        }

        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table);
        $rows = $pdo->query($sql)->fetchAll();

        $items = [];
        foreach ($rows as $row) {
            if (!is_array($row)) {
                continue;
            }

            $identifier = $this->stringFromRow($row, $identifierCol);
            if ($identifier === '') {
                continue;
            }
            $license = $licenseCol !== null ? $this->stringFromRow($row, $licenseCol) : '';
            if ($license === '') {
                $license = $identifier;
            }

            $display = $this->resolveDisplayName($row, $nameCol, $firstnameCol, $lastnameCol, null, $identifier);
            $money = $this->decodeEsxMoney($row, $accountsCol, $moneyCol, $bankCol, $blackCol);
            $total = $this->sumMoney($money);

            $items[] = [
                'identifier' => $identifier,
                'license' => $license,
                'citizenid' => null,
                'display_name' => $display,
                'framework' => 'esx',
                'money' => count($money) > 0 ? $money : null,
                'money_total' => $total,
                'duplicate_serials' => 0,
            ];
        }

        return $items;
    }

    /**
     * @param array<string, mixed> $config
     * @return array<int, array<string, mixed>>
     */
    private function fetchVrpPlayers(\PDO $pdo, array $config): array
    {
        $table = $this->resolveTable($pdo, $config, 'vrp_users');
        if ($table === null) {
            return [];
        }

        $cols = Schema::columns($pdo, $table);
        $idCol = $this->pickColumn($cols, [$config['identifier_column'] ?? null, 'id']);
        if ($idCol === null) {
            return [];
        }

        $licenseCol = $this->pickColumn($cols, [$config['license_column'] ?? null, 'license', 'identifier']);
        $nameCol = $this->pickColumn($cols, [$config['name_column'] ?? null, 'name']);
        $firstnameCol = $this->pickColumn($cols, [$config['firstname_column'] ?? null, 'firstname']);
        $lastnameCol = $this->pickColumn($cols, [$config['lastname_column'] ?? null, 'lastname']);
        $moneyCol = $this->pickColumn($cols, [$config['money_column'] ?? null, 'money', 'cash', 'wallet']);
        $bankCol = $this->pickColumn($cols, [$config['bank_column'] ?? null, 'bank', 'bank_money']);
        $blackCol = $this->pickColumn($cols, [$config['black_money_column'] ?? null, 'dirty_money', 'black_money']);

        $select = array_values(array_unique(array_filter([
            $idCol,
            $licenseCol,
            $nameCol,
            $firstnameCol,
            $lastnameCol,
            $moneyCol,
            $bankCol,
            $blackCol,
        ], static fn (?string $value): bool => $value !== null)));
        if (count($select) === 0) {
            return [];
        }

        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table);
        $rows = $pdo->query($sql)->fetchAll();

        $items = [];
        foreach ($rows as $row) {
            if (!is_array($row)) {
                continue;
            }

            $userId = $this->stringFromRow($row, $idCol);
            if ($userId === '') {
                continue;
            }

            $license = $licenseCol !== null ? $this->stringFromRow($row, $licenseCol) : '';
            if ($license === '') {
                $license = $userId;
            }

            $display = $this->resolveDisplayName($row, $nameCol, $firstnameCol, $lastnameCol, null, $userId);
            $money = [];
            if ($moneyCol !== null && isset($row[$moneyCol]) && is_numeric($row[$moneyCol])) {
                $money['cash'] = (float)$row[$moneyCol];
            }
            if ($bankCol !== null && isset($row[$bankCol]) && is_numeric($row[$bankCol])) {
                $money['bank'] = (float)$row[$bankCol];
            }
            if ($blackCol !== null && isset($row[$blackCol]) && is_numeric($row[$blackCol])) {
                $money['black_money'] = (float)$row[$blackCol];
            }

            $items[] = [
                'identifier' => $userId,
                'license' => $license,
                'citizenid' => $userId,
                'display_name' => $display,
                'framework' => 'vrp',
                'money' => count($money) > 0 ? $money : null,
                'money_total' => $this->sumMoney($money),
                'duplicate_serials' => 0,
            ];
        }

        return $items;
    }

    /**
     * @param array<string, mixed> $config
     * @return array<string, array<string, string>>
     */
    private function fetchPelegIdentifiers(\PDO $pdo, array $config): array
    {
        $table = $this->resolveTable($pdo, $config, 'peleg_player_data');
        if ($table === null) {
            return [];
        }

        $cols = Schema::columns($pdo, $table);
        $licenseCol = $this->pickColumn($cols, [$config['license_column'] ?? null, 'license']);
        $keyCol = $this->pickColumn($cols, [$config['key_column'] ?? null, 'key']);
        $valueCol = $this->pickColumn($cols, [$config['value_column'] ?? null, 'value', 'data']);

        if ($licenseCol === null || $valueCol === null) {
            return [];
        }

        $select = [$licenseCol, $valueCol];
        if ($keyCol !== null) {
            $select[] = $keyCol;
        }

        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table);
        $rows = $pdo->query($sql)->fetchAll();

        $out = [];
        foreach ($rows as $row) {
            if (!is_array($row)) {
                continue;
            }

            $license = $this->stringFromRow($row, $licenseCol);
            if ($license === '') {
                continue;
            }

            $value = $row[$valueCol] ?? null;
            if (is_string($value)) {
                $decoded = json_decode($value, true);
                if ($decoded !== null) {
                    $value = $decoded;
                }
            }

            $key = $keyCol !== null && isset($row[$keyCol]) && is_string($row[$keyCol]) ? trim($row[$keyCol]) : '';
            if ($key === 'identifiers' && is_array($value)) {
                $out[$license] = $this->sanitizeIdentifiers($value);
                continue;
            }

            if (is_array($value) && isset($value['identifiers']) && is_array($value['identifiers'])) {
                $out[$license] = $this->sanitizeIdentifiers($value['identifiers']);
            }
        }

        return $out;
    }
    /**
     * @param array<string, mixed> $playersCfg
     * @param array<string, mixed> $inventoryCfg
     * @param array<string, array<string, mixed>> $playerIndex
     * @return array{0:array<int, array<string, mixed>>,1:array<string, int>}
     */
    private function findDuplicateSerials(
        \PDO $pdo,
        string $system,
        array $playersCfg,
        array $inventoryCfg,
        array $playerIndex
    ): array {
        if ($system === 'ox_inventory') {
            return $this->scanOxInventory($pdo, $inventoryCfg, $playerIndex);
        }
        if ($system === 'qb-inventory' || $system === 'qs-inventory') {
            return $this->scanQbInventory($pdo, $playersCfg, $inventoryCfg, $playerIndex, $system);
        }
        return [[], []];
    }

    /**
     * @param array<string, mixed> $inventoryCfg
     * @param array<string, array<string, mixed>> $playerIndex
     * @return array{0:array<int, array<string, mixed>>,1:array<string, int>}
     */
    private function scanOxInventory(\PDO $pdo, array $inventoryCfg, array $playerIndex): array
    {
        $table = $this->resolveTable($pdo, $inventoryCfg, 'ox_inventory');
        if ($table === null) {
            return [[], []];
        }

        $cols = Schema::columns($pdo, $table);
        $ownerCol = $this->pickColumn($cols, [$inventoryCfg['owner_column'] ?? null, 'owner']);
        $dataCol = $this->pickColumn($cols, [$inventoryCfg['data_column'] ?? null, $inventoryCfg['items_column'] ?? null, 'data', 'items']);
        $nameCol = $this->pickColumn($cols, [$inventoryCfg['name_column'] ?? null, 'name']);
        if ($ownerCol === null || $dataCol === null) {
            return [[], []];
        }

        $select = [$ownerCol, $dataCol];
        if ($nameCol !== null) {
            $select[] = $nameCol;
        }

        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table);
        if ($nameCol !== null) {
            $sql .= ' WHERE ' . SqlIdentifier::quote($nameCol) . ' = :name';
        }

        $stmt = $pdo->prepare($sql);
        $params = $nameCol !== null ? [':name' => 'player'] : [];
        $stmt->execute($params);
        $rows = $stmt->fetchAll();

        $serials = [];
        foreach ($rows as $row) {
            if (!is_array($row)) {
                continue;
            }
            $owner = $this->stringFromRow($row, $ownerCol);
            if ($owner === '') {
                continue;
            }
            $items = $this->decodeInventoryItems($row[$dataCol] ?? null);
            foreach ($items as $item) {
                $serial = $this->extractSerial($item);
                if ($serial === '') {
                    continue;
                }
                $serials[$serial][] = [
                    'item' => isset($item['name']) && is_string($item['name']) ? $item['name'] : 'unknown',
                    'slot' => isset($item['slot']) && is_numeric($item['slot']) ? (int)$item['slot'] : null,
                    'owner' => $this->resolveOwnerFromKey($owner, $playerIndex),
                ];
            }
        }

        return $this->buildDuplicateResponse($serials);
    }

    /**
     * @param array<string, mixed> $playersCfg
     * @param array<string, mixed> $inventoryCfg
     * @param array<string, array<string, mixed>> $playerIndex
     * @return array{0:array<int, array<string, mixed>>,1:array<string, int>}
     */
    private function scanQbInventory(
        \PDO $pdo,
        array $playersCfg,
        array $inventoryCfg,
        array $playerIndex,
        string $system
    ): array {
        $table = $this->resolveTable($pdo, $inventoryCfg, 'players');
        if ($table === null) {
            return [[], []];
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
            return [[], []];
        }

        $licenseCol = $this->pickColumn($cols, [$playersCfg['license_column'] ?? null, 'license']);
        $citizenIdCol = $this->pickColumn($cols, [$playersCfg['citizenid_column'] ?? null, 'citizenid']);
        $identifierCol = $this->pickColumn($cols, [
            $playersCfg['identifier_column'] ?? null,
            $licenseCol,
            $citizenIdCol,
            'license',
            'citizenid',
        ]);

        $select = array_values(array_unique(array_filter([
            $inventoryCol,
            $licenseCol,
            $citizenIdCol,
            $identifierCol,
        ], static fn (?string $value): bool => $value !== null)));

        if (count($select) === 0) {
            return [[], []];
        }

        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table);
        $rows = $pdo->query($sql)->fetchAll();

        $serials = [];
        foreach ($rows as $row) {
            if (!is_array($row)) {
                continue;
            }

            $ownerInfo = $this->resolveOwnerFromRow($row, $licenseCol, $citizenIdCol, $identifierCol, $playerIndex);
            $items = $this->decodeInventoryItems($row[$inventoryCol] ?? null);
            foreach ($items as $item) {
                $serial = $this->extractSerial($item);
                if ($serial === '') {
                    continue;
                }
                $serials[$serial][] = [
                    'item' => isset($item['name']) && is_string($item['name']) ? $item['name'] : 'unknown',
                    'slot' => isset($item['slot']) && is_numeric($item['slot']) ? (int)$item['slot'] : null,
                    'owner' => $ownerInfo,
                ];
            }
        }

        return $this->buildDuplicateResponse($serials);
    }

    /**
     * @param array<string, array<int, array<string, mixed>>> $serials
     * @return array{0:array<int, array<string, mixed>>,1:array<string, int>}
     */
    private function buildDuplicateResponse(array $serials): array
    {
        $duplicates = [];
        $counts = [];

        foreach ($serials as $serial => $entries) {
            if (!is_array($entries) || count($entries) < 2) {
                continue;
            }

            $items = [];
            $owners = [];
            foreach ($entries as $entry) {
                if (!is_array($entry)) {
                    continue;
                }
                $itemName = isset($entry['item']) && is_string($entry['item']) ? $entry['item'] : 'unknown';
                if (!in_array($itemName, $items, true)) {
                    $items[] = $itemName;
                }

                $owner = isset($entry['owner']) && is_array($entry['owner']) ? $entry['owner'] : [];
                $owners[] = [
                    'owner' => $owner['key'] ?? null,
                    'license' => $owner['license'] ?? null,
                    'identifier' => $owner['identifier'] ?? null,
                    'citizenid' => $owner['citizenid'] ?? null,
                    'display_name' => $owner['display_name'] ?? null,
                    'slot' => $entry['slot'] ?? null,
                    'item' => $itemName,
                ];

                $key = is_string($owner['key'] ?? null) ? $owner['key'] : '';
                if ($key !== '') {
                    $counts[$key] = ($counts[$key] ?? 0) + 1;
                }
            }

            $duplicates[] = [
                'serial' => $serial,
                'items' => $items,
                'owners' => $owners,
            ];
        }

        return [$duplicates, $counts];
    }

    /**
     * @return array<int, array<string, mixed>>
     */
    private function decodeInventoryItems(mixed $payload): array
    {
        if (is_string($payload)) {
            $decoded = json_decode($payload, true);
            if ($decoded !== null) {
                $payload = $decoded;
            }
        }

        if (is_array($payload) && isset($payload['items']) && is_array($payload['items'])) {
            $payload = $payload['items'];
        }

        if (!is_array($payload)) {
            return [];
        }

        $items = [];
        foreach ($payload as $item) {
            if (is_array($item)) {
                $items[] = $item;
            }
        }
        return $items;
    }

    private function extractSerial(array $item): string
    {
        $meta = null;
        if (isset($item['metadata'])) {
            $meta = $item['metadata'];
        } elseif (isset($item['info'])) {
            $meta = $item['info'];
        }

        if (is_string($meta)) {
            $decoded = json_decode($meta, true);
            if (is_array($decoded)) {
                $meta = $decoded;
            }
        }

        if (!is_array($meta)) {
            return '';
        }

        $keys = ['serial', 'serialnumber', 'serialNumber', 'weaponserial', 'weapon_serial', 'serial_no', 'serialNo'];
        foreach ($keys as $key) {
            if (isset($meta[$key]) && is_string($meta[$key])) {
                $serial = trim($meta[$key]);
                if ($serial !== '') {
                    return $serial;
                }
            }
        }

        return '';
    }
    /**
     * @param array<int, array<string, mixed>> $players
     * @return array<string, array<string, mixed>>
     */
    private function buildPlayerIndex(array $players): array
    {
        $index = [];
        foreach ($players as $player) {
            if (!is_array($player)) {
                continue;
            }
            $license = $player['license'] ?? null;
            $identifier = $player['identifier'] ?? null;
            $citizenid = $player['citizenid'] ?? null;
            $displayName = $player['display_name'] ?? null;
            foreach (['license', 'identifier', 'citizenid'] as $key) {
                if (isset($player[$key]) && is_string($player[$key]) && $player[$key] !== '') {
                    $index[$player[$key]] = [
                        'key' => $player[$key],
                        'license' => $license,
                        'identifier' => $identifier,
                        'citizenid' => $citizenid,
                        'display_name' => $displayName,
                    ];
                }
            }
        }
        return $index;
    }

    /**
     * @param array<string, mixed> $row
     * @param array<string, array<string, mixed>> $playerIndex
     * @return array<string, mixed>
     */
    private function resolveOwnerFromRow(array $row, ?string $licenseCol, ?string $citizenIdCol, ?string $identifierCol, array $playerIndex): array
    {
        $license = $licenseCol !== null ? $this->stringFromRow($row, $licenseCol) : '';
        $citizen = $citizenIdCol !== null ? $this->stringFromRow($row, $citizenIdCol) : '';
        $identifier = $identifierCol !== null ? $this->stringFromRow($row, $identifierCol) : '';

        $key = $license !== '' ? $license : ($identifier !== '' ? $identifier : $citizen);
        return $this->resolveOwnerFromKey($key, $playerIndex, $license, $identifier, $citizen);
    }

    /**
     * @param array<string, array<string, mixed>> $playerIndex
     * @return array<string, mixed>
     */
    private function resolveOwnerFromKey(string $key, array $playerIndex, string $license = '', string $identifier = '', string $citizenid = ''): array
    {
        if ($key !== '' && isset($playerIndex[$key]) && is_array($playerIndex[$key])) {
            return $playerIndex[$key];
        }

        return [
            'key' => $key !== '' ? $key : null,
            'license' => $license !== '' ? $license : null,
            'identifier' => $identifier !== '' ? $identifier : null,
            'citizenid' => $citizenid !== '' ? $citizenid : null,
            'display_name' => null,
        ];
    }

    /**
     * @param array<string, mixed> $player
     */
    private function playerKey(array $player): string
    {
        foreach (['license', 'identifier', 'citizenid'] as $key) {
            if (isset($player[$key]) && is_string($player[$key]) && $player[$key] !== '') {
                return $player[$key];
            }
        }
        return '';
    }

    /**
     * @param array<string, mixed> $row
     */
    private function resolveDisplayName(array $row, ?string $nameCol, ?string $firstnameCol, ?string $lastnameCol, ?string $charinfoCol, string $fallback): string
    {
        $name = $nameCol !== null ? $this->stringFromRow($row, $nameCol) : '';
        if ($name === '' && $firstnameCol !== null && $lastnameCol !== null) {
            $first = $this->stringFromRow($row, $firstnameCol);
            $last = $this->stringFromRow($row, $lastnameCol);
            $combo = trim($first . ' ' . $last);
            if ($combo !== '') {
                $name = $combo;
            }
        }
        if ($name === '' && $charinfoCol !== null && isset($row[$charinfoCol]) && is_string($row[$charinfoCol])) {
            $decoded = json_decode($row[$charinfoCol], true);
            if (is_array($decoded)) {
                $first = isset($decoded['firstname']) && is_string($decoded['firstname']) ? trim($decoded['firstname']) : '';
                $last = isset($decoded['lastname']) && is_string($decoded['lastname']) ? trim($decoded['lastname']) : '';
                $combo = trim($first . ' ' . $last);
                if ($combo !== '') {
                    $name = $combo;
                }
            }
        }
        return $name !== '' ? $name : $fallback;
    }

    /**
     * @param array<string, mixed> $row
     * @return array<string, float>
     */
    private function decodeQbMoney(array $row, ?string $moneyCol): array
    {
        $money = [];
        if ($moneyCol !== null && isset($row[$moneyCol])) {
            $value = $row[$moneyCol];
            if (is_string($value) && trim($value) !== '') {
                $decoded = json_decode($value, true);
                if (is_array($decoded)) {
                    $value = $decoded;
                }
            }
            if (is_array($value)) {
                foreach ($value as $key => $amount) {
                    if (!is_string($key) || !is_numeric($amount)) {
                        continue;
                    }
                    $money[$key] = (float)$amount;
                }
            }
        }

        foreach (['cash', 'bank', 'crypto', 'black_money'] as $key) {
            if (isset($row[$key]) && is_numeric($row[$key]) && !isset($money[$key])) {
                $money[$key] = (float)$row[$key];
            }
        }

        return $money;
    }

    /**
     * @param array<string, mixed> $row
     * @return array<string, float>
     */
    private function decodeEsxMoney(array $row, ?string $accountsCol, ?string $moneyCol, ?string $bankCol, ?string $blackCol): array
    {
        $money = [];
        if ($accountsCol !== null && isset($row[$accountsCol])) {
            $value = $row[$accountsCol];
            if (is_string($value) && trim($value) !== '') {
                $decoded = json_decode($value, true);
                if (is_array($decoded)) {
                    $value = $decoded;
                }
            }
            if (is_array($value)) {
                $isList = array_keys($value) === array_keys(array_values($value));
                if ($isList) {
                    foreach ($value as $entry) {
                        if (!is_array($entry)) {
                            continue;
                        }
                        $name = '';
                        if (isset($entry['name']) && is_string($entry['name'])) {
                            $name = strtolower(trim($entry['name']));
                        } elseif (isset($entry['account']) && is_string($entry['account'])) {
                            $name = strtolower(trim($entry['account']));
                        }
                        if ($name === '' || !isset($entry['money']) || !is_numeric($entry['money'])) {
                            continue;
                        }
                        $key = $name === 'money' ? 'cash' : $name;
                        $money[$key] = (float)$entry['money'];
                    }
                } else {
                    foreach ($value as $key => $amount) {
                        if (!is_string($key) || !is_numeric($amount)) {
                            continue;
                        }
                        $money[$key] = (float)$amount;
                    }
                }
            }
        }

        if ($moneyCol !== null && isset($row[$moneyCol]) && is_numeric($row[$moneyCol])) {
            $money['cash'] = (float)$row[$moneyCol];
        }
        if ($bankCol !== null && isset($row[$bankCol]) && is_numeric($row[$bankCol])) {
            $money['bank'] = (float)$row[$bankCol];
        }
        if ($blackCol !== null && isset($row[$blackCol]) && is_numeric($row[$blackCol])) {
            $money['black_money'] = (float)$row[$blackCol];
        }

        return $money;
    }

    /**
     * @param array<string, float> $money
     */
    private function sumMoney(array $money): float
    {
        $total = 0.0;
        foreach ($money as $amount) {
            if (is_numeric($amount)) {
                $total += (float)$amount;
            }
        }
        return $total;
    }

    /**
     * @param array<string, mixed> $identifiers
     * @return array<string, string>
     */
    private function sanitizeIdentifiers(array $identifiers): array
    {
        $out = [];
        foreach ($identifiers as $key => $value) {
            if (!is_string($key)) {
                continue;
            }
            if (is_string($value)) {
                $out[$key] = $value;
                continue;
            }
            if (is_numeric($value)) {
                $out[$key] = (string)$value;
            }
        }
        return $out;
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
     * @param array<string, mixed> $row
     */
    private function stringFromRow(array $row, ?string $column): string
    {
        if ($column === null) {
            return '';
        }
        $value = $row[$column] ?? null;
        if (is_string($value)) {
            return trim($value);
        }
        if (is_numeric($value)) {
            return (string)$value;
        }
        return '';
    }
}
