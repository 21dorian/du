<?php /** @var string $title, $content, $color; ?array $ev */ ?><!doctype html>
<html lang="fr">
<head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="theme-color" content="#1B1033">
<title><?= e($title) ?> · Foulo Pay</title>
<link rel="icon" href="<?= asset('img/pay.svg') ?>" type="image/svg+xml">
<link rel="stylesheet" href="<?= asset('css/pay-portal.css') ?>">
<style>:root{--brand:<?= e($color) ?>}</style>
</head>
<body>
<header class="pp-top"><a href="<?= Pay::url('') ?>" class="pp-brand"><svg viewBox="0 0 32 32"><rect width="32" height="32" rx="9"/><g transform="translate(6.2 6.2) scale(.7)"><circle class="lg-band" cx="14" cy="14" r="9.5"/><rect class="lg-clip" x="17.2" y="17.2" width="7" height="7" rx="1.6" transform="rotate(45 20.7 20.7)"/></g></svg><span>Foulo Pay</span></a><?php if ($ev): ?><span class="pp-ev"><?= e($ev['name']) ?></span><?php endif; ?></header>
<main class="pp-main" id="contenu">
  <div class="pp-flash"><?= render_flash() ?></div>
  <?= $content ?>
</main>
<footer class="pp-foot"><?= e((string)setting('platform_name', 'Foulo')) ?> · paiement sécurisé · <a href="<?= url('/donnees-personnelles') ?>">Données personnelles</a></footer>
</body>
</html>
