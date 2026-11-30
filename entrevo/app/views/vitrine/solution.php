<?php /** @var array $s, $areas, $sols; string $key */ ?>
<section class="vt-pagehead"><div class="vt-wrap vt-narrow vt-center">
  <p class="vt-eyebrow">Solutions</p><h1><?= e($s['title']) ?></h1><p class="vt-lead"><?= e($s['lead']) ?></p>
  <div class="vt-cta vt-center"><a class="vt-btn" href="<?= url('/demo') ?>">Demander une démo</a><a class="vt-btn vt-btn-ghost" href="<?= url('/tarifs') ?>">Voir les tarifs</a></div></div>
  <div class="vt-wrap vt-pagehead-visual"><?= Vitrine::shot($s['img'], $s['title'], true) ?></div></section>
<section class="vt-sec vt-sec-soft"><div class="vt-wrap"><header class="vt-sechead"><h2>Ce qui change pour toi</h2></header>
  <div class="vt-pains"><?php foreach ($s['pains'] as [$pb, $sol]): ?><div class="vt-pain"><h3><?= e($pb) ?></h3><p><?= e($sol) ?></p></div><?php endforeach; ?></div></div></section>
<section class="vt-sec"><div class="vt-wrap"><header class="vt-sechead"><h2>Les fonctionnalités clés</h2></header>
  <div class="vt-cards vt-cards-4"><?php foreach ($s['areas'] as $k): $a = $areas[$k]; ?><a class="vt-card" href="<?= url('/fonctionnalites/' . $k) ?>"><span class="vt-ico"><?= ui_icon($a['icon'], 22) ?></span><h3><?= e($a['name']) ?></h3><p><?= e($a['short']) ?></p><span class="vt-more">Découvrir</span></a><?php endforeach; ?></div></div></section>
<section class="vt-sec vt-sec-soft"><div class="vt-wrap"><header class="vt-sechead"><h2>Les autres solutions</h2></header>
  <div class="vt-chips"><?php foreach ($sols as $k => $o): if ($k === $key) continue; ?><a class="vt-chip" href="<?= url('/solutions/' . $k) ?>"><?= e($o['name']) ?></a><?php endforeach; ?></div></div></section>
<?= view('vitrine/_end') ?>
