<?php
declare(strict_types=1);

namespace Peleg\Http;

final class Request
{
    public const MAX_BODY_BYTES = 262144;

    private string $method;
    private string $path;
    private string $rawPath;
    private string $basePath;
    private array $query;
    private array $headers;
    private string $body;
    private string $ip;

    /**
     * @param array<string, string> $headers
     * @param array<string, string|array<int, string>> $query
     */
    private function __construct(
        string $method,
        string $path,
        string $rawPath,
        string $basePath,
        array $query,
        array $headers,
        string $body,
        string $ip
    ) {
        $this->method = strtoupper($method);
        $this->path = $path;
        $this->rawPath = $rawPath;
        $this->basePath = $basePath;
        $this->query = $query;
        $this->headers = $headers;
        $this->body = $body;
        $this->ip = $ip;
    }

    public static function fromGlobals(string $basePath): self
    {
        $rawPath = (string)parse_url((string)($_SERVER['REQUEST_URI'] ?? '/'), PHP_URL_PATH);
        $method = (string)($_SERVER['REQUEST_METHOD'] ?? 'GET');
        $path = self::stripBasePath($rawPath, $basePath);
        $query = $_GET ?? [];
        $headers = self::readHeaders();
        $body = (string)file_get_contents('php://input', false, null, 0, self::MAX_BODY_BYTES + 1);
        $ip = (string)($_SERVER['REMOTE_ADDR'] ?? '');

        return new self($method, $path, $rawPath, $basePath, $query, $headers, $body, $ip);
    }

    public function method(): string
    {
        return $this->method;
    }

    public function path(): string
    {
        return $this->path;
    }

    public function rawPath(): string
    {
        return $this->rawPath;
    }

    public function basePath(): string
    {
        return $this->basePath;
    }

    /**
     * @return array<string, string|array<int, string>>
     */
    public function query(): array
    {
        return $this->query;
    }

    /**
     * @return array<string, string>
     */
    public function headers(): array
    {
        return $this->headers;
    }

    public function header(string $name): ?string
    {
        $key = strtolower($name);
        return $this->headers[$key] ?? null;
    }

    public function body(): string
    {
        return $this->body;
    }

    public function ip(): string
    {
        return $this->ip;
    }

    /**
     * @return array<string, mixed>|null
     */
    public function json(): ?array
    {
        $contentType = strtolower((string)($this->header('content-type') ?? ''));
        if (!str_contains($contentType, 'application/json')) {
            return null;
        }

        $decoded = json_decode($this->body, true);
        if (!is_array($decoded)) {
            return null;
        }

        return $decoded;
    }

    /**
     * @return array<string, string>
     */
    private static function readHeaders(): array
    {
        $headers = [];
        foreach ($_SERVER as $key => $value) {
            if (!is_string($key) || !is_string($value)) {
                continue;
            }
            if (str_starts_with($key, 'HTTP_')) {
                $name = strtolower(str_replace('_', '-', substr($key, 5)));
                $headers[$name] = $value;
            }
        }

        if (isset($_SERVER['CONTENT_TYPE']) && is_string($_SERVER['CONTENT_TYPE'])) {
            $headers['content-type'] = $_SERVER['CONTENT_TYPE'];
        }

        return $headers;
    }

    private static function stripBasePath(string $rawPath, string $basePath): string
    {
        if ($basePath === '') {
            return self::normalizePath($rawPath);
        }

        if (str_starts_with($rawPath, $basePath . '/')) {
            return self::normalizePath(substr($rawPath, strlen($basePath)));
        }

        if ($rawPath === $basePath) {
            return '/';
        }

        return self::normalizePath($rawPath);
    }

    private static function normalizePath(string $path): string
    {
        $path = '/' . ltrim($path, '/');
        $path = rtrim($path, '/');
        return $path === '' ? '/' : $path;
    }
}


