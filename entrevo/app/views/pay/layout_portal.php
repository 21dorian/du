<?php /** @var string $title, $content, $color; ?array $ev */ ?><!doctype html>
<html lang="fr">
<head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="theme-color" content="#17112F">
<title><?= e($title) ?> · Entrevo Pay</title>
<link rel="icon" href="<?= asset('img/pay.svg') ?>" type="image/svg+xml">
<link rel="stylesheet" href="<?= asset('css/pay-portal.css') ?>">
<style>:root{--brand:<?= e($color) ?>}</style>
</head>
<body>
<header class="pp-top"><a href="<?= Pay::url('') ?>" class="pp-brand"><svg viewBox="0 0 32 32"><rect width="32" height="32" rx="9"/><g transform="translate(6.2 6.2) scale(.7)"><circle class="lg-track" cx="14" cy="14" r="10.5"/><path class="lg-arc" d="M14 3.5a10.5 10.5 0 0 1 10.2 13"/><circle class="lg-dot" cx="24.2" cy="16.5" r="2.5"/></g></svg><span>Entrevo Pay</span></a><?php if ($ev): ?><span class="pp-ev"><?= e($ev['name']) ?></span><?php endif; ?></header>
<main class="pp-main" id="contenu">
  <div class="pp-flash"><?= render_flash() ?></div>
  <?= $content ?>
</main>
<footer class="pp-foot"><?= e((string)setting('platform_name', 'Entrevo')) ?> · paiement sécurisé · <a href="<?= url('/donnees-personnelles') ?>">Données personnelles</a></footer>
</body>
</html>
