<?php
/** 4.7 : mise en page du site vitrine. @var string $content, $title; ?string $description, $canonical, $og_image, $active */
$pname = (string)setting('platform_name', 'Entrevo'); $u = user();
$signup = setting('signup_open') === '1';
$desc = $description ?? ($pname . ' : billetterie en ligne, contrôle d\'accès et cashless pour les festivals, salles, associations et salons.');
$canon = abs_url($canonical ?? route_path());
$ogImg = $og_image ?? abs_url('/assets/img/vitrine/tableau-de-bord.jpg');
$areas = Vitrine::areas(); $sols = Vitrine::solutions(); $active ??= '';
$fullTitle = ($title ?? '') !== '' ? $title . ' · ' . $pname : $pname . ' · Billetterie, contrôle d\'accès et cashless';
?><!doctype html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title><?= e($fullTitle) ?></title>
<meta name="description" content="<?= e($desc) ?>">
<link rel="canonical" href="<?= e($canon) ?>">
<meta property="og:type" content="website"><meta property="og:site_name" content="<?= e($pname) ?>"><meta property="og:title" content="<?= e($fullTitle) ?>">
<meta property="og:description" content="<?= e($desc) ?>"><meta property="og:url" content="<?= e($canon) ?>"><meta property="og:image" content="<?= e($ogImg) ?>">
<meta name="twitter:card" content="summary_large_image">
<meta name="theme-color" content="#ffffff">
<link rel="icon" href="<?= asset('img/icon.svg') ?>" type="image/svg+xml">
<link rel="stylesheet" href="<?= asset('css/vitrine.css') ?>">
<style>:root{--vt-accent:<?= e(setting('primary_color', '#0071e3')) ?>}</style>
<script type="application/ld+json"><?= json_encode(['@context' => 'https://schema.org', '@type' => 'SoftwareApplication', 'name' => $pname, 'applicationCategory' => 'BusinessApplication', 'operatingSystem' => 'Web, Android',
  'description' => $desc, 'url' => abs_url('/'), 'offers' => ['@type' => 'Offer', 'price' => '0', 'priceCurrency' => 'EUR', 'description' => 'Billets gratuits sans frais']], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES) ?></script>
<?= I18n::js() ?>
</head>
<body class="vt">
<a class="vt-skip" href="#contenu">Aller au contenu</a>
<header class="vt-head" data-vt-head>
  <div class="vt-wrap vt-head-in">
    <a class="vt-logo" href="<?= url('/') ?>" aria-label="<?= e($pname) ?>, accueil"><?= view('partials/logo') ?><span><?= e($pname) ?></span></a>
    <button type="button" class="vt-burger" aria-expanded="false" aria-controls="vt-nav" data-vt-burger><span class="vt-sr">Menu</span><i></i></button>
    <nav class="vt-nav" id="vt-nav" aria-label="Navigation principale">
      <div class="vt-dd" data-vt-dd><button type="button" class="vt-navlink <?= $active === 'features' ? 'on' : '' ?>" aria-expanded="false">Fonctionnalités</button>
        <div class="vt-ddpanel"><?php foreach ($areas as $k => $a): ?><a href="<?= url('/fonctionnalites/' . $k) ?>"><?= ui_icon($a['icon'], 20) ?><span><b><?= e($a['name']) ?></b><small><?= e($a['short']) ?></small></span></a><?php endforeach; ?>
          <a class="vt-ddall" href="<?= url('/fonctionnalites') ?>">Toutes les fonctionnalités</a></div></div>
      <div class="vt-dd" data-vt-dd><button type="button" class="vt-navlink <?= $active === 'solutions' ? 'on' : '' ?>" aria-expanded="false">Solutions</button>
        <div class="vt-ddpanel vt-ddsmall"><?php foreach ($sols as $k => $s): ?><a href="<?= url('/solutions/' . $k) ?>"><span><b><?= e($s['name']) ?></b></span></a><?php endforeach; ?></div></div>
      <a class="vt-navlink <?= $active === 'pricing' ? 'on' : '' ?>" href="<?= url('/tarifs') ?>">Tarifs</a>
      <a class="vt-navlink" href="<?= url('/evenements') ?>">Agenda</a>
      <span class="vt-navsp"></span>
      <?php if ($u): ?><a class="vt-navlink" href="<?= url(home_for($u)) ?>">Mon espace</a>
      <?php else: ?><a class="vt-navlink" href="<?= url('/connexion') ?>">Connexion</a><?php endif; ?>
      <a class="vt-btn vt-btn-ghost vt-btn-sm" href="<?= url('/demo') ?>">Demander une démo</a>
      <?php if ($signup && !$u): ?><a class="vt-btn vt-btn-sm" href="<?= url('/inscription') ?>">Créer ma billetterie</a><?php endif; ?>
    </nav>
  </div>
</header>
<?php if ($f = flash()): foreach ($f as [$type, $msg]): ?><div class="vt-flash vt-flash-<?= e((string)$type) ?>" role="status"><?= e((string)$msg) ?></div><?php endforeach; endif; ?>
<main id="contenu"><?= $content ?></main>
<footer class="vt-foot">
  <div class="vt-wrap vt-foot-grid">
    <div class="vt-foot-brand"><a class="vt-logo" href="<?= url('/') ?>"><?= view('partials/logo') ?><span><?= e($pname) ?></span></a>
      <p>Billetterie, contrôle d'accès et cashless pour les organisateurs d'événements.</p>
      <?php if ($signup): ?><a class="vt-btn vt-btn-sm" href="<?= url('/inscription') ?>">Créer ma billetterie</a><?php else: ?><a class="vt-btn vt-btn-sm" href="<?= url('/demo') ?>">Demander une démo</a><?php endif; ?></div>
    <div><h2>Produit</h2><?php foreach ($areas as $k => $a): ?><a href="<?= url('/fonctionnalites/' . $k) ?>"><?= e($a['name']) ?></a><?php endforeach; ?><a href="<?= url('/tarifs') ?>">Tarifs</a></div>
    <div><h2>Solutions</h2><?php foreach ($sols as $k => $s): ?><a href="<?= url('/solutions/' . $k) ?>"><?= e($s['name']) ?></a><?php endforeach; ?></div>
    <div><h2>Ressources</h2><a href="<?= url('/demo') ?>">Démo en visio</a><a href="<?= url('/migration') ?>">Migrer depuis une autre billetterie</a><a href="<?= url('/ressources') ?>">Guides</a><a href="<?= url('/aide') ?>">Centre d'aide</a><a href="<?= url('/contact') ?>">Contact</a></div>
    <div><h2>Spectateurs</h2><a href="<?= url('/evenements') ?>">Agenda des événements</a><a href="<?= url('/mes-billets') ?>">Retrouver mes billets</a><a href="<?= url('/donnees-personnelles') ?>">Mes données</a></div>
  </div>
  <div class="vt-wrap vt-foot-legal"><span>© <?= date('Y') ?> <?= e($pname) ?></span>
    <?php if (setting('cgv')): ?><a href="<?= url('/cgv') ?>">CGV</a><?php endif; ?><?php if (setting('legal')): ?><a href="<?= url('/mentions-legales') ?>">Mentions légales</a><?php endif; ?>
    <a href="<?= url('/donnees-personnelles') ?>">Confidentialité</a></div>
</footer>
<script src="<?= asset('js/vitrine.js') ?>" defer></script>
</body>
</html>
