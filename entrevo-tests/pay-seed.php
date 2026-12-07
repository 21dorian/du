<?php
// Données cashless et bénévoles pour les scénarios pay-annulations.js et equipes-click-collect.js.
// Les données de démo de l'installation n'ont ni bar, ni carte cashless, ni bénévole : ce script les crée sur l'événement 1,
// par les mêmes fonctions que la caisse (Pos::sale, Cashless::topup), puis les retire.
// Usage : php pay-seed.php            → prépare et affiche l'état à repasser au nettoyage (JSON)
//         php pay-seed.php --nettoyer '<json>'  → supprime tout ce qui a été créé depuis et remet l'événement comme avant
$_SERVER['HTTP_HOST'] = 'x';
require __DIR__ . '/../entrevo/app/bootstrap.php';
const EV = 1;
// tables vidées de tout ce qui dépasse l'id noté au départ (le test et la préparation n'écrivent que là)
const TABLES = ['bars', 'bar_products', 'pos_categories', 'pos_devices', 'pos_sessions', 'pos_sales', 'pos_stock', 'pos_stock_moves', 'wallets', 'wallet_tx',
    'staff_members', 'staff_shifts', 'staff_assignments', 'staff_docs', 'staff_signatures', 'staff_provisions'];

if (($argv[1] ?? '') === '--nettoyer') {
    $st = json_decode((string)($argv[2] ?? ''), true);
    if (!is_array($st) || empty($st['max'])) { fwrite(STDERR, "État illisible\n"); exit(1); }
    if (isset($st['max']['bars'])) q('DELETE FROM pos_stock WHERE bar_id > ?', [(int)$st['max']['bars']]); // pas de colonne id : par bar créé
    foreach (array_reverse(TABLES) as $t) if (isset($st['max'][$t])) { try { q("DELETE FROM $t WHERE id > ?", [(int)$st['max'][$t]]); } catch (Throwable $e) {} }
    q('UPDATE events SET cashless_enabled = ?, pos_json = ?, click_collect = ?, click_collect_bars = ? WHERE id = ?',
        [$st['event']['cashless_enabled'], $st['event']['pos_json'], $st['event']['click_collect'], $st['event']['click_collect_bars'], EV]);
    echo "nettoyé\n";
    exit;
}

$max = [];
foreach (TABLES as $t) { try { $max[$t] = (int)val("SELECT COALESCE(MAX(id), 0) FROM $t"); } catch (Throwable $e) {} }
$ev = one('SELECT * FROM events WHERE id = ?', [EV]);
$state = ['max' => $max, 'event' => ['cashless_enabled' => $ev['cashless_enabled'], 'pos_json' => $ev['pos_json'], 'click_collect' => $ev['click_collect'], 'click_collect_bars' => $ev['click_collect_bars']]];

q('UPDATE events SET cashless_enabled = 1 WHERE id = ?', [EV]);
$ev = one('SELECT * FROM events WHERE id = ?', [EV]);
$bar = insert('bars', ['event_id' => EV, 'name' => 'Bar test', 'active' => 1]);
$cat = insert('pos_categories', ['event_id' => EV, 'name' => 'Boissons test', 'sort' => 0, 'active' => 1]);
$beer = insert('bar_products', ['event_id' => EV, 'name' => 'Bière test', 'category_id' => $cat, 'price' => 500, 'active' => 1, 'sort' => 1, 'kind' => 'item']);
$soft = insert('bar_products', ['event_id' => EV, 'name' => 'Soda test', 'category_id' => $cat, 'price' => 300, 'active' => 1, 'sort' => 2, 'kind' => 'item']);
$dev = Pos::createDevice(EV, $bar, 'Caisse test', null);

// deux cartes rechargées : une pour les ventes, une pour le click & collect
$w1 = Pay::virtualCard($ev, 'cashless1@test.fr', 'Client Test');
Cashless::topup($w1, 5000, 'cash');
$w2 = Pay::virtualCard($ev, 'cashless2@test.fr', 'Cliente Test');
Cashless::topup($w2, 4000, 'card');
$w1 = one('SELECT * FROM wallets WHERE id = ?', [$w1['id']]);

$at = date('Y-m-d H:i:s', time() - 3 * 3600); // ventes d'il y a 3 h (annulables depuis le journal ; marge pour l'écart de fuseau entre PHP et le client mysql du test)
Pos::sale($dev, ['method' => 'cashless', 'code' => $w1['code'], 'items' => [['id' => $beer, 'qty' => 1]], 'at' => $at]);
Pos::sale($dev, ['method' => 'cash', 'cash_given' => 2000, 'items' => [['id' => $beer, 'qty' => 2], ['id' => $soft, 'qty' => 1]], 'at' => $at]);
Pos::sale($dev, ['method' => 'card', 'items' => [['id' => $soft, 'qty' => 2]], 'at' => $at]);

// un bénévole avec un créneau confirmé
$org = (int)$ev['organizer_id'];
$m = insert('staff_members', ['organizer_id' => $org, 'first_name' => 'Sam', 'last_name' => 'Bénévole', 'email' => 'benevole@test.fr', 'team' => 'Bar', 'status' => 'active', 'token' => token(24), 'created_at' => now()]);
$s = insert('staff_shifts', ['event_id' => EV, 'team' => 'Bar', 'title' => 'Service bar', 'location' => 'Bar test', 'starts_at' => $ev['starts_at'], 'ends_at' => date('Y-m-d H:i:s', strtotime($ev['starts_at']) + 4 * 3600), 'needed' => 2, 'created_at' => now()]);
insert('staff_assignments', ['shift_id' => $s, 'member_id' => $m, 'status' => 'confirmed', 'created_at' => now()]);

echo json_encode($state);
