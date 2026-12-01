<?php
declare(strict_types=1);

namespace Peleg;

use Peleg\Http\Request;
use Peleg\Http\Response;

spl_autoload_register(static function (string $className): void {
    $prefix = 'Peleg\\';
    if (strncmp($className, $prefix, strlen($prefix)) !== 0) {
        return;
    }

    $relative = substr($className, strlen($prefix));
    $relative = str_replace('\\', DIRECTORY_SEPARATOR, $relative);
    $path = __DIR__ . DIRECTORY_SEPARATOR . $relative . '.php';
    if (is_file($path)) {
        require $path;
    }
});

final class Bootstrap
{
    private string $rootPath;
    private string $basePath;

    public function __construct(string $rootPath, string $basePath)
    {
        $this->rootPath = rtrim($rootPath, DIRECTORY_SEPARATOR);
        $this->basePath = $basePath;
    }

    public function init(): void
    {
        $this->initErrorHandling();
        $this->initSessions();
    }

    public function serveSpa(Request $request): Response
    {
        $publicIndex = $this->rootPath . DIRECTORY_SEPARATOR . 'public' . DIRECTORY_SEPARATOR . 'index.html';
        if (!is_file($publicIndex)) {
            return Response::html($this->missingFrontendHtml(), 200, [
                'Content-Type' => 'text/html; charset=utf-8',
            ]);
        }

        $html = (string)file_get_contents($publicIndex);
        $nonce = base64_encode(random_bytes(18));
        $html = $this->injectRuntimeConfig($html, $nonce);

        return Response::html($html, 200, [
            'Content-Type' => 'text/html; charset=utf-8',
            'Cache-Control' => 'no-store',
            'Content-Security-Policy' => "default-src 'self'; script-src 'self' 'nonce-{$nonce}'; "
                . "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; font-src 'self' https://fonts.gstatic.com; "
                . "img-src 'self' data: https:; object-src 'none'; base-uri 'self'; frame-ancestors 'none'; form-action 'self'",
        ]);
    }

    private function initErrorHandling(): void
    {
        ini_set('display_errors', '0');
        error_reporting(E_ALL);

        set_exception_handler(static function (\Throwable $e): void {
            $isApi = str_contains((string)($_SERVER['REQUEST_URI'] ?? ''), '/api/');
            if ($isApi) {
                Response::json([
                    'ok' => false,
                    'error' => 'internal_error',
                ], 500)->send();
                return;
            }

            Response::html('Internal Server Error', 500)->send();
        });
    }

    private function initSessions(): void
    {
        if (session_status() === PHP_SESSION_ACTIVE) {
            return;
        }

        $cookiePath = ($this->basePath === '') ? '/' : ($this->basePath . '/');

        ini_set('session.use_strict_mode', '1');
        ini_set('session.use_only_cookies', '1');
        session_name('peleg_session');
        session_set_cookie_params([
            'lifetime' => 0,
            'path' => $cookiePath,
            'domain' => '',
            'secure' => true,
            'httponly' => true,
            'samesite' => 'Lax',
        ]);
        session_start();
    }

    private function injectRuntimeConfig(string $html, string $nonce): string
    {
        $config = [
            'basePath' => $this->basePath,
            'apiBase' => $this->basePath . '/api',
        ];

        $script = '<base href="' . ($this->basePath ?: '') . '/">'
            . '<script nonce="' . $nonce . '">window.__PELEG__=' . json_encode($config, JSON_HEX_TAG | JSON_HEX_AMP | JSON_HEX_APOS | JSON_HEX_QUOT) . ';</script>';
        if (stripos($html, '<head>') !== false) {
            return str_ireplace('<head>', '<head>' . $script, $html);
        }

        return $script . $html;
    }

    private function missingFrontendHtml(): string
    {
        return '<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Peleg Admin</title></head><body><div style="font-family:system-ui;padding:24px;max-width:720px;margin:0 auto;"><h1>Peleg Admin</h1><p>Frontend not built yet.</p><p>Run <code>cd frontend</code> then <code>npm install</code> and <code>npm run build</code>.</p></div></body></html>';
    }
}


