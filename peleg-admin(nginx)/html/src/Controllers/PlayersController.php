<?php
declare(strict_types=1);

namespace Peleg\Controllers;

use Peleg\App;
use Peleg\Auth\AuthSession;
use Peleg\Auth\Authorization;
use Peleg\Config\DbConfigRepository;
use Peleg\Framework\FrameworkResolver;
use Peleg\Framework\PlayerDataRepository;
use Peleg\Framework\PlayersRepository;
use Peleg\Http\Request;
use Peleg\Http\Response;
use Peleg\Logs\AuditLogger;

final class PlayersController
{
    private App $app;
    private PlayersRepository $players;
    private PlayerDataRepository $playerData;
    private AuditLogger $audit;
    private DbConfigRepository $configs;

    public function __construct(App $app)
    {
        $this->app = $app;
        $this->players = new PlayersRepository();
        $this->playerData = new PlayerDataRepository();
        $this->audit = new AuditLogger();
        $this->configs = new DbConfigRepository();
    }

    /**
     * @param array<string, string> $params
     */
    public function listAll(Request $request, array $params): Response
    {
        if (!AuthSession::isLoggedIn()) {
            return Response::json([
                'ok' => false,
                'error' => 'unauthenticated',
            ], 401);
        }

        if (!Authorization::can('players.list') && !Authorization::can('players.view')) {
            return Response::json([
                'ok' => false,
                'error' => 'forbidden',
            ], 403);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json([
                'ok' => false,
                'error' => 'db_not_configured',
            ], 500);
        }

        $cfg = $this->configs->get($pdo, $this->app->serverId());
        $framework = $this->app->frameworkName();
        if (isset($cfg['framework']) && is_array($cfg['framework']) && isset($cfg['framework']['name']) && is_string($cfg['framework']['name'])) {
            $framework = trim((string)$cfg['framework']['name']);
        }
        $framework = FrameworkResolver::normalize($framework);
        $playersCfg = isset($cfg['players']) && is_array($cfg['players']) ? $cfg['players'] : [];
        $items = $this->players->listAll($pdo, $framework, $playersCfg);
        $pelegCfg = isset($cfg['peleg']) && is_array($cfg['peleg']) ? $cfg['peleg'] : [];
        $presence = $this->playerData->listPresence($pdo, $pelegCfg);
        $vrpPresence = $framework === 'vrp' ? $this->buildVrpPresenceIndex($presence) : [];
        foreach ($items as &$item) {
            $license = isset($item['license']) && is_string($item['license']) ? $item['license'] : '';
            if ($license === '' && isset($item['identifier']) && is_string($item['identifier'])) {
                $license = $item['identifier'];
            }
            if (isset($item['citizenid']) && is_string($item['citizenid']) && trim($item['citizenid']) !== '') {
                $item['identifier'] = trim($item['citizenid']);
            }
            $summary = $license !== '' && isset($presence[$license]) && is_array($presence[$license]) ? $presence[$license] : null;
            if ($summary === null && $framework === 'vrp') {
                $vrpKey = '';
                if (isset($item['citizenid']) && is_string($item['citizenid'])) {
                    $vrpKey = trim($item['citizenid']);
                }
                if ($vrpKey === '' && isset($item['identifier']) && is_string($item['identifier'])) {
                    $vrpKey = trim($item['identifier']);
                }
                if ($vrpKey !== '' && isset($vrpPresence[$vrpKey]) && is_array($vrpPresence[$vrpKey])) {
                    $summary = $vrpPresence[$vrpKey];
                    if (isset($summary['license']) && is_string($summary['license']) && trim($summary['license']) !== '') {
                        $license = trim($summary['license']);
                        $item['license'] = $license;
                    }
                }
            }
            if ($summary !== null) {
                if (isset($summary['identifiers']) && is_array($summary['identifiers'])) {
                    $item['identifiers'] = $summary['identifiers'];
                } else {
                    $item['identifiers'] = null;
                }
                if (isset($summary['last_seen']) && is_string($summary['last_seen']) && trim($summary['last_seen']) !== '') {
                    $item['last_seen'] = trim($summary['last_seen']);
                }
            } else {
                $item['identifiers'] = null;
            }
        }
        unset($item);

        try {
            $this->audit->log(
                $pdo,
                $this->app->serverId(),
                AuthSession::adminId(),
                'players.list',
                null,
                null,
                $request->ip(),
                ['count' => count($items), 'framework' => $framework]
            );
        } catch (\Throwable $e) {
        }

        return Response::json([
            'ok' => true,
            'framework' => $framework,
            'items' => $items,
        ]);
    }

    /**
     * @param array<string, array<string, mixed>> $presence
     * @return array<string, array<string, mixed>>
     */
    private function buildVrpPresenceIndex(array $presence): array
    {
        $index = [];
        foreach ($presence as $license => $summary) {
            if (!is_string($license) || !is_array($summary)) {
                continue;
            }
            if (!isset($summary['vrp_user_id']) || !is_string($summary['vrp_user_id'])) {
                continue;
            }
            $userId = trim($summary['vrp_user_id']);
            if ($userId === '' || isset($index[$userId])) {
                continue;
            }
            $summary['license'] = $license;
            $index[$userId] = $summary;
        }
        return $index;
    }
}


