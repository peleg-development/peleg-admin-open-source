<?php
declare(strict_types=1);

namespace Peleg\Framework;

use Peleg\Db\Schema;
use Peleg\Support\SqlIdentifier;

final class PlayersRepository
{
    /**
     * @param array<string, mixed> $config
     * @return array<int, array{identifier:string,display_name:string,framework:string,license?:string,citizenid?:string}>
     */
    public function listAll(\PDO $pdo, string $framework, array $config = []): array
    {
        $framework = FrameworkResolver::normalize($framework);

        if ($framework === 'esx') {
            return $this->listEsxUsers($pdo, $config);
        }

        if ($framework === 'qb' || $framework === 'qbox') {
            return $this->listQbPlayers($pdo, $framework, $config);
        }

        if ($framework === 'vrp') {
            return $this->listVrpPlayers($pdo, $config);
        }

        return [];
    }

    /**
     * @param array<string, mixed> $config
     * @return array<string, mixed>|null
     */
    public function findProfile(\PDO $pdo, string $framework, string $identifier, array $config = []): ?array
    {
        $framework = FrameworkResolver::normalize($framework);
        if ($framework === 'esx') {
            return $this->findEsxProfile($pdo, $identifier, $config);
        }
        if ($framework === 'qb' || $framework === 'qbox') {
            return $this->findQbProfile($pdo, $identifier, $config, $framework);
        }
        if ($framework === 'vrp') {
            return $this->findVrpProfile($pdo, $identifier, $config);
        }
        return null;
    }

    /**
     * @param array<string, mixed> $config
     * @return array<int, array{identifier:string,display_name:string,framework:string,license?:string}>
     */
    private function listEsxUsers(\PDO $pdo, array $config): array
    {
        $table = $this->resolveTable($pdo, $config, 'users');
        if ($table === null) {
            return [];
        }

        $cols = Schema::columns($pdo, $table);
        $identifierCol = $this->pickColumn($cols, [
            $config['identifier_column'] ?? null,
            'identifier',
            'license',
        ]);
        if ($identifierCol === null) {
            return [];
        }

        $licenseCol = $this->pickColumn($cols, [$config['license_column'] ?? null, 'license']);
        $firstnameCol = $this->pickColumn($cols, [$config['firstname_column'] ?? null, 'firstname']);
        $lastnameCol = $this->pickColumn($cols, [$config['lastname_column'] ?? null, 'lastname']);
        $nameCol = $this->pickColumn($cols, [$config['name_column'] ?? null, 'name']);
        $lastSeenCol = $this->pickColumn($cols, [$config['last_seen_column'] ?? null, 'last_seen']);

        $select = array_values(array_unique(array_filter([
            $identifierCol,
            $licenseCol,
            $firstnameCol,
            $lastnameCol,
            $nameCol,
            $lastSeenCol,
        ], static fn (?string $value): bool => $value !== null)));

        if (count($select) === 0) {
            return [];
        }

        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table);
        $rows = $pdo->query($sql)->fetchAll();

        $out = [];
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

            $first = $firstnameCol !== null ? $this->stringFromRow($row, $firstnameCol) : '';
            $last = $lastnameCol !== null ? $this->stringFromRow($row, $lastnameCol) : '';
            $name = $nameCol !== null ? $this->stringFromRow($row, $nameCol) : '';

            $display = trim($first . ' ' . $last);
            if ($display === '') {
                $display = $name !== '' ? $name : $identifier;
            }

            $entry = [
                'identifier' => $identifier,
                'display_name' => $display,
                'framework' => 'esx',
            ];
            if ($license !== '') {
                $entry['license'] = $license;
            }
            if ($lastSeenCol !== null) {
                $lastSeen = $this->stringFromRow($row, $lastSeenCol);
                if ($lastSeen !== '') {
                    $entry['last_seen'] = $lastSeen;
                }
            }
            $out[] = $entry;
        }

        return $out;
    }

    /**
     * @param array<string, mixed> $config
     * @return array<int, array{identifier:string,display_name:string,framework:string,license?:string,citizenid?:string}>
     */
    private function listQbPlayers(\PDO $pdo, string $framework, array $config): array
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
        $charinfoCol = $this->pickColumn($cols, [$config['charinfo_column'] ?? null, 'charinfo']);
        $nameCol = $this->pickColumn($cols, [$config['name_column'] ?? null, 'name']);
        $firstnameCol = $this->pickColumn($cols, [$config['firstname_column'] ?? null, 'firstname']);
        $lastnameCol = $this->pickColumn($cols, [$config['lastname_column'] ?? null, 'lastname']);
        $lastSeenCol = $this->pickColumn($cols, [$config['last_seen_column'] ?? null, 'last_seen']);

        $select = array_values(array_unique(array_filter([
            $licenseCol,
            $citizenIdCol,
            $identifierCol,
            $charinfoCol,
            $nameCol,
            $firstnameCol,
            $lastnameCol,
            $lastSeenCol,
        ], static fn (?string $value): bool => $value !== null)));

        if (count($select) === 0) {
            return [];
        }

        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table);
        $rows = $pdo->query($sql)->fetchAll();

        $out = [];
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

            $name = $nameCol !== null ? $this->stringFromRow($row, $nameCol) : '';

            if ($name === '' && $firstnameCol !== null && $lastnameCol !== null) {
                $first = $this->stringFromRow($row, $firstnameCol);
                $last = $this->stringFromRow($row, $lastnameCol);
                $combo = trim($first . ' ' . $last);
                if ($combo !== '') {
                    $name = $combo;
                }
            }

            if ($name === '' && $charinfoCol !== null) {
                $decoded = json_decode((string)($row[$charinfoCol] ?? ''), true);
                if (is_array($decoded)) {
                    $first = isset($decoded['firstname']) && is_string($decoded['firstname']) ? trim($decoded['firstname']) : '';
                    $last = isset($decoded['lastname']) && is_string($decoded['lastname']) ? trim($decoded['lastname']) : '';
                    $combo = trim($first . ' ' . $last);
                    if ($combo !== '') {
                        $name = $combo;
                    }
                }
            }

            if ($name === '') {
                $name = $identifier;
            }

            $entry = [
                'identifier' => $identifier,
                'display_name' => $name,
                'framework' => $framework,
            ];
            $entry['license'] = $license !== '' ? $license : $identifier;
            if ($citizenId !== '') {
                $entry['citizenid'] = $citizenId;
            }
            if ($lastSeenCol !== null) {
                $lastSeen = $this->stringFromRow($row, $lastSeenCol);
                if ($lastSeen !== '') {
                    $entry['last_seen'] = $lastSeen;
                }
            }
            $out[] = $entry;
        }

        return $out;
    }

    /**
     * @param array<string, mixed> $config
     * @return array<int, array{identifier:string,display_name:string,framework:string,license?:string,citizenid?:string}>
     */
    private function listVrpPlayers(\PDO $pdo, array $config): array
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
        $firstnameCol = $this->pickColumn($cols, [$config['firstname_column'] ?? null, 'firstname']);
        $lastnameCol = $this->pickColumn($cols, [$config['lastname_column'] ?? null, 'lastname']);
        $nameCol = $this->pickColumn($cols, [$config['name_column'] ?? null, 'name']);
        $lastSeenCol = $this->pickColumn($cols, [$config['last_seen_column'] ?? null, 'last_seen']);

        $select = array_values(array_unique(array_filter([
            $idCol,
            $licenseCol,
            $firstnameCol,
            $lastnameCol,
            $nameCol,
            $lastSeenCol,
        ], static fn (?string $value): bool => $value !== null)));
        if (count($select) === 0) {
            return [];
        }

        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table);
        $rows = $pdo->query($sql)->fetchAll();

        $out = [];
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
            $entry = [
                'identifier' => $userId,
                'display_name' => $display,
                'framework' => 'vrp',
                'license' => $license,
                'citizenid' => $userId,
            ];
            if ($lastSeenCol !== null) {
                $lastSeen = $this->stringFromRow($row, $lastSeenCol);
                if ($lastSeen !== '') {
                    $entry['last_seen'] = $lastSeen;
                }
            }
            $out[] = $entry;
        }

        return $out;
    }

    /**
     * @param array<string, mixed> $config
     * @return array<string, mixed>|null
     */
    private function findEsxProfile(\PDO $pdo, string $identifier, array $config): ?array
    {
        $table = $this->resolveTable($pdo, $config, 'users');
        if ($table === null) {
            return null;
        }

        $cols = Schema::columns($pdo, $table);
        $identifierCol = $this->pickColumn($cols, [
            $config['identifier_column'] ?? null,
            'identifier',
            'license',
        ]);
        if ($identifierCol === null) {
            return null;
        }

        $licenseCol = $this->pickColumn($cols, [$config['license_column'] ?? null, 'license']);
        $firstnameCol = $this->pickColumn($cols, [$config['firstname_column'] ?? null, 'firstname']);
        $lastnameCol = $this->pickColumn($cols, [$config['lastname_column'] ?? null, 'lastname']);
        $nameCol = $this->pickColumn($cols, [$config['name_column'] ?? null, 'name']);
        $jobCol = $this->pickColumn($cols, [$config['job_column'] ?? null, 'job']);
        $jobGradeCol = $this->pickColumn($cols, [$config['job_grade_column'] ?? null, 'job_grade']);
        $gangCol = $this->pickColumn($cols, [$config['gang_column'] ?? null, 'gang', 'job2']);
        $gangGradeCol = $this->pickColumn($cols, [$config['gang_grade_column'] ?? null, 'gang_grade', 'job2_grade']);
        $accountsCol = $this->pickColumn($cols, [$config['accounts_column'] ?? null, 'accounts']);
        $moneyCol = $this->pickColumn($cols, [$config['money_column'] ?? null, 'money', 'cash']);
        $bankCol = $this->pickColumn($cols, [$config['bank_column'] ?? null, 'bank']);
        $blackMoneyCol = $this->pickColumn($cols, [$config['black_money_column'] ?? null, 'black_money']);
        $lastSeenCol = $this->pickColumn($cols, [$config['last_seen_column'] ?? null, 'last_seen']);

        $select = array_values(array_unique(array_filter([
            $identifierCol,
            $licenseCol,
            $firstnameCol,
            $lastnameCol,
            $nameCol,
            $jobCol,
            $jobGradeCol,
            $gangCol,
            $gangGradeCol,
            $accountsCol,
            $moneyCol,
            $bankCol,
            $blackMoneyCol,
            $lastSeenCol,
        ], static fn (?string $value): bool => $value !== null)));

        if (count($select) === 0) {
            return null;
        }

        $conditions = [];
        $params = [];
        $matchCols = array_values(array_unique(array_filter([
            $identifierCol,
            $licenseCol,
        ], static fn (?string $value): bool => $value !== null)));

        foreach ($matchCols as $index => $col) {
            $param = ':val' . $index;
            $conditions[] = SqlIdentifier::quote($col) . ' = ' . $param;
            $params[$param] = $identifier;
        }

        if (count($conditions) === 0) {
            return null;
        }

        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table) .
            ' WHERE ' . implode(' OR ', $conditions) . ' LIMIT 1';
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $row = $stmt->fetch();

        if (!is_array($row)) {
            return null;
        }

        $license = $licenseCol !== null ? $this->stringFromRow($row, $licenseCol) : '';
        $id = $this->stringFromRow($row, $identifierCol);
        if ($id === '') {
            return null;
        }
        if ($license === '') {
            $license = $id;
        }

        $first = $firstnameCol !== null ? $this->stringFromRow($row, $firstnameCol) : '';
        $last = $lastnameCol !== null ? $this->stringFromRow($row, $lastnameCol) : '';
        $name = $nameCol !== null ? $this->stringFromRow($row, $nameCol) : '';
        $display = trim($first . ' ' . $last);
        if ($display === '') {
            $display = $name !== '' ? $name : $id;
        }

        $job = $jobCol !== null ? $this->stringFromRow($row, $jobCol) : '';
        $grade = null;
        if ($jobGradeCol !== null) {
            $gradeValue = $row[$jobGradeCol] ?? null;
            if (is_numeric($gradeValue)) {
                $grade = (int)$gradeValue;
            }
        }

        $gang = $gangCol !== null ? $this->stringFromRow($row, $gangCol) : '';
        $gangGrade = null;
        if ($gangGradeCol !== null) {
            $gangGradeValue = $row[$gangGradeCol] ?? null;
            if (is_numeric($gangGradeValue)) {
                $gangGrade = (int)$gangGradeValue;
            }
        }

        $money = [];
        if ($accountsCol !== null && isset($row[$accountsCol]) && is_string($row[$accountsCol])) {
            $decoded = json_decode($row[$accountsCol], true);
            if (is_array($decoded)) {
                $isList = array_keys($decoded) === array_keys(array_values($decoded));
                if ($isList) {
                    foreach ($decoded as $entry) {
                        if (!is_array($entry)) {
                            continue;
                        }
                        $accountName = '';
                        if (isset($entry['name']) && is_string($entry['name'])) {
                            $accountName = strtolower(trim($entry['name']));
                        } elseif (isset($entry['account']) && is_string($entry['account'])) {
                            $accountName = strtolower(trim($entry['account']));
                        }
                        if ($accountName === '' || !isset($entry['money']) || !is_numeric($entry['money'])) {
                            continue;
                        }
                        $key = $accountName === 'money' ? 'cash' : $accountName;
                        $money[$key] = (float)$entry['money'];
                    }
                } else {
                    foreach ($decoded as $key => $value) {
                        if (!is_string($key) || !is_numeric($value)) {
                            continue;
                        }
                        $money[$key] = (float)$value;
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
        if ($blackMoneyCol !== null && isset($row[$blackMoneyCol]) && is_numeric($row[$blackMoneyCol])) {
            $money['black_money'] = (float)$row[$blackMoneyCol];
        }

        if (count($money) === 0) {
            $money = null;
        }

        $profile = [
            'identifier' => $id,
            'license' => $license,
            'citizenid' => null,
            'display_name' => $display,
            'job' => $job !== '' ? $job : null,
            'grade' => $grade,
            'gang' => $gang !== '' ? $gang : null,
            'gang_grade' => $gangGrade,
            'money' => $money,
            'framework' => 'esx',
        ];
        if ($lastSeenCol !== null) {
            $lastSeen = $this->stringFromRow($row, $lastSeenCol);
            if ($lastSeen !== '') {
                $profile['last_seen'] = $lastSeen;
            }
        }

        return $profile;
    }

    /**
     * @param array<string, mixed> $config
     * @return array<string, mixed>|null
     */
    private function findQbProfile(\PDO $pdo, string $identifier, array $config, string $framework): ?array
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
        $nameCol = $this->pickColumn($cols, [$config['name_column'] ?? null, 'name']);
        $charinfoCol = $this->pickColumn($cols, [$config['charinfo_column'] ?? null, 'charinfo']);
        $firstnameCol = $this->pickColumn($cols, [$config['firstname_column'] ?? null, 'firstname']);
        $lastnameCol = $this->pickColumn($cols, [$config['lastname_column'] ?? null, 'lastname']);
        $jobCol = $this->pickColumn($cols, [$config['job_column'] ?? null, 'job']);
        $jobGradeCol = $this->pickColumn($cols, [$config['job_grade_column'] ?? null, 'job_grade']);
        $gangCol = $this->pickColumn($cols, [$config['gang_column'] ?? null, 'gang']);
        $moneyCol = $this->pickColumn($cols, [$config['money_column'] ?? null, 'money']);
        $lastSeenCol = $this->pickColumn($cols, [$config['last_seen_column'] ?? null, 'last_seen']);

        $select = array_values(array_unique(array_filter([
            $licenseCol,
            $citizenIdCol,
            $identifierCol,
            $nameCol,
            $charinfoCol,
            $firstnameCol,
            $lastnameCol,
            $jobCol,
            $jobGradeCol,
            $gangCol,
            $moneyCol,
            $lastSeenCol,
        ], static fn (?string $value): bool => $value !== null)));

        if (count($select) === 0) {
            return null;
        }

        $matchCols = array_values(array_unique(array_filter([
            $licenseCol,
            $citizenIdCol,
            $identifierCol,
        ], static fn (?string $value): bool => $value !== null)));
        if (count($matchCols) === 0) {
            return null;
        }

        $conditions = [];
        $params = [];
        foreach ($matchCols as $index => $col) {
            $param = ':val' . $index;
            $conditions[] = SqlIdentifier::quote($col) . ' = ' . $param;
            $params[$param] = $identifier;
        }

        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table) .
            ' WHERE ' . implode(' OR ', $conditions) . ' LIMIT 1';
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $row = $stmt->fetch();

        if (!is_array($row)) {
            return null;
        }

        $license = $licenseCol !== null ? $this->stringFromRow($row, $licenseCol) : '';
        $citizenId = $citizenIdCol !== null ? $this->stringFromRow($row, $citizenIdCol) : '';
        $id = $identifierCol !== null ? $this->stringFromRow($row, $identifierCol) : '';
        if ($id === '') {
            $id = $license !== '' ? $license : ($citizenId !== '' ? $citizenId : '');
        }
        if ($id === '') {
            return null;
        }

        $name = $nameCol !== null ? $this->stringFromRow($row, $nameCol) : '';
        if ($name === '' && $firstnameCol !== null && $lastnameCol !== null) {
            $first = $this->stringFromRow($row, $firstnameCol);
            $last = $this->stringFromRow($row, $lastnameCol);
            $combo = trim($first . ' ' . $last);
            if ($combo !== '') {
                $name = $combo;
            }
        }
        if ($name === '' && $charinfoCol !== null) {
            $decoded = json_decode((string)($row[$charinfoCol] ?? ''), true);
            if (is_array($decoded)) {
                $first = isset($decoded['firstname']) && is_string($decoded['firstname']) ? trim($decoded['firstname']) : '';
                $last = isset($decoded['lastname']) && is_string($decoded['lastname']) ? trim($decoded['lastname']) : '';
                $combo = trim($first . ' ' . $last);
                if ($combo !== '') {
                    $name = $combo;
                }
            }
        }
        if ($name === '') {
            $name = $id;
        }

        $job = null;
        $grade = null;
        if ($jobCol !== null) {
            $jobValue = $row[$jobCol] ?? null;
            if (is_string($jobValue) && $jobValue !== '') {
                $decoded = json_decode($jobValue, true);
                if (is_array($decoded)) {
                    $jobName = isset($decoded['name']) && is_string($decoded['name']) ? trim($decoded['name']) : '';
                    if ($jobName !== '') {
                        $job = $jobName;
                    }
                    if (isset($decoded['grade']) && is_array($decoded['grade'])) {
                        $level = $decoded['grade']['level'] ?? null;
                        if (is_numeric($level)) {
                            $grade = (int)$level;
                        }
                    } elseif (isset($decoded['grade']) && is_numeric($decoded['grade'])) {
                        $grade = (int)$decoded['grade'];
                    }
                } else {
                    $job = trim($jobValue);
                }
            }
        }
        if ($grade === null && $jobGradeCol !== null) {
            $gradeValue = $row[$jobGradeCol] ?? null;
            if (is_numeric($gradeValue)) {
                $grade = (int)$gradeValue;
            }
        }

        $gangName = null;
        $gangGrade = null;
        if ($gangCol !== null) {
            $gangValue = $row[$gangCol] ?? null;
            if (is_string($gangValue) && $gangValue !== '') {
                $decoded = json_decode($gangValue, true);
                if (is_array($decoded)) {
                    $gangName = isset($decoded['name']) && is_string($decoded['name']) ? trim($decoded['name']) : null;
                    if ($gangName === null || $gangName === '') {
                        $gangName = isset($decoded['gang']) && is_string($decoded['gang']) ? trim($decoded['gang']) : null;
                    }
                    if (isset($decoded['grade']) && is_array($decoded['grade'])) {
                        $level = $decoded['grade']['level'] ?? null;
                        if (is_numeric($level)) {
                            $gangGrade = (int)$level;
                        }
                    } elseif (isset($decoded['grade']) && is_numeric($decoded['grade'])) {
                        $gangGrade = (int)$decoded['grade'];
                    }
                } else {
                    $gangName = trim($gangValue);
                }
            }
        }

        $money = null;
        if ($moneyCol !== null) {
            $moneyValue = $row[$moneyCol] ?? null;
            $decoded = null;
            if (is_string($moneyValue) && trim($moneyValue) !== '') {
                $decoded = json_decode($moneyValue, true);
            } elseif (is_array($moneyValue)) {
                $decoded = $moneyValue;
            }
            if (is_array($decoded)) {
                $money = [];
                foreach ($decoded as $key => $value) {
                    if (!is_string($key) || !is_numeric($value)) {
                        continue;
                    }
                    $money[$key] = (float)$value;
                }
            }
        }

        $profile = [
            'identifier' => $id,
            'license' => $license !== '' ? $license : $id,
            'citizenid' => $citizenId !== '' ? $citizenId : null,
            'display_name' => $name,
            'job' => $job,
            'grade' => $grade,
            'gang' => $gangName !== '' ? $gangName : null,
            'gang_grade' => $gangGrade,
            'money' => $money,
            'framework' => $framework,
        ];
        if ($lastSeenCol !== null) {
            $lastSeen = $this->stringFromRow($row, $lastSeenCol);
            if ($lastSeen !== '') {
                $profile['last_seen'] = $lastSeen;
            }
        }

        return $profile;
    }

    /**
     * @param array<string, mixed> $config
     * @return array<string, mixed>|null
     */
    private function findVrpProfile(\PDO $pdo, string $identifier, array $config): ?array
    {
        $table = $this->resolveTable($pdo, $config, 'vrp_users');
        if ($table === null) {
            return null;
        }

        $cols = Schema::columns($pdo, $table);
        $idCol = $this->pickColumn($cols, [$config['identifier_column'] ?? null, 'id']);
        if ($idCol === null) {
            return null;
        }

        $licenseCol = $this->pickColumn($cols, [$config['license_column'] ?? null, 'license', 'identifier']);
        $firstnameCol = $this->pickColumn($cols, [$config['firstname_column'] ?? null, 'firstname']);
        $lastnameCol = $this->pickColumn($cols, [$config['lastname_column'] ?? null, 'lastname']);
        $nameCol = $this->pickColumn($cols, [$config['name_column'] ?? null, 'name']);
        $jobCol = $this->pickColumn($cols, [$config['job_column'] ?? null, 'job']);
        $moneyCol = $this->pickColumn($cols, [$config['money_column'] ?? null, 'money', 'cash', 'wallet']);
        $bankCol = $this->pickColumn($cols, [$config['bank_column'] ?? null, 'bank', 'bank_money']);
        $blackCol = $this->pickColumn($cols, [$config['black_money_column'] ?? null, 'dirty_money', 'black_money']);
        $lastSeenCol = $this->pickColumn($cols, [$config['last_seen_column'] ?? null, 'last_seen']);

        $select = array_values(array_unique(array_filter([
            $idCol,
            $licenseCol,
            $firstnameCol,
            $lastnameCol,
            $nameCol,
            $jobCol,
            $moneyCol,
            $bankCol,
            $blackCol,
            $lastSeenCol,
        ], static fn (?string $value): bool => $value !== null)));
        if (count($select) === 0) {
            return null;
        }

        $matchCols = array_values(array_unique(array_filter([$idCol, $licenseCol], static fn (?string $value): bool => $value !== null)));
        $conditions = [];
        $params = [];
        foreach ($matchCols as $index => $col) {
            $param = ':val' . $index;
            $conditions[] = SqlIdentifier::quote($col) . ' = ' . $param;
            $params[$param] = $identifier;
        }
        if (count($conditions) === 0) {
            return null;
        }

        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table) .
            ' WHERE ' . implode(' OR ', $conditions) . ' LIMIT 1';
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $row = $stmt->fetch();

        if (!is_array($row)) {
            return null;
        }

        $userId = $this->stringFromRow($row, $idCol);
        if ($userId === '') {
            return null;
        }

        $license = $licenseCol !== null ? $this->stringFromRow($row, $licenseCol) : '';
        if ($license === '') {
            $license = $userId;
        }

        $money = $this->decodeVrpMoney($row, $moneyCol, $bankCol, $blackCol);
        $profile = [
            'identifier' => $userId,
            'license' => $license,
            'citizenid' => $userId,
            'display_name' => $this->resolveDisplayName($row, $nameCol, $firstnameCol, $lastnameCol, null, $userId),
            'job' => $jobCol !== null ? ($this->stringFromRow($row, $jobCol) !== '' ? $this->stringFromRow($row, $jobCol) : null) : null,
            'grade' => null,
            'gang' => null,
            'gang_grade' => null,
            'money' => count($money) > 0 ? $money : null,
            'framework' => 'vrp',
        ];
        if ($lastSeenCol !== null) {
            $lastSeen = $this->stringFromRow($row, $lastSeenCol);
            if ($lastSeen !== '') {
                $profile['last_seen'] = $lastSeen;
            }
        }

        return $profile;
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
    private function decodeVrpMoney(array $row, ?string $moneyCol, ?string $bankCol, ?string $blackCol): array
    {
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
        return $money;
    }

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


