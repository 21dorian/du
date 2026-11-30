<?php
// Supprime les événements créés par les scénarios de test (annuler-reporter-seed.php) : slug « test-… », avec leurs commandes et billets.
$_SERVER['HTTP_HOST'] = 'x';
require __DIR__ . '/../entrevo/app/bootstrap.php';
$n = 0;
foreach (all("SELECT id FROM events WHERE slug LIKE 'test-%' AND name LIKE '%test%'") as $e) {
    $id = (int)$e['id'];
    q('DELETE FROM tickets WHERE event_id = ?', [$id]);
    q('DELETE r FROM event_change_orders r JOIN event_changes c ON c.id = r.change_id WHERE c.event_id = ?', [$id]);
    q('DELETE FROM event_changes WHERE event_id = ?', [$id]);
    q('DELETE r FROM message_recipients r JOIN messages m ON m.id = r.message_id WHERE m.event_id = ?', [$id]);
    foreach (['messages', 'waitlist', 'resales', 'sessions', 'rates', 'audit_log', 'scans', 'access_points', 'scan_devices', 'scan_conflicts', 'scan_operators'] as $t) { try { q("DELETE FROM $t WHERE event_id = ?", [$id]); } catch (Throwable $x) {} }
    q('DELETE oi FROM order_items oi JOIN orders o ON o.id = oi.order_id WHERE o.event_id = ?', [$id]);
    q('DELETE FROM orders WHERE event_id = ?', [$id]);
    q('DELETE FROM events WHERE id = ?', [$id]);
    $n++;
}
echo $n;
