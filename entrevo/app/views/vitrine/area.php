<?php /** @var array $a, $mods, $areas; string $key */ $phones = ['appli-orga', 'achat-mobile', 'scan']; ?>
<section class="vt-pagehead"><div class="vt-wrap vt-narrow vt-center">
  <p class="vt-eyebrow"><a href="<?= url('/fonctionnalites') ?>">Fonctionnalités</a></p><h1><?= e($a['name']) ?></h1>
  <p class="vt-lead"><?= e($a['lead']) ?></p>
  <div class="vt-cta vt-center"><?php if (setting('signup_open') === '1'): ?><a class="vt-btn" href="<?= url('/inscription') ?>">Essayer gratuitement</a><?php endif; ?><a class="vt-btn vt-btn-ghost" href="<?= url('/demo') ?>">Demander une démo</a></div></div>
  <div class="vt-wrap vt-pagehead-visual"><?= in_array($a['img'], $phones, true) ? '<div class="vt-phones vt-phones-center">' . Vitrine::phone($a['img'], $a['name']) . '</div>' : Vitrine::shot($a['img'], $a['name'] . ' : capture du logiciel', true) ?></div></section>
<?php foreach ($a['blocks'] as $i => [$t, $img, $points]): ?>
<section class="vt-sec <?= $i % 2 ? 'vt-sec-soft' : '' ?>"><div class="vt-wrap vt-split <?= $i % 2 ? 'vt-split-rev' : '' ?>">
  <div><h2><?= e($t) ?></h2><ul class="vt-list"><?php foreach ($points as $pt): ?><li><?= e($pt) ?></li><?php endforeach; ?></ul></div>
  <?= in_array($img, $phones, true) ? '<div class="vt-phones">' . Vitrine::phone($img, $t) . '</div>' : Vitrine::shot($img, $t . ' : capture du logiciel') ?>
</div></section>
<?php endforeach; ?>
<?php if ($mods): ?><section class="vt-sec"><div class="vt-wrap"><header class="vt-sechead"><h2>Les modules inclus</h2></header>
  <div class="vt-modgrid"><?php foreach ($mods as $m): ?><div class="vt-mod"><b><?= e($m['name']) ?></b><span><?= e($m['pitch'] ?? '') ?></span></div><?php endforeach; ?></div></div></section><?php endif; ?>
<section class="vt-sec vt-sec-soft"><div class="vt-wrap"><header class="vt-sechead"><h2>Et aussi</h2></header>
  <div class="vt-cards"><?php foreach ($areas as $k => $o): if ($k === $key) continue; ?><a class="vt-card" href="<?= url('/fonctionnalites/' . $k) ?>"><span class="vt-ico"><?= ui_icon($o['icon'], 22) ?></span><h3><?= e($o['name']) ?></h3><p><?= e($o['short']) ?></p></a><?php endforeach; ?></div></div></section>
<?= view('vitrine/_end') ?>
