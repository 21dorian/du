<?php
// Gros volume pour le test du contrôle hors ligne : un événement de test (via annuler-reporter-seed.php) + N billets supplémentaires.
// Usage : php controle-seed.php <nb_billets>  → affiche l'id de l'événement
$_SERVER['HTTP_HOST'] = 'x';
require __DIR__ . '/../entrevo/app/bootstrap.php';
$n = max(10, (int)($argv[1] ?? 12000));
$ev = (int)trim((string)shell_exec('php ' . escapeshellarg(__DIR__ . '/annuler-reporter-seed.php') . ' "Festival test contrôle" 0 3'));
$tpl = one("SELECT * FROM tickets WHERE event_id = ? AND status = 'valid' AND type = 'ticket' ORDER BY id LIMIT 1", [$ev]);
unset($tpl['id']);
$cols = array_keys($tpl);
$first = ['Léa', 'Hugo', 'Chloé', 'Nathan', 'Inès', 'Lucas', 'Manon', 'Tom', 'Jade', 'Louis'];
$last = ['Martin', 'Bernard', 'Dubois', 'Thomas', 'Robert', 'Richard', 'Petit', 'Durand', 'Leroy', 'Moreau'];
db()->beginTransaction();
for ($i = 0; $i < $n; $i += 500) {
    $rows = []; $params = [];
    for ($j = $i; $j < min($n, $i + 500); $j++) {
        $t = $tpl; $t['code'] = strtoupper(substr(bin2hex(random_bytes(8)), 0, 12)); $t['first_name'] = $first[$j % 10]; $t['last_name'] = $last[intdiv($j, 10) % 10] . ' ' . $j;
        $t['entries'] = 0; $t['inside'] = 0; $t['checked_in_at'] = null; $t['last_scan_at'] = null; $t['nfc_uid'] = null; $t['updated_at'] = now();
        $rows[] = '(' . implode(',', array_fill(0, count($cols), '?')) . ')'; foreach ($cols as $c) $params[] = $t[$c];
    }
    q('INSERT INTO tickets (' . implode(',', $cols) . ') VALUES ' . implode(',', $rows), $params);
}
db()->commit();
insert('access_points', ['event_id' => $ev, 'name' => 'Entrée A', 'active' => 1, 'mode' => 'in', 'color' => '#1a8f3c', 'note' => 'Poser le bracelet vert']);
insert('access_points', ['event_id' => $ev, 'name' => 'Entrée B', 'active' => 1, 'mode' => 'in']);
echo $ev;
