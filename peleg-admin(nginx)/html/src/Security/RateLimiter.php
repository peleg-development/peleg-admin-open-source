<?php
declare(strict_types=1);

namespace Peleg\Security;

final class RateLimiter
{
    public static function allow(\PDO $pdo, string $key, int $limit, int $windowSeconds): bool
    {
        if ($limit <= 0 || $windowSeconds <= 0) {
            return true;
        }

        $now = time();
        $windowStart = (int)(floor($now / $windowSeconds) * $windowSeconds);
        $keyHash = hash('sha256', $key);

        $stmt = $pdo->prepare(
            'INSERT INTO peleg_rate_limits (key_hash, window_start, count) VALUES (:h, :ws, 1) ' .
            'ON DUPLICATE KEY UPDATE count = LEAST(count + 1, 4294967295)'
        );
        $stmt->execute([
            ':h' => $keyHash,
            ':ws' => $windowStart,
        ]);

        $stmt = $pdo->prepare('SELECT count FROM peleg_rate_limits WHERE key_hash = :h AND window_start = :ws LIMIT 1');
        $stmt->execute([
            ':h' => $keyHash,
            ':ws' => $windowStart,
        ]);
        $count = $stmt->fetchColumn();
        $count = is_string($count) || is_int($count) ? (int)$count : 0;

        if (random_int(1, 100) === 1) {
            $cleanup = $pdo->prepare('DELETE FROM peleg_rate_limits WHERE window_start < :cutoff LIMIT 1000');
            $cleanup->execute([':cutoff' => $now - 86400]);
        }

        return $count <= $limit;
    }
}


