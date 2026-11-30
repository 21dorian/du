<?php
declare(strict_types=1);

/* 4.8 : équipe de contrôle (opérateurs par code ou QR, appareils, effacement à distance) et rapport de contrôle. */

require_once APP . '/controllers/pro.php';

function control_op_code(): string
{
    $alpha = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    do { $c = ''; for ($i = 0; $i < 8; $i++) $c .= $alpha[random_int(0, strlen($alpha) - 1)]; } while (val('SELECT id FROM scan_operators WHERE code = ?', [$c]));
    return $c;
}

function control_team(string $id): string
{
    $org = require_org();
    $ev = org_event((int)$id);
    $aps = all('SELECT id, name, color, mode FROM access_points WHERE event_id = ? ORDER BY id', [$ev['id']]);
    if (is_post()) {
        $a = (string)input('action');
        $op = one('SELECT * FROM scan_operators WHERE id = ? AND organizer_id = ?', [(int)input('op_id'), $org['id']]);
        $validAp = array_map(fn($x) => (int)$x['id'], $aps);
        $apIds = array_values(array_filter(array_map('intval', (array)($_POST['ap_ids'] ?? [])), fn($x) => in_array($x, $validAp, true)));
        if ($a === 'add' || ($a === 'save' && $op)) {
            $name = mb_substr(trim((string)input('name')), 0, 80);
            if ($name === '') back(['error' => 'Donne un nom à l\'opérateur (ex. : Entrée A, Marie…).']);
            $row = ['name' => $name, 'ap_ids' => $apIds ? implode(',', $apIds) : null, 'can_search' => checked('can_search'), 'can_exit' => checked('can_exit'),
                'event_id' => input('scope') === 'all' ? null : $ev['id']];
            if ($a === 'add') { $row += ['organizer_id' => $org['id'], 'code' => control_op_code(), 'active' => 1, 'created_at' => now()]; insert('scan_operators', $row); Audit::log('control.operator', 'Opérateur créé · ' . $name, (int)$ev['id']); back(['success' => 'Opérateur « ' . $name . ' » créé : donne-lui son code ou son QR code.']); }
            update('scan_operators', $row, 'id = ?', [$op['id']]); back(['success' => 'Opérateur enregistré.']);
        }
        if ($op && $a === 'toggle') { update('scan_operators', ['active' => $op['active'] ? 0 : 1], 'id = ?', [$op['id']]); back(['success' => $op['active'] ? 'Opérateur désactivé : son code ne fonctionne plus.' : 'Opérateur réactivé.']); }
        if ($op && $a === 'newcode') { update('scan_operators', ['code' => control_op_code()], 'id = ?', [$op['id']]); back(['success' => 'Nouveau code généré : l\'ancien ne fonctionne plus.']); }
        if ($op && $a === 'delete') { q('DELETE FROM scan_operators WHERE id = ?', [$op['id']]); back(['success' => 'Opérateur supprimé.']); }
        $dev = one('SELECT * FROM scan_devices WHERE device = ? AND event_id = ?', [(string)input('device'), $ev['id']]);
        if ($dev && $a === 'wipe') { update('scan_devices', ['wipe_at' => now(), 'wiped_at' => null], 'device = ? AND event_id = ?', [$dev['device'], $ev['id']]); Audit::log('control.wipe', 'Effacement demandé · ' . ($dev['name'] ?: $dev['device']), (int)$ev['id']); back(['success' => 'Effacement demandé : il aura lieu dès que l\'appareil capte du réseau (les passages en attente sont envoyés avant).']); }
        if ($dev && $a === 'revoke') { update('scan_devices', ['revoked' => 1, 'wipe_at' => now(), 'wiped_at' => null], 'device = ? AND event_id = ?', [$dev['device'], $ev['id']]); back(['success' => 'Appareil déconnecté et effacé au prochain contact.']); }
        if ($dev && $a === 'restore') { update('scan_devices', ['revoked' => 0, 'wipe_at' => null], 'device = ? AND event_id = ?', [$dev['device'], $ev['id']]); back(['success' => 'Appareil autorisé de nouveau.']); }
        back();
    }
    $ops = all('SELECT o.*, (SELECT COUNT(*) FROM scans s WHERE s.operator_id = o.id AND s.event_id = ? AND s.result = \'ok\' AND s.undone = 0) n_ok FROM scan_operators o
        WHERE o.organizer_id = ? AND (o.event_id IS NULL OR o.event_id = ?) ORDER BY o.active DESC, o.name', [$ev['id'], $org['id'], $ev['id']]);
    $devices = all('SELECT d.*, o.name op_name, u.name user_name FROM scan_devices d LEFT JOIN scan_operators o ON o.id = d.operator_id LEFT JOIN users u ON u.id = d.user_id WHERE d.event_id = ? ORDER BY d.last_seen DESC', [$ev['id']]);
    $total = (int)val('SELECT COUNT(*) FROM tickets WHERE event_id = ?', [$ev['id']]);
    $print = input('imprimer') === '1';
    if ($print) return view('pro/control_badges', ['ev' => $ev, 'ops' => array_values(array_filter($ops, fn($o) => $o['active'])), 'apName' => array_column($aps, 'name', 'id')]);
    return ev_page($ev, 'control_team', 'Équipe de contrôle', 'control_team', compact('ops', 'devices', 'aps', 'total'));
}

function control_report(string $id): string
{
    require_org();
    $ev = org_event((int)$id);
    $ex = (string)input('export');
    if ($ex === 'participation') {
        $rows = [['Code', 'Nom', 'Société', 'Tarif', 'Type', 'Commande', 'E-mail', 'Statut', 'Entrées', 'Première entrée', 'Dernier passage', 'Sur place']];
        foreach (all('SELECT t.*, o.ref, o.email FROM tickets t JOIN orders o ON o.id = t.order_id WHERE t.event_id = ? ORDER BY t.last_name, t.first_name', [$ev['id']]) as $t)
            $rows[] = [$t['code'], trim($t['first_name'] . ' ' . $t['last_name']), $t['company'], $t['rate_name'], $t['type'], $t['ref'], $t['email'], $t['status'] === 'valid' ? 'Valide' : 'Annulé', (int)$t['entries'], $t['checked_in_at'], $t['last_scan_at'], $t['inside'] ? 'Oui' : 'Non'];
        csv_download('participation-' . $ev['slug'] . '.csv', $rows);
    }
    if ($ex === 'scans') {
        $rows = [['Date', 'Code', 'Nom', 'Tarif', 'Résultat', 'Sens', 'Poste', 'Appareil', 'Opérateur', 'Hors ligne', 'Annulé']];
        foreach (all('SELECT s.*, t.first_name, t.last_name, t.rate_name, a.name ap, COALESCE(d.name, s.device) dev, COALESCE(op.name, u.name) who FROM scans s LEFT JOIN tickets t ON t.id = s.ticket_id
            LEFT JOIN access_points a ON a.id = s.access_point_id LEFT JOIN scan_devices d ON d.device = s.device AND d.event_id = s.event_id LEFT JOIN scan_operators op ON op.id = s.operator_id LEFT JOIN users u ON u.id = s.user_id
            WHERE s.event_id = ? ORDER BY s.scanned_at', [$ev['id']]) as $s)
            $rows[] = [$s['scanned_at'], $s['code'], trim((string)$s['first_name'] . ' ' . (string)$s['last_name']), $s['rate_name'], Tickets::LABELS[$s['result']] ?? $s['result'], $s['direction'] === 'out' ? 'Sortie' : 'Entrée', $s['ap'], $s['dev'], $s['who'], $s['offline'] ? 'Oui' : 'Non', $s['undone'] ? 'Oui' : 'Non'];
        csv_download('historique-scans-' . $ev['slug'] . '.csv', $rows);
    }
    if ($ex === 'doublons') {
        $rows = [['Code', 'Porteur', 'Tarif', 'Entré ici à', 'Poste', 'Appareil', 'Déjà entré à', 'Poste du 1er passage', 'Appareil du 1er passage']];
        foreach (all('SELECT * FROM scan_conflicts WHERE event_id = ? ORDER BY scanned_at', [$ev['id']]) as $c) $rows[] = [$c['code'], $c['holder'], $c['rate_name'], $c['scanned_at'], $c['ap_name'], $c['device_name'] ?: $c['device'], $c['first_at'], $c['first_ap'], $c['first_device']];
        csv_download('doublons-' . $ev['slug'] . '.csv', $rows);
    }
    $tot = one("SELECT COUNT(*) sold, SUM(entries > 0) came, SUM(inside = 1) inside FROM tickets WHERE event_id = ? AND status = 'valid'", [$ev['id']]);
    $res = all("SELECT result, COUNT(*) n FROM scans WHERE event_id = ? AND undone = 0 GROUP BY result ORDER BY n DESC", [$ev['id']]);
    $perAp = all("SELECT COALESCE(a.name, 'Sans poste') name, SUM(s.result = 'ok') ok, SUM(s.result = 'exit') ex, SUM(s.result NOT IN ('ok','exit')) ko FROM scans s LEFT JOIN access_points a ON a.id = s.access_point_id
        WHERE s.event_id = ? AND s.undone = 0 GROUP BY name ORDER BY ok DESC", [$ev['id']]);
    $perRate = all("SELECT rate_name name, COUNT(*) sold, SUM(entries > 0) came FROM tickets WHERE event_id = ? AND status = 'valid' GROUP BY rate_id, rate_name ORDER BY sold DESC", [$ev['id']]);
    $perDev = all("SELECT COALESCE(d.name, s.device, '—') name, COALESCE(op.name, u.name, '') who, SUM(s.result = 'ok') ok, SUM(s.result NOT IN ('ok','exit')) ko, SUM(s.offline) offline, MIN(s.scanned_at) first, MAX(s.scanned_at) last
        FROM scans s LEFT JOIN scan_devices d ON d.device = s.device AND d.event_id = s.event_id LEFT JOIN scan_operators op ON op.id = s.operator_id LEFT JOIN users u ON u.id = s.user_id
        WHERE s.event_id = ? AND s.undone = 0 GROUP BY s.device, who ORDER BY ok DESC", [$ev['id']]);
    $curve = all("SELECT DATE_FORMAT(MIN(scanned_at), '%d/%m %H:%i') label, COUNT(*) n FROM scans WHERE event_id = ? AND result = 'ok' AND undone = 0 GROUP BY FLOOR(UNIX_TIMESTAMP(scanned_at) / 900) ORDER BY MIN(scanned_at)", [$ev['id']]);
    $conflicts = all('SELECT * FROM scan_conflicts WHERE event_id = ? ORDER BY scanned_at DESC LIMIT 200', [$ev['id']]);
    return ev_page($ev, 'control_report', 'Rapport de contrôle', 'control_report', compact('tot', 'res', 'perAp', 'perRate', 'perDev', 'curve', 'conflicts'));
}
