<?php
declare(strict_types=1);

namespace Peleg\Http;

final class Router
{
    /**
     * @var array<string, array<int, array{regex:string, params:array<int, string>, handler:callable}>>
     */
    private array $routes = [];

    /**
     * @var callable|null
     */
    private $fallbackHandler;

    /**
     * @param callable(Request, array<string, string>):Response $handler
     */
    public function get(string $pattern, callable $handler): void
    {
        $this->add('GET', $pattern, $handler);
    }

    /**
     * @param callable(Request, array<string, string>):Response $handler
     */
    public function post(string $pattern, callable $handler): void
    {
        $this->add('POST', $pattern, $handler);
    }

    /**
     * @param callable(Request, array<string, string>):Response $handler
     */
    public function put(string $pattern, callable $handler): void
    {
        $this->add('PUT', $pattern, $handler);
    }

    /**
     * @param callable(Request, array<string, string>):Response $handler
     */
    public function delete(string $pattern, callable $handler): void
    {
        $this->add('DELETE', $pattern, $handler);
    }

    /**
     * @param callable(Request):Response $handler
     */
    public function fallback(callable $handler): void
    {
        $this->fallbackHandler = $handler;
    }

    public function dispatch(Request $request): Response
    {
        $method = $request->method();
        $path = $request->path();

        foreach ($this->routes[$method] ?? [] as $route) {
            if (preg_match($route['regex'], $path, $matches) !== 1) {
                continue;
            }

            $params = [];
            foreach ($route['params'] as $name) {
                if (isset($matches[$name]) && is_string($matches[$name])) {
                    $params[$name] = rawurldecode($matches[$name]);
                }
            }

            $handler = $route['handler'];
            return $handler($request, $params);
        }

        if (is_callable($this->fallbackHandler)) {
            $handler = $this->fallbackHandler;
            return $handler($request);
        }

        return Response::json([
            'ok' => false,
            'error' => 'not_found',
        ], 404);
    }

    /**
     * @param callable(Request, array<string, string>):Response $handler
     */
    private function add(string $method, string $pattern, callable $handler): void
    {
        [$regex, $params] = $this->compilePattern($pattern);
        $this->routes[strtoupper($method)][] = [
            'regex' => $regex,
            'params' => $params,
            'handler' => $handler,
        ];
    }

    /**
     * @return array{0:string, 1:array<int, string>}
     */
    private function compilePattern(string $pattern): array
    {
        $pattern = '/' . ltrim($pattern, '/');
        $pattern = rtrim($pattern, '/');
        $pattern = $pattern === '' ? '/' : $pattern;

        $segments = $pattern === '/' ? [] : explode('/', ltrim($pattern, '/'));
        $params = [];

        $regexParts = [];
        foreach ($segments as $segment) {
            if (preg_match('/^\{([a-zA-Z_][a-zA-Z0-9_]*)\}$/', $segment, $m) === 1) {
                $params[] = $m[1];
                $regexParts[] = '(?P<' . $m[1] . '>[^\/]+)';
                continue;
            }

            $regexParts[] = preg_quote($segment, '/');
        }

        $regex = '/^';
        $regex .= $pattern === '/' ? '\/' : '\/' . implode('\/', $regexParts);
        $regex .= '$/u';

        return [$regex, $params];
    }
}


