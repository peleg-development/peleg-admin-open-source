<?php
declare(strict_types=1);

namespace Peleg\Framework;

final class FrameworkResolver
{
    public static function normalize(string $name): string
    {
        $name = strtolower(trim($name));
        if ($name === 'qbcore' || $name === 'qb-core' || $name === 'qb') {
            return 'qb';
        }
        if ($name === 'qbox') {
            return 'qbox';
        }
        if ($name === 'esx') {
            return 'esx';
        }
        if ($name === 'vrp') {
            return 'vrp';
        }
        return $name;
    }
}



