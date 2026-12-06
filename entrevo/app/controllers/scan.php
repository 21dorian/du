<?php
declare(strict_types=1);

/** 4.8 : qui contrôle ? Un compte (responsable, gestionnaire, contrôleur) ou un opérateur connecté par code / QR, sans compte. */
function scan_actor(): array
{
    if ($u = user()) {
        if (!in_array($u['role'], ['owner', 'manager', 'scanner', 'superadmin'], true)) json_out(['error' => 'Accès refusé'], 403);
        return ['user' => $u, 'op' => null, 'org' => current_org()];
    }
    $opId = (int)($_SESSION['scan_op'] ?? 0);
    $op = $opId ? one('SELECT * FROM scan_operators WHERE id = ? AND active = 1', [$opId]) : null;
    if (!$op) { unset($_SESSION['scan_op']); json_out(['error' => 'Non connecté', 'auth' => true], 401); }
    return ['user' => null, 'op' => $op, 'org' => one('SELECT * FROM organizers WHERE id = ?', [$op['organizer_id']])];
}

/** Événement accessible par l'acteur (compte ou opérateur limité à son événement). */
function scan_event(string $id): array
{
    $a = scan_actor();
    $org = $a['org'];
    $ev = $org ? one('SELECT * FROM events WHERE id = ? AND organizer_id = ?', [(int)$id, $org['id']]) : null;
    if ($ev && $a['op'] && $a['op']['event_id'] && (int)$a['op']['event_id'] !== (int)$ev['id']) $ev = null;
    if (!$ev) json_out(['error' => 'Événement introuvable ou non autorisé.'], 404);
    if ($org['status'] === 'suspended' && (!$a['user'] || $a['user']['role'] !== 'superadmin')) json_out(['error' => 'Compte organisateur suspendu.'], 403);
    $GLOBALS['scan_actor'] = $a;
    return $ev;
}

function scan_op_id(): ?int { return isset($GLOBALS['scan_actor']['op']['id']) ? (int)$GLOBALS['scan_actor']['op']['id'] : null; }

/** Connexion d'un opérateur par son code (saisi ou lu dans le QR). */
function api_login_code(): never
{
    $b = json_body();
    $fails = $_SESSION['scan_fails'] ?? [0, 0];
    if ($fails[0] >= 8 && time() - $fails[1] < 600) json_out(['error' => 'Trop d\'essais : réessaie dans quelques minutes.'], 429);
    $code = strtoupper(preg_replace('~[^A-Za-z0-9]~', '', (string)($b['code'] ?? '')));
    $op = $code !== '' ? one('SELECT * FROM scan_operators WHERE code = ? AND active = 1', [$code]) : null;
    if (!$op) { $_SESSION['scan_fails'] = [$fails[0] + 1, time()]; json_out(['error' => 'Code opérateur inconnu ou désactivé.'], 422); }
    unset($_SESSION['scan_fails']);
    session_regenerate_id(true);
    $_SESSION['scan_op'] = (int)$op['id'];
    update('scan_operators', ['last_used_at' => now()], 'id = ?', [$op['id']]);
    json_out(['ok' => true, 'csrf' => csrf_token()]);
}

function api_logout_op(): never { unset($_SESSION['scan_op']); json_out(['ok' => true]); }

/** Corps JSON de la requête. */
function json_body(): array
{
    $d = json_decode((string)file_get_contents('php://input'), true);
    return is_array($d) ? $d : [];
}

function app(): string
{
    $u = user();
    return view('scan/app', ['u' => $u, 'org' => $u ? current_org() : null]);
}

function manifest(): never
{
    header('Content-Type: application/manifest+json; charset=utf-8');
    echo json_encode([
        'name' => setting('platform_name') . ' Scan',
        'short_name' => 'Scan',
        'description' => 'Contrôle des billets à l\'entrée',
        'start_url' => url('/scan'),
        'scope' => url('/'),
        'display' => 'standalone',
        'orientation' => 'portrait',
        'background_color' => '#1B1033',
        'theme_color' => '#1B1033',
        'icons' => [
            ['src' => url('assets/img/icon-192.png'), 'sizes' => '192x192', 'type' => 'image/png'],
            ['src' => url('assets/img/icon-512.png'), 'sizes' => '512x512', 'type' => 'image/png'],
            ['src' => url('assets/img/icon.svg'), 'sizes' => 'any', 'type' => 'image/svg+xml'],
        ],
    ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function api_me(): never
{
    $a = scan_actor();
    $org = $a['org'];
    if (!$org) json_out(['error' => 'Aucun organisateur sélectionné.'], 403);
    $only = $a['op'] && $a['op']['event_id'] ? ' AND id = ' . (int)$a['op']['event_id'] : '';
    $events = all("SELECT id, name, starts_at, ends_at, venue, image, status FROM events
                   WHERE organizer_id = ? AND status <> 'draft' AND COALESCE(ends_at, starts_at) >= NOW() - INTERVAL 3 DAY$only
                   ORDER BY starts_at LIMIT 50", [$org['id']]);
    foreach ($events as &$e) {
        $e['id'] = (int)$e['id'];
        $e['date'] = fr_date($e['starts_at']);
        $e['sold'] = (int)val("SELECT COUNT(*) FROM tickets WHERE event_id = ? AND status = 'valid'", [$e['id']]);
        $e['image'] = $e['image'] ? url($e['image']) : null;
    }
    unset($e);
    $op = $a['op'];
    json_out(['user' => $op ? ['id' => 0, 'name' => $op['name'], 'role' => 'operator'] : ['id' => (int)$a['user']['id'], 'name' => $a['user']['name'], 'role' => $a['user']['role']],
        'operator' => $op ? ['id' => (int)$op['id'], 'name' => $op['name'], 'aps' => array_values(array_filter(array_map('intval', explode(',', (string)$op['ap_ids'])))),
            'search' => (int)$op['can_search'], 'exit' => (int)$op['can_exit']] : null,
        'org' => $org['name'], 'csrf' => csrf_token(), 'events' => $events, 'server_time' => date('c')]);
}

/** Données de l'événement pour le mode hors ligne (complètes, ou seulement les changements depuis « since »). */
function api_data(string $id): never
{
    $ev = scan_event($id);
    $since = (string)input('since');
    $params = [$ev['id']];
    $sql = 'SELECT t.code, t.first_name, t.last_name, t.rate_id, t.rate_name, t.status, t.inside, t.entries, t.checked_in_at, t.updated_at, t.session_id, t.max_entries, t.per_day, t.population_id, t.type, t.seat, t.last_scan_at, t.nfc_uid,
        o.ref order_ref, o.email order_email, t.company FROM tickets t LEFT JOIN orders o ON o.id = t.order_id WHERE t.event_id = ?';
    if ($since !== '' && strtotime($since)) { $sql .= ' AND t.updated_at >= ?'; $params[] = date('Y-m-d H:i:s', strtotime($since) - 5); }
    // 4.8 : téléchargement par pages (gros festivals) ; total pour vérifier que tout est sur l'appareil
    $per = max(0, min(20000, (int)input('per'))); $page = max(0, (int)input('page'));
    $total = (int)val("SELECT COUNT(*) FROM tickets WHERE event_id = ?", [$ev['id']]);
    if ($per && $since === '') $sql .= ' ORDER BY t.id LIMIT ' . $per . ' OFFSET ' . ($page * $per);
    $rows = all($sql, $params);
    if ($per && $since === '' && $page > 0) json_out(['tickets' => array_map('scan_row', $rows), 'page' => $page, 'total' => $total, 'pages' => (int)ceil($total / $per)]);
    // [code, nom, tarif, valide, sur place, entrées, 1re entrée, séance, entrées max, 1/jour, population, type, libellé tarif, siège, dernier passage]
    $tickets = array_map('scan_row', $rows);
    $pops = [];
    foreach (all('SELECT * FROM populations WHERE event_id = ?', [$ev['id']]) as $p) $pops[(int)$p['id']] = ['name' => $p['name'], 'zones' => array_values(array_filter(array_map('intval', explode(',', (string)$p['access_point_ids']))))];
    $sessions = array_map(fn($x) => ['id' => (int)$x['id'], 'label' => fr_date($x['starts_at']) . ($x['label'] ? ' · ' . $x['label'] : ''), 'start' => $x['starts_at']], Tickets::sessions((int)$ev['id']));
    $aps = array_map(fn($a) => ['id' => (int)$a['id'], 'name' => $a['name'], 'active' => (int)$a['active'], 'opens' => $a['opens_at'] ?? null, 'closes' => $a['closes_at'] ?? null,
        'rates' => array_values(array_filter(array_map('intval', explode(',', (string)$a['rate_ids'])))), 'color' => $a['color'] ?? null, 'mode' => $a['mode'] ?? 'in',
        'check_id' => (int)($a['check_id'] ?? 0), 'min_age' => (int)($a['min_age'] ?? 0), 'note' => (string)($a['note'] ?? ''),
        'sessions' => array_values(array_filter(array_map('intval', explode(',', (string)($a['session_ids'] ?? '')))))],
        all('SELECT * FROM access_points WHERE event_id = ? ORDER BY id', [$ev['id']]));
    $rates = []; $rules = [];
    foreach (all('SELECT id, name, scan_note, scan_color, min_age FROM rates WHERE event_id = ?', [$ev['id']]) as $r) {
        $rates[(int)$r['id']] = $r['name'];
        $age = max((int)($ev['min_age'] ?? 0), (int)($r['min_age'] ?? 0));
        $note = trim(($age ? '' . $age . ' ans et + : vérifier l\'âge. ' : '') . (string)$r['scan_note']);
        if (!empty($ev['id_check'])) $note = trim('Contrôle d\'identité : la pièce d\'identité doit correspondre au nom du billet. ' . $note); // 4.0
        if ($note !== '' || $r['scan_color']) $rules[(int)$r['id']] = ['note' => $note, 'color' => (string)$r['scan_color']];
    }
    json_out([
        'event' => ['id' => (int)$ev['id'], 'name' => $ev['name'], 'date' => fr_date($ev['starts_at']), 'reentry' => (int)$ev['allow_reentry'], 'capacity' => (int)$ev['capacity']],
        'access_points' => $aps, 'rates' => $rates, 'tickets' => $tickets, 'full' => $since === '', 'sessions' => $sessions, 'populations' => $pops,
        'server_time' => date('Y-m-d H:i:s'), 'stats' => scan_stats((int)$ev['id']), 'rules' => (object)$rules, 'message' => scan_last_message((int)$ev['id']),
        'total' => $total, 'page' => 0, 'pages' => $per && $since === '' ? max(1, (int)ceil($total / $per)) : 1,
    ]);
}

/** Ligne compacte d'un billet : [code, nom, tarif, valide, sur place, entrées, 1re entrée, séance, entrées max, 1/jour, population, type, libellé tarif, siège, dernier passage, NFC, commande, e-mail, société] */
function scan_row(array $t): array
{
    return [$t['code'], trim($t['first_name'] . ' ' . $t['last_name']), (int)$t['rate_id'], $t['status'] === 'valid' ? 1 : 0,
        (int)$t['inside'], (int)$t['entries'], $t['checked_in_at'], $t['session_id'] ? (int)$t['session_id'] : 0, (int)$t['max_entries'], (int)$t['per_day'],
        $t['population_id'] ? (int)$t['population_id'] : 0, $t['type'], $t['rate_name'], $t['seat'], $t['last_scan_at'], $t['nfc_uid'],
        (string)($t['order_ref'] ?? ''), strtolower((string)($t['order_email'] ?? '')), (string)($t['company'] ?? '')];
}

function scan_stats(int $eventId): array
{
    $r = one("SELECT COUNT(*) sold, SUM(entries > 0) checked, SUM(inside = 1) inside FROM tickets WHERE event_id = ? AND status = 'valid' AND type <> 'accreditation'", [$eventId]);
    $rate = (int)val("SELECT COUNT(*) FROM scans WHERE event_id = ? AND result = 'ok' AND undone = 0 AND scanned_at >= NOW() - INTERVAL 5 MINUTE", [$eventId]);
    $queue = (int)val('SELECT COALESCE(SUM(queue), 0) FROM scan_devices WHERE event_id = ? AND last_seen >= NOW() - INTERVAL 5 MINUTE', [$eventId]);
    $perMin = round($rate / 5, 1);
    return ['sold' => (int)$r['sold'], 'checked' => (int)$r['checked'], 'inside' => (int)$r['inside'], 'capacity' => (int)val('SELECT capacity FROM events WHERE id = ?', [$eventId]),
        'per_min' => $perMin, 'queue' => $queue, 'wait' => $queue && $perMin > 0 ? (int)ceil($queue / $perMin) : null];
}

/** 4.3 : un bracelet NFC lu (« NFC » + identifiant) devient le code du billet associé (ou du billet relié au porte-monnaie cashless). */
function scan_resolve(array $ev, string $code): string
{
    $c = strtoupper(preg_replace('~[^A-Za-z0-9]~', '', $code));
    if (!preg_match('~^NFC([0-9A-F]{6,28})$~', $c, $m) || val('SELECT id FROM tickets WHERE code = ?', [$c])) return $code;
    $t = val('SELECT code FROM tickets WHERE event_id = ? AND nfc_uid = ? ORDER BY status = \'valid\' DESC, id DESC LIMIT 1', [$ev['id'], $m[1]])
        ?: val('SELECT t.code FROM wallets w JOIN tickets t ON t.id = w.ticket_id WHERE w.event_id = ? AND w.nfc_uid = ? LIMIT 1', [$ev['id'], $m[1]]);
    return $t ?: $code;
}

/** 4.3 : alerte à l'organisateur quand la jauge approche ou atteint la capacité. */
function scan_gauge_alert(array $ev, array $st): void
{
    if (!class_exists('AppPush') || !$st['capacity']) return;
    $p = $st['inside'] / $st['capacity'] * 100;
    if ($p >= 100) AppPush::alert((int)$ev['organizer_id'], 'security', 'Jauge atteinte : ' . $ev['name'], $st['inside'] . ' personnes sur place pour ' . $st['capacity'] . ' places', '/pro/evenements/' . $ev['id'] . '/pc', (int)$ev['id'], 'g100-' . $ev['id'] . '-' . date('Ymd'));
    elseif ($p >= 90) AppPush::alert((int)$ev['organizer_id'], 'security', 'Jauge à ' . floor($p) . ' % : ' . $ev['name'], $st['inside'] . ' personnes sur place', '/pro/evenements/' . $ev['id'] . '/pc', (int)$ev['id'], 'g90-' . $ev['id'] . '-' . date('Ymd'));
}

/** 4.3 : associer un bracelet NFC à un billet (le billet est lu en QR, puis le bracelet approché). */
function api_nfc(string $id): never
{
    $ev = scan_event($id);
    $b = json_body();
    $uid = strtoupper(preg_replace('~[^A-Fa-f0-9]~', '', (string)($b['uid'] ?? '')));
    $code = strtoupper(preg_replace('~[^A-Za-z0-9]~', '', (string)($b['code'] ?? '')));
    if (strlen($uid) < 6 || strlen($uid) > 28) json_out(['ok' => false, 'error' => 'Bracelet illisible : réessaie.'], 422);
    $t = one("SELECT * FROM tickets WHERE code = ? AND event_id = ?", [$code, $ev['id']]);
    if (!$t) json_out(['ok' => false, 'error' => 'Billet inconnu pour cet événement.'], 404);
    if ($t['status'] !== 'valid') json_out(['ok' => false, 'error' => 'Ce billet n\'est plus valable.'], 422);
    $prev = one('SELECT code, first_name, last_name FROM tickets WHERE event_id = ? AND nfc_uid = ? AND id <> ?', [$ev['id'], $uid, $t['id']]);
    q('UPDATE tickets SET nfc_uid = NULL, updated_at = NOW() WHERE event_id = ? AND nfc_uid = ? AND id <> ?', [$ev['id'], $uid, $t['id']]);
    update('tickets', ['nfc_uid' => $uid, 'updated_at' => now()], 'id = ?', [$t['id']]);
    Audit::log('scan.nfc', 'Bracelet ' . $uid . ' → ' . $t['code'], (int)$ev['id']);
    json_out(['ok' => true, 'name' => trim($t['first_name'] . ' ' . $t['last_name']), 'code' => $t['code'], 'uid' => $uid, 'replaced' => $prev ? trim($prev['first_name'] . ' ' . $prev['last_name']) : null]);
}

/** 4.3 : accusé de lecture d'un message urgent du PC. */
function api_ack(string $id): never
{
    $ev = scan_event($id);
    $b = json_body();
    $m = one('SELECT id FROM scan_messages WHERE id = ? AND event_id = ?', [(int)($b['message'] ?? 0), $ev['id']]);
    $dev = mb_substr(preg_replace('~[^A-Za-z0-9_-]~', '', (string)($b['device'] ?? '')), 0, 40);
    if ($m && $dev !== '') q('INSERT IGNORE INTO scan_acks (message_id, device, user_id, acked_at) VALUES (?, ?, ?, NOW())', [$m['id'], $dev, user()['id']]);
    json_out(['ok' => (bool)$m]);
}

function api_check(string $id): never
{
    $ev = scan_event($id);
    $b = json_body();
    $r = Tickets::scan(['event' => $ev, 'code' => scan_resolve($ev, (string)($b['code'] ?? '')), 'access_point_id' => $b['ap'] ?? null, 'session_id' => $b['session'] ?? null,
        'direction' => $b['direction'] ?? 'in', 'user' => user(), 'operator_id' => scan_op_id(), 'uuid' => (string)($b['uuid'] ?? ''), 'device' => (string)($b['device'] ?? '')]);
    $r['stats'] = scan_stats((int)$ev['id']);
    scan_gauge_alert($ev, $r['stats']);
    json_out($r);
}

/** Envoi groupé des passages enregistrés hors ligne. */
function api_sync(string $id): never
{
    $ev = scan_event($id);
    $b = json_body();
    $out = [];
    foreach (array_slice((array)($b['scans'] ?? []), 0, 500) as $s) {
        if (!is_array($s) || empty($s['uuid'])) continue;
        $r = Tickets::scan(['event' => $ev, 'code' => scan_resolve($ev, (string)($s['code'] ?? '')), 'access_point_id' => $s['ap'] ?? null, 'session_id' => $s['session'] ?? null,
            'direction' => $s['direction'] ?? 'in', 'user' => user(), 'operator_id' => scan_op_id(), 'uuid' => (string)$s['uuid'], 'device' => (string)($s['device'] ?? ''),
            'scanned_at' => $s['ts'] ?? $s['at'] ?? null, 'offline' => true]); // 4.11 : ts = heure ISO avec fuseau (téléphone mal réglé)
        $row = ['uuid' => $s['uuid'], 'result' => $r['result'], 'local' => $s['local'] ?? null];
        // 4.8 : entré grâce à la vérification locale, mais déjà entré sur un autre appareil → doublon signalé
        if (($s['local'] ?? '') === 'ok' && in_array($r['result'], ['already', 'max_reached', 'not_today'], true) && empty($r['dup'])) {
            $row['conflict'] = scan_conflict($ev, $r, $s);
        }
        $out[] = $row;
    }
    json_out(['results' => $out, 'stats' => scan_stats((int)$ev['id'])]);
}

/** Enregistre un doublon hors ligne : le billet est entré ici alors qu'il était déjà entré ailleurs. */
function scan_conflict(array $ev, array $r, array $s): array
{
    $t = $r['ticket'] ?? null;
    $devName = (string)val('SELECT name FROM scan_devices WHERE device = ? AND event_id = ?', [(string)($s['device'] ?? ''), $ev['id']]);
    $ap = !empty($s['ap']) ? (string)val('SELECT name FROM access_points WHERE id = ?', [(int)$s['ap']]) : '';
    $c = ['event_id' => $ev['id'], 'ticket_id' => $t ? (int)val('SELECT id FROM tickets WHERE code = ? AND event_id = ?', [$t['code'], $ev['id']]) : null, 'code' => mb_substr((string)($t['code'] ?? $s['code'] ?? ''), 0, 64),
        'holder' => $t['name'] ?? null, 'rate_name' => $t['rate'] ?? null, 'device' => mb_substr((string)($s['device'] ?? ''), 0, 64), 'device_name' => $devName ?: null, 'ap_name' => $ap ?: null,
        'scanned_at' => !empty($s['ts'] ?? $s['at'] ?? null) ? date('Y-m-d H:i:s', min(time(), (int)strtotime((string)($s['ts'] ?? $s['at'])))) : now(),
        'first_device' => mb_substr((string)($r['info']['last_device'] ?? ''), 0, 60) ?: null, 'first_ap' => ($r['info']['last_ap'] ?? '') ?: null,
        'first_at' => !empty($r['info']['last_at']) ? $r['info']['last_at'] : null, 'created_at' => now()];
    insert('scan_conflicts', $c);
    return ['holder' => $c['holder'], 'first_device' => $c['first_device'], 'first_ap' => $c['first_ap'], 'first_at' => $c['first_at']];
}

function api_stats(string $id): never
{
    $ev = scan_event($id);
    json_out(scan_stats((int)$ev['id']));
}

function api_undo(string $id): never
{
    $ev = scan_event($id);
    $b = json_body();
    $s = one('SELECT id FROM scans WHERE uuid = ? AND event_id = ?', [(string)($b['uuid'] ?? ''), $ev['id']]);
    $ok = $s && Tickets::undoScan((int)$s['id'], (int)$ev['id']);
    json_out(['ok' => $ok, 'stats' => scan_stats((int)$ev['id'])]);
}

/** Dernier message du PC (organisateur → contrôleurs), valable 3 heures. */
function scan_last_message(int $eventId): ?array
{
    $m = one('SELECT id, body, level, must_ack, created_at FROM scan_messages WHERE event_id = ? AND created_at >= NOW() - INTERVAL 3 HOUR ORDER BY id DESC LIMIT 1', [$eventId]);
    return $m ? ['id' => (int)$m['id'], 'body' => $m['body'], 'level' => $m['level'], 'ack' => (int)$m['must_ack'], 'at' => substr($m['created_at'], 11, 5)] : null;
}

/** Signal de vie de l'appareil (toutes les 30 s) : état, file d'attente, batterie. Renvoie stats, message du PC et répartition. */
function api_ping(string $id): never
{
    $ev = scan_event($id);
    $b = json_body();
    $dev = mb_substr(preg_replace('~[^A-Za-z0-9_-]~', '', (string)($b['device'] ?? '')), 0, 40);
    $ctl = ['wipe' => false, 'revoked' => false];
    if ($dev !== '') {
        q('INSERT INTO scan_devices (device, event_id, user_id, operator_id, name, ap_name, direction, pending, battery, scans, queue, tickets, data_at, app_v, last_seen) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NOW())
           ON DUPLICATE KEY UPDATE user_id = VALUES(user_id), operator_id = VALUES(operator_id), name = COALESCE(VALUES(name), name), ap_name = VALUES(ap_name), direction = VALUES(direction), pending = VALUES(pending),
           battery = VALUES(battery), scans = VALUES(scans), queue = VALUES(queue), tickets = COALESCE(VALUES(tickets), tickets), data_at = COALESCE(VALUES(data_at), data_at), app_v = COALESCE(VALUES(app_v), app_v), last_seen = NOW()',
            [$dev, $ev['id'], user()['id'] ?? null, scan_op_id(), mb_substr(trim((string)($b['name'] ?? '')), 0, 60) ?: null, mb_substr((string)($b['ap'] ?? ''), 0, 120) ?: null, ($b['dir'] ?? '') === 'out' ? 'out' : 'in',
             max(0, (int)($b['pending'] ?? 0)), isset($b['battery']) && $b['battery'] !== null ? max(0, min(100, (int)$b['battery'])) : null, max(0, (int)($b['scans'] ?? 0)),
             isset($b['queue']) && $b['queue'] !== null ? max(0, min(9999, (int)$b['queue'])) : null, isset($b['tickets']) ? max(0, (int)$b['tickets']) : null,
             !empty($b['data_at']) && strtotime((string)$b['data_at']) ? date('Y-m-d H:i:s', strtotime((string)$b['data_at'])) : null, mb_substr((string)($b['v'] ?? ''), 0, 12) ?: null]);
        $d = one('SELECT wipe_at, wiped_at, revoked FROM scan_devices WHERE device = ? AND event_id = ?', [$dev, $ev['id']]);
        if (!empty($b['wiped']) && $d && $d['wipe_at']) { update('scan_devices', ['wiped_at' => now()], 'device = ? AND event_id = ?', [$dev, $ev['id']]); $d['wiped_at'] = now(); }
        $ctl = ['wipe' => $d && $d['wipe_at'] && !$d['wiped_at'], 'revoked' => $d && (int)$d['revoked'] === 1];
    }
    $perAp = all("SELECT COALESCE(a.name, 'Sans porte') name, SUM(s.direction = 'in') n_in, SUM(s.direction = 'out') n_out FROM scans s LEFT JOIN access_points a ON a.id = s.access_point_id
        WHERE s.event_id = ? AND s.result IN ('ok','exit') AND s.undone = 0 AND s.scanned_at >= NOW() - INTERVAL 18 HOUR GROUP BY name ORDER BY n_in DESC", [$ev['id']]);
    $perHour = all("SELECT DATE_FORMAT(scanned_at, '%H') h, COUNT(*) n FROM scans WHERE event_id = ? AND result = 'ok' AND undone = 0 AND scanned_at >= NOW() - INTERVAL 6 HOUR GROUP BY h ORDER BY MIN(scanned_at)", [$ev['id']]);
    $perRate = all("SELECT t.rate_name name, COUNT(*) sold, SUM(t.entries > 0) came FROM tickets t WHERE t.event_id = ? AND t.status = 'valid' GROUP BY t.rate_id, t.rate_name ORDER BY sold DESC LIMIT 20", [$ev['id']]);
    $q15 = all("SELECT DATE_FORMAT(scanned_at, '%H:%i') m, COUNT(*) n FROM scans WHERE event_id = ? AND result = 'ok' AND undone = 0 AND scanned_at >= NOW() - INTERVAL 4 HOUR
        GROUP BY FLOOR(UNIX_TIMESTAMP(scanned_at) / 900) ORDER BY MIN(scanned_at)", [$ev['id']]);
    json_out(['stats' => scan_stats((int)$ev['id']), 'message' => scan_last_message((int)$ev['id']), 'wipe' => $ctl['wipe'], 'revoked' => $ctl['revoked'],
        'conflicts' => (int)val('SELECT COUNT(*) FROM scan_conflicts WHERE event_id = ?', [$ev['id']]),
        'per_rate' => array_map(fn($r) => ['name' => $r['name'], 'sold' => (int)$r['sold'], 'came' => (int)$r['came']], $perRate),
        'per_15' => array_map(fn($r) => ['m' => $r['m'], 'n' => (int)$r['n']], $q15),
        'per_ap' => array_map(fn($r) => ['name' => $r['name'], 'in' => (int)$r['n_in'], 'out' => (int)$r['n_out']], $perAp),
        'per_hour' => array_map(fn($r) => ['h' => $r['h'] . 'h', 'n' => (int)$r['n']], $perHour)]);
}

function health(): never
{
    // utilisée après une mise à jour pour vérifier que l'application répond
    $ok = true;
    try { val('SELECT 1'); } catch (Throwable $e) { $ok = false; }
    json_out(['ok' => $ok, 'version' => app_version()], $ok ? 200 : 500);
}
