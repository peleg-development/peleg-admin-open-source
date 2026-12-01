<?php
declare(strict_types=1);

namespace Peleg\Support;

final class SqlIdentifier
{
    public static function isValid(string $value): bool
    {
        return preg_match('/^[a-zA-Z0-9_]+$/', $value) === 1;
    }

    public static function normalize(string $value): string
    {
        return strtolower(trim($value));
    }

    public static function quote(string $value): string
    {
        return '`' . str_replace('`', '``', $value) . '`';
    }
}



