<?php
declare(strict_types=1);

/* 4.7 : site vitrine (accueil, fonctionnalités, solutions, tarifs) et plan du site. */

require_once APP . '/controllers/account.php'; // home_for() pour le lien « Mon espace »

function vt_page(string $view, array $vars, string $title, string $description, string $active = ''): string
{
    return view('layout_vitrine', ['title' => $title, 'description' => $description, 'active' => $active, 'content' => view('vitrine/' . $view, $vars)]);
}

/** « / » : site vitrine, ou agenda des événements (réglage « Page d'accueil », et toujours sur un domaine en marque blanche). */
function site_home(): string
{
    if (setting('home_mode', 'vitrine') === 'agenda' || (class_exists('WhiteLabel') && WhiteLabel::org())) { require_once APP . '/controllers/public.php'; return home(); }
    return vitrine_home();
}

function vitrine_home(): string
{
    capture_utm_safe();
    $events = all("SELECT e.id, e.name, e.slug, e.image, e.starts_at, e.city FROM events e JOIN organizers o ON o.id = e.organizer_id WHERE e.status = 'published' AND e.password IS NULL AND o.status = 'active'
        AND e.image IS NOT NULL AND e.image <> '' AND COALESCE(e.ends_at, e.starts_at) >= NOW() AND e.cancelled_at IS NULL ORDER BY e.starts_at LIMIT 4");
    return vt_page('home', ['areas' => Vitrine::areas(), 'sols' => Vitrine::solutions(), 'plans' => Vitrine::plans(), 'journey' => Vitrine::journey(), 'faq' => Vitrine::faq(),
        'events' => $events, 'modules' => Vitrine::liveCount(), 'signup' => setting('signup_open') === '1'], '',
        'Billetterie en ligne, contrôle d\'accès et cashless pour les festivals, salles, associations et salons. Billets gratuits à 0 €, sans engagement.');
}

function capture_utm_safe(): void { if (function_exists('capture_utm')) capture_utm(); else { require_once APP . '/controllers/public.php'; capture_utm(); } }

function features_page(): string
{
    $all = array_filter(Features::all(), fn($f) => $f['status'] !== 'soon' && empty($f['extra']));
    $cats = [];
    foreach (Features::CATEGORIES as $k => [, $label]) $cats[$k] = [$label, array_filter($all, fn($f) => $f['cat'] === $k)];
    return vt_page('features', ['areas' => Vitrine::areas(), 'cats' => $cats, 'modules' => count($all)], 'Fonctionnalités',
        'Billetterie, contrôle d\'accès, cashless, marketing, statistiques et applis : toutes les fonctionnalités, incluses.', 'features');
}

function feature_area_page(string $slug): string
{
    $areas = Vitrine::areas();
    if (!isset($areas[$slug])) abort(404, 'Cette page n\'existe pas.');
    $a = $areas[$slug];
    return vt_page('area', ['a' => $a, 'key' => $slug, 'areas' => $areas, 'mods' => Vitrine::modules($a)], $a['name'], $a['lead'], 'features');
}

function solution_page(string $slug): string
{
    $sols = Vitrine::solutions();
    if (!isset($sols[$slug])) abort(404, 'Cette page n\'existe pas.');
    return vt_page('solution', ['s' => $sols[$slug], 'key' => $slug, 'sols' => $sols, 'areas' => Vitrine::areas()], $sols[$slug]['title'], $sols[$slug]['lead'], 'solutions');
}

function pricing_page(): string
{
    return vt_page('pricing', ['plans' => Vitrine::plans(), 'modules' => Billing::MODULES], 'Tarifs',
        'Billets gratuits à 0 €, une commission par billet payant, des formules sans engagement. Simule ce que tu reçois.', 'pricing');
}

function sitemap_xml(): never
{
    $urls = ['/', '/fonctionnalites', '/tarifs', '/evenements', '/demo', '/migration', '/aide', '/ressources', '/contact'];
    foreach (array_keys(Vitrine::areas()) as $k) $urls[] = '/fonctionnalites/' . $k;
    foreach (array_keys(Vitrine::solutions()) as $k) $urls[] = '/solutions/' . $k;
    foreach (all("SELECT e.slug FROM events e JOIN organizers o ON o.id = e.organizer_id WHERE e.status = 'published' AND e.password IS NULL AND o.status = 'active' AND COALESCE(e.ends_at, e.starts_at) >= NOW() LIMIT 2000") as $e) $urls[] = '/e/' . $e['slug'];
    header('Content-Type: application/xml; charset=utf-8');
    echo '<?xml version="1.0" encoding="UTF-8"?>' . "\n" . '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">';
    foreach ($urls as $u) echo '<url><loc>' . e(abs_url($u)) . '</loc></url>';
    echo '</urlset>';
    exit;
}

function robots_txt(): never
{
    header('Content-Type: text/plain; charset=utf-8');
    echo "User-agent: *\nDisallow: /pro\nDisallow: /admin\nDisallow: /commande/\nDisallow: /scan\nDisallow: /caisse\nSitemap: " . abs_url('/sitemap.xml') . "\n";
    exit;
}
