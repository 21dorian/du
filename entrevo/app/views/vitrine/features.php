<?php /** @var array $areas, $cats; int $modules */ ?>
<section class="vt-pagehead"><div class="vt-wrap vt-narrow vt-center">
  <p class="vt-eyebrow"><?= (int)$modules ?> modules inclus</p><h1>Toutes les fonctionnalités</h1>
  <p class="vt-lead">De la mise en vente au bilan, chaque étape de ton événement est couverte. Tout est inclus, sans module payant caché.</p></div></section>
<section class="vt-sec vt-sec-tight"><div class="vt-wrap">
  <div class="vt-cards"><?php foreach ($areas as $k => $a): ?><a class="vt-card" href="<?= url('/fonctionnalites/' . $k) ?>"><span class="vt-ico"><?= ui_icon($a['icon'], 22) ?></span><h2 class="vt-h3"><?= e($a['name']) ?></h2><p><?= e($a['short']) ?></p><span class="vt-more">Découvrir</span></a><?php endforeach; ?></div>
</div></section>
<section class="vt-sec vt-sec-soft"><div class="vt-wrap">
  <header class="vt-sechead"><h2>Le catalogue complet</h2><p>Chaque module ci-dessous est disponible aujourd'hui dans l'espace organisateur.</p></header>
  <div class="vt-catalog"><?php foreach ($cats as $cat => [$label, $mods]): if (!$mods) continue; ?>
    <div class="vt-catgroup"><h3><?= e($label) ?></h3><ul><?php foreach ($mods as $m): ?><li><b><?= e($m['name']) ?></b><span><?= e($m['pitch'] ?? '') ?></span></li><?php endforeach; ?></ul></div>
  <?php endforeach; ?></div>
</div></section>
<?= view('vitrine/_end') ?>
