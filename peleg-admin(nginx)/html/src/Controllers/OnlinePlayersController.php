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
use Peleg\Support\OnlinePlayerMatcher;

final class OnlinePlayersController
{
    private App $app;
    private PlayersRepository $players;
    private PlayerDataRepository $playerData;
    private DbConfigRepository $configs;

    public function __construct(App $app)
    {
        $this->app = $app;
        $this->players = new PlayersRepository();
        $this->playerData = new PlayerDataRepository();
        $this->configs = new DbConfigRepository();
    }

    /**
     * @param array<string, string> $params
     */
    public function listOnline(Request $request, array $params): Response
    {
        if (!AuthSession::isLoggedIn()) {
            return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
        }
        if (!Authorization::can('players.online')) {
            return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $cfg = $this->configs->get($pdo, $this->app->serverId());
        $framework = $this->resolveFramework($cfg);
        $playersCfg = isset($cfg['players']) && is_array($cfg['players']) ? $cfg['players'] : [];
        $pelegCfg = isset($cfg['peleg']) && is_array($cfg['peleg']) ? $cfg['peleg'] : [];

        $players = $this->players->listAll($pdo, $framework, $playersCfg);
        $presence = $this->playerData->listPresence($pdo, $pelegCfg);
        $vrpPresence = $framework === 'vrp' ? $this->buildVrpPresenceIndex($presence) : [];

        $items = [];
        $seen = [];
        foreach ($players as $player) {
            if (!is_array($player)) {
                continue;
            }

            $license = isset($player['license']) && is_string($player['license']) ? trim($player['license']) : '';
            $summary = $license !== '' && isset($presence[$license]) && is_array($presence[$license]) ? $presence[$license] : null;
            if ($summary === null && $framework === 'vrp') {
                $vrpKey = '';
                if (isset($player['citizenid']) && is_string($player['citizenid'])) {
                    $vrpKey = trim($player['citizenid']);
                }
                if ($vrpKey === '' && isset($player['identifier']) && is_string($player['identifier'])) {
                    $vrpKey = trim($player['identifier']);
                }
                if ($vrpKey !== '' && isset($vrpPresence[$vrpKey]) && is_array($vrpPresence[$vrpKey])) {
                    $summary = $vrpPresence[$vrpKey];
                    if (isset($summary['license']) && is_string($summary['license']) && trim($summary['license']) !== '') {
                        $player['license'] = trim($summary['license']);
                    }
                }
            }

            if ($summary !== null && isset($summary['identifiers']) && is_array($summary['identifiers'])) {
                $player['identifiers'] = $summary['identifiers'];
            }

            $normalized = OnlinePlayerMatcher::buildOnlineItem($player, $summary);
            if ($normalized === null) {
                continue;
            }

            $dedupeKey = '';
            if (isset($normalized['license']) && is_string($normalized['license'])) {
                $dedupeKey = trim($normalized['license']);
            }
            if ($dedupeKey === '' && isset($normalized['identifier']) && is_string($normalized['identifier'])) {
                $dedupeKey = trim($normalized['identifier']);
            }
            if ($dedupeKey !== '' && isset($seen[$dedupeKey])) {
                continue;
            }
            if ($dedupeKey !== '') {
                $seen[$dedupeKey] = true;
            }

            $items[] = $normalized;
        }

        return Response::json([
            'ok' => true,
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
}


