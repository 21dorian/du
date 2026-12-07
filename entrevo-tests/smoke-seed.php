<?php
// Contenus visités par smoke.js et absents des données de démo de l'installation : une page « faq », le mini-site de
// l'organisateur arc-en-scene (en ligne, avec une page « infos-pratiques »), un devis et un bilan. Tout est retiré ensuite.
// Usage : php smoke-seed.php                  → crée et affiche l'état (JSON : ids du devis et du bilan, de quoi nettoyer)
//         php smoke-seed.php --nettoyer '<json>' → supprime ce qui a été créé et remet le mini-site comme avant
$_SERVER['HTTP_HOST'] = 'x';
require __DIR__ . '/../entrevo/app/bootstrap.php';
$org = one('SELECT * FROM organizers WHERE slug = ?', ['arc-en-scene']);
if (!$org) { fwrite(STDERR, "Organisateur arc-en-scene introuvable\n"); exit(1); }

if (($argv[1] ?? '') === '--nettoyer') {
    $st = json_decode((string)($argv[2] ?? ''), true);
    if (!is_array($st)) { fwrite(STDERR, "État illisible\n"); exit(1); }
    if (!empty($st['page'])) q('DELETE FROM pages WHERE id = ?', [$st['page']]);
    if (!empty($st['site_page'])) q('DELETE FROM site_pages WHERE id = ?', [$st['site_page']]);
    if (!empty($st['quote'])) q('DELETE FROM quotes WHERE id = ?', [$st['quote']]);
    if (!empty($st['report'])) q('DELETE FROM reports WHERE id = ?', [$st['report']]);
    q('UPDATE organizers SET site_json = ? WHERE id = ?', [$st['site_json'], $org['id']]);
    echo "nettoyé\n";
    exit;
}

$st = ['site_json' => $org['site_json'], 'page' => null, 'site_page' => null, 'quote' => null, 'report' => null];
if (!val('SELECT id FROM pages WHERE slug = ?', ['faq'])) {
    $st['page'] = insert('pages', ['slug' => 'faq', 'title' => 'Questions fréquentes', 'body' => '<p>Page de test.</p>', 'in_footer' => 0, 'published' => 1, 'sort' => 0, 'updated_at' => now()]);
}
q('UPDATE organizers SET site_json = ? WHERE id = ?', [json_encode(['enabled' => 1, 'contact' => 1] + Site::settings($org)), $org['id']]);
if (!val('SELECT id FROM site_pages WHERE organizer_id = ? AND slug = ?', [$org['id'], 'infos-pratiques'])) {
    $st['site_page'] = insert('site_pages', ['organizer_id' => $org['id'], 'kind' => 'page', 'slug' => 'infos-pratiques', 'title' => 'Infos pratiques', 'body' => '<p>Page de test.</p>', 'in_menu' => 1, 'sort' => 0, 'published' => 1, 'created_at' => now(), 'updated_at' => now()]);
}
$ev = one('SELECT * FROM events WHERE organizer_id = ? ORDER BY id LIMIT 1', [$org['id']]);
$q = Quotes::create($ev, ['company' => 'Comité test', 'contact_name' => 'Alex Test', 'email' => 'devis@test.fr', 'phone' => '', 'qty' => 20, 'message' => 'Devis de test']);
$st['quote'] = (int)$q['id'];
$st['report'] = insert('reports', ['organizer_id' => $org['id'], 'title' => 'Bilan de test', 'event_ids' => (string)$ev['id'], 'sections_json' => '{}', 'created_at' => now(), 'updated_at' => now()]);
echo json_encode($st);
