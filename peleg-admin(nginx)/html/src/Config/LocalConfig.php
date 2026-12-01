<?php
declare(strict_types=1);

namespace Peleg\Config;

final class LocalConfig
{
    public const FILE_RELATIVE_PATH = 'storage/config.php';
    public const SAMPLE_FILE_RELATIVE_PATH = 'storage/config.sample.php';

    /**
     * @return array<string, mixed>
     */
    public static function load(string $rootPath): array
    {
        $path = rtrim($rootPath, DIRECTORY_SEPARATOR) . DIRECTORY_SEPARATOR . self::FILE_RELATIVE_PATH;
        if (!is_file($path)) {
            return [];
        }

        $value = require $path;
        return is_array($value) ? $value : [];
    }

    /**
     * @param array<string, mixed> $config
     */
    public static function save(string $rootPath, array $config): void
    {
        $path = rtrim($rootPath, DIRECTORY_SEPARATOR) . DIRECTORY_SEPARATOR . self::FILE_RELATIVE_PATH;
        $dir = dirname($path);
        if (!is_dir($dir)) {
            mkdir($dir, 0777, true);
        }

        $php = '<?php' . PHP_EOL;
        $php .= 'declare(strict_types=1);' . PHP_EOL . PHP_EOL;
        $php .= 'return ' . var_export($config, true) . ';' . PHP_EOL;

        $tmp = $path . '.tmp';
        file_put_contents($tmp, $php);
        rename($tmp, $path);
    }
}


