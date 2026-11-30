<?php
// Prépare un événement de test (copie de l'événement 1) avec des commandes payées, une en attente et une invitation.
// Usage : php annuler-reporter-seed.php <nom> <nb_dates> <nb_commandes>  → affiche l'id de l'événement
$_SERVER['HTTP_HOST'] = 'x';
require __DIR__ . '/../entrevo/app/bootstrap.php';
[, $name, $nSessions, $nOrders] = $argv + [null, 'Test', 0, 4];
$src = one('SELECT * FROM events WHERE id = 1');
$ev = $src; unset($ev['id']);
$ev['name'] = $name; $ev['slug'] = 'test-' . strtolower(bin2hex(random_bytes(4))); $ev['status'] = 'published';
$ev['starts_at'] = date('Y-m-d 20:00:00', strtotime('+30 days')); $ev['ends_at'] = date('Y-m-d 23:30:00', strtotime('+30 days'));
foreach (['cancelled_at', 'postponed_from', 'change_note', 'publish_at', 'on_sale_at', 'max_per_buyer'] as $k) if (array_key_exists($k, $ev)) $ev[$k] = $k === 'max_per_buyer' ? 0 : null;
$evId = insert('events', $ev);
$sessions = [];
for ($i = 0; $i < (int)$nSessions; $i++) $sessions[] = insert('sessions', ['event_id' => $evId, 'starts_at' => date('Y-m-d 20:00:00', strtotime('+' . (30 + $i * 7) . ' days')), 'ends_at' => date('Y-m-d 23:00:00', strtotime('+' . (30 + $i * 7) . ' days')), 'capacity' => 200, 'active' => 1]);
$rates = [];
foreach (all('SELECT * FROM rates WHERE event_id = 1 AND price > 0 ORDER BY id LIMIT 2') as $i => $r) {
    unset($r['id']); $r['event_id'] = $evId; $r['quota'] = 100; $r['active'] = 1; $r['price'] = $i ? 3500 : 2000;
    foreach (['after_rate_id', 'visible_from', 'visible_until', 'dyn_json', 'sale_start', 'sale_end', 'pool_id', 'password', 'sessions_json', 'session_ids'] as $k) if (array_key_exists($k, $r)) $r[$k] = null;
    $rates[] = insert('rates', $r);
}
$e = one('SELECT * FROM events WHERE id = ?', [$evId]); $org = one('SELECT * FROM organizers WHERE id = ?', [$e['organizer_id']]);
for ($i = 0; $i < (int)$nOrders + 2; $i++) {
    $sess = $sessions ? one('SELECT * FROM sessions WHERE id = ?', [$sessions[$i % count($sessions)]]) : null;
    $method = $i === (int)$nOrders ? 'invitation' : 'online';
    $r = Tickets::createOrder(['event' => $e, 'org' => $org, 'session' => $sess, 'seats' => [], 'quantities' => [$rates[$i % 2] => 2], 'method' => $method,
        'buyer' => ['first_name' => 'Acheteur' . $i, 'last_name' => 'Test', 'email' => 'acheteur' . $i . '@test.fr', 'phone' => '']]);
    if (!empty($r['errors'])) { fwrite(STDERR, implode(' ', $r['errors']) . "\n"); exit(1); }
    if ($i <= (int)$nOrders) { update('orders', ['provider' => $method === 'online' ? 'demo' : null], 'id = ?', [$r['order']['id']]); Tickets::confirm((int)$r['order']['id'], [], false); }
}
echo $evId;
