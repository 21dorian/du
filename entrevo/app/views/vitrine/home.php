<?php
/** 4.7 : page d'accueil du site vitrine. @var array $areas, $sols, $plans, $journey, $faq, $events; int $modules; bool $signup */
$pname = (string)setting('platform_name', 'Foulo');
$p0 = $plans[0] ?? null;
?>
<section class="vt-hero vt-hero-signal">
  <svg class="vt-hero-rings" viewBox="0 0 900 900" aria-hidden="true" focusable="false">
    <circle cx="450" cy="450" r="400" class="hr-line"/><circle cx="450" cy="450" r="330" class="hr-line"/>
    <circle cx="450" cy="450" r="365" class="hr-track"/>
    <circle cx="450" cy="450" r="365" class="hr-arc" stroke-dasharray="955 2293" transform="rotate(-90 450 450)"/>
    <rect x="601" y="734" width="64" height="64" rx="12" class="hr-clip" transform="rotate(45 633 766)"/>
    <circle cx="450" cy="450" r="400" class="hr-ticks" stroke-dasharray="1.5 19.4" transform="rotate(-90 450 450)"/>
  </svg>
  <div class="vt-wrap vt-hero-grid">
    <div class="vt-hero-txt">
      <a class="vt-news" href="<?= url('/fonctionnalites/jour-j') ?>"><span>Nouveau</span>Contrôle d'accès hors ligne pour toute la soirée</a>
      <h1>Ton public, en temps réel.</h1>
      <p class="vt-lead">Billetterie, entrées et bars dans un seul outil. Chaque vente, chaque bip, chaque verre remonte à la seconde, même quand le réseau tombe.</p>
      <div class="vt-cta">
        <?php if ($signup): ?><a class="vt-btn vt-btn-lg" href="<?= url('/inscription') ?>">Créer ma billetterie</a><?php endif; ?>
        <a class="vt-btn vt-btn-lg <?= $signup ? 'vt-btn-ghost' : '' ?>" href="<?= url('/demo') ?>">Voir une démo de 20 min</a>
      </div>
      <p class="vt-proofline">Billets gratuits à 0 €. Sans engagement. Prêt en 5 minutes.</p>
    </div>
    <div class="vt-hero-live" role="img" aria-label="Exemple de suivi en direct : 1 248 personnes sur place sur 3 000, et un billet validé hors ligne">
      <div class="vt-livecard">
        <span class="vt-live"><i></i>En direct, Entrée A</span>
        <b>1 248</b><small>personnes sur place sur 3 000</small>
        <span class="vt-livebar"><i style="width:42%"></i></span>
        <span class="vt-livefoot"><span>18 entrées par minute</span><span>attente 3 min</span></span>
      </div>
      <div class="vt-okcard"><span class="vt-okring">LM</span><span><b>Léa Moreau</b><small>Pass 3 jours, validé hors ligne</small></span></div>
    </div>
  </div>
  <div class="vt-wrap vt-hero-strip">
    <div><b>Billetterie</b><span>En ligne, sur ton site et au guichet.</span></div>
    <div><b>Contrôle d'accès</b><span>Tous les billets de la soirée sur chaque téléphone.</span></div>
    <div><b>Cashless</b><span>Bars, recharges et stocks reliés aux billets.</span></div>
  </div>
  <div class="vt-wrap vt-hero-visual">
    <?= Vitrine::shot('tableau-de-bord', 'Tableau de bord organisateur : recettes, billets vendus, conversion et graphique des ventes', true) ?>
    <?= Vitrine::phone('appli-orga', 'Appli organisateur sur téléphone : jauge et ventes en direct', 'vt-hero-phone') ?>
  </div>
</section>

<section class="vt-sec" aria-labelledby="vt-cycle">
  <div class="vt-wrap">
    <header class="vt-sechead"><p class="vt-eyebrow">Un seul outil</p><h2 id="vt-cycle">Tout le cycle de ton événement</h2>
      <p>Pas de logiciels qui ne se parlent pas : les billets vendus sont ceux que l'on scanne, les bracelets cashless sont reliés aux billets, et tes chiffres sont toujours à jour.</p></header>
    <div class="vt-tabs" data-vt-tabs>
      <div class="vt-tablist" role="tablist" aria-label="Étapes"><?php foreach ($journey as $i => [$l]): ?><button type="button" role="tab" id="vt-tab-<?= $i ?>" aria-controls="vt-panel-<?= $i ?>" aria-selected="<?= $i ? 'false' : 'true' ?>" tabindex="<?= $i ? '-1' : '0' ?>"><span><?= $i + 1 ?></span><?= e($l) ?></button><?php endforeach; ?></div>
      <?php foreach ($journey as $i => [$l, $img, $txt]): ?>
        <div class="vt-tabpanel" role="tabpanel" id="vt-panel-<?= $i ?>" aria-labelledby="vt-tab-<?= $i ?>" <?= $i ? 'hidden' : '' ?>><p><?= e($txt) ?></p><?= Vitrine::shot($img, $l . ' : capture du logiciel') ?></div>
      <?php endforeach; ?>
    </div>
  </div>
</section>

<section class="vt-sec vt-sec-soft" aria-labelledby="vt-areas">
  <div class="vt-wrap">
    <header class="vt-sechead"><p class="vt-eyebrow"><?= (int)$modules ?> modules inclus</p><h2 id="vt-areas">Tout ce qu'il faut, déjà dedans</h2></header>
    <div class="vt-cards">
      <?php foreach ($areas as $k => $a): ?><a class="vt-card" href="<?= url('/fonctionnalites/' . $k) ?>"><span class="vt-ico"><?= ui_icon($a['icon'], 22) ?></span><h3><?= e($a['name']) ?></h3><p><?= e($a['short']) ?></p><span class="vt-more">Découvrir</span></a><?php endforeach; ?>
    </div>
  </div>
</section>

<section class="vt-sec" aria-labelledby="vt-sell">
  <div class="vt-wrap vt-split">
    <div><p class="vt-eyebrow">Billetterie</p><h2 id="vt-sell">Un achat en quelques secondes, sur mobile</h2>
      <p>La majorité de tes spectateurs achètent sur leur téléphone. Le parcours d'achat est pensé pour eux : pas de compte obligatoire, paiement en plusieurs fois, billets dans le Wallet.</p>
      <ul class="vt-list"><li>Page d'événement soignée, en français ou en anglais</li><li>Widget intégré à ton propre site</li><li>Tarifs par date, early bird, codes promo, prix dynamiques</li><li>Liste d'attente et bourse aux billets officielle</li></ul>
      <a class="vt-link" href="<?= url('/fonctionnalites/billetterie') ?>">Tout sur la billetterie</a></div>
    <div class="vt-phones"><?= Vitrine::phone('achat-mobile', 'Page d\'événement sur mobile avec bouton de réservation') ?><?= Vitrine::phone('scan', 'Appli de scan des billets', 'vt-phone-back') ?></div>
  </div>
</section>

<section class="vt-sec vt-sec-dark" aria-labelledby="vt-pay">
  <div class="vt-wrap">
    <header class="vt-sechead"><p class="vt-eyebrow">Foulo Pay</p><h2 id="vt-pay">Le cashless de tes bars, relié à ta billetterie</h2>
      <p>Caisse Android, bracelets ou cartes NFC, recharges en ligne, click &amp; collect, stocks et clôtures de caisse. Tu suis le chiffre d'affaires de chaque bar en direct.</p></header>
    <?= Vitrine::shot('cashless', 'Foulo Pay : chiffre d\'affaires des bars en direct, moyens de paiement et alertes de rupture') ?>
    <div class="vt-stats3"><div><b>Hors ligne</b><span>Les caisses continuent de vendre sans réseau</span></div><div><b>Temps réel</b><span>Ventes, soldes et stocks à la seconde</span></div><div><b>Traçable</b><span>Offerts, annulations et remboursements avec motif</span></div></div>
    <p class="vt-center"><a class="vt-btn vt-btn-light" href="<?= url('/fonctionnalites/cashless') ?>">Découvrir Foulo Pay</a></p>
  </div>
</section>

<section class="vt-sec" aria-labelledby="vt-door">
  <div class="vt-wrap vt-split vt-split-rev">
    <div><p class="vt-eyebrow">Jour J</p><h2 id="vt-door">Des entrées fluides, même sans réseau</h2>
      <p>Les téléphones de ton équipe deviennent des scanners. Au PC sécurité, tu vois les jauges, le débit, la file d'attente et chaque refus en temps réel.</p>
      <ul class="vt-list"><li>Scan hors ligne, douchettes, bracelets NFC</li><li>Jauges par zone, alertes à 90 % et 100 %</li><li>Messages urgents aux contrôleurs avec accusé de lecture</li><li>Main courante, vestiaire, badges, accréditations</li></ul>
      <a class="vt-link" href="<?= url('/fonctionnalites/jour-j') ?>">Tout sur le jour J</a></div>
    <?= Vitrine::shot('pc-securite', 'PC sécurité : jauges par zone, entrées et refus récents') ?>
  </div>
</section>

<section class="vt-sec vt-sec-soft" aria-labelledby="vt-for">
  <div class="vt-wrap">
    <header class="vt-sechead"><p class="vt-eyebrow">Solutions</p><h2 id="vt-for">Pensé pour ton métier</h2></header>
    <div class="vt-cards vt-cards-4">
      <?php foreach ($sols as $k => $s): ?><a class="vt-card vt-card-img" href="<?= url('/solutions/' . $k) ?>"><img src="<?= e(Vitrine::img($s['img'])) ?>" alt="" loading="lazy" width="1280" height="800"><h3><?= e($s['name']) ?></h3><p><?= e($s['lead']) ?></p><span class="vt-more">Voir la solution</span></a><?php endforeach; ?>
    </div>
  </div>
</section>

<section class="vt-sec" aria-labelledby="vt-price">
  <div class="vt-wrap vt-price-teaser">
    <div><p class="vt-eyebrow">Tarifs</p><h2 id="vt-price">Simple et transparent</h2>
      <p>Les billets gratuits ne te coûtent rien. Pour les billets payants, une commission par billet, que tu peux faire payer à l'acheteur. Pas de frais d'installation, pas de matériel imposé.</p>
      <a class="vt-btn" href="<?= url('/tarifs') ?>">Voir les tarifs</a></div>
    <?php if ($p0): ?><div class="vt-price-card"><small>À partir de</small><b><?= e(Vitrine::pct($p0['pct'])) ?> %<?= $p0['fixed'] ? ' + ' . e(money($p0['fixed'])) : '' ?></b><span>par billet payant<?= (int)$p0['monthly_price'] ? ' · ' . e(money((int)$p0['monthly_price'])) . ' par mois' : ', sans abonnement' ?></span><span class="vt-price-free">Billets gratuits : 0 €</span></div><?php endif; ?>
  </div>
</section>

<section class="vt-sec vt-sec-soft" aria-labelledby="vt-move">
  <div class="vt-wrap vt-split">
    <div><p class="vt-eyebrow">Changer de billetterie</p><h2 id="vt-move">On t'aide à passer le cap</h2>
      <p>Tes contacts et tes billets déjà vendus ailleurs s'importent : ils passent au contrôle comme les autres. On t'accompagne pour ton premier événement.</p>
      <div class="vt-cta"><a class="vt-btn" href="<?= url('/migration') ?>">Demander une migration</a><a class="vt-btn vt-btn-ghost" href="<?= url('/demo') ?>">Voir une démo en visio</a></div></div>
    <?= Vitrine::shot('participants', 'Liste des participants avec filtres et export') ?>
  </div>
</section>

<?php if ($events): ?>
<section class="vt-sec" aria-labelledby="vt-live">
  <div class="vt-wrap">
    <header class="vt-sechead"><p class="vt-eyebrow">En ce moment</p><h2 id="vt-live">Ils vendent leurs billets avec <?= e($pname) ?></h2></header>
    <div class="vt-events"><?php foreach ($events as $ev): ?><a class="vt-ev" href="<?= url('/e/' . $ev['slug']) ?>"><?php if ($ev['image']): ?><img src="<?= url($ev['image']) ?>" alt="" loading="lazy"><?php endif; ?><b><?= e($ev['name']) ?></b><small><?= e(fr_date((string)$ev['starts_at'], false)) ?><?= $ev['city'] ? ' · ' . e($ev['city']) : '' ?></small></a><?php endforeach; ?></div>
    <p class="vt-center"><a class="vt-link" href="<?= url('/evenements') ?>">Tout l'agenda</a></p>
  </div>
</section>
<?php endif; ?>

<section class="vt-sec vt-sec-soft" aria-labelledby="vt-faq">
  <div class="vt-wrap vt-narrow">
    <header class="vt-sechead"><h2 id="vt-faq">Questions fréquentes</h2></header>
    <div class="vt-faq"><?php foreach ($faq as [$q, $a]): ?><details><summary><?= e($q) ?></summary><p><?= e($a) ?></p></details><?php endforeach; ?></div>
  </div>
</section>

<section class="vt-end">
  <div class="vt-wrap"><h2>Prêt à lancer ton prochain événement ?</h2><p>Crée ta billetterie en cinq minutes, ou montre-nous ton projet en visio.</p>
    <div class="vt-cta vt-center"><?php if ($signup): ?><a class="vt-btn vt-btn-lg vt-btn-light" href="<?= url('/inscription') ?>">Créer ma billetterie</a><?php endif; ?><a class="vt-btn vt-btn-lg <?= $signup ? 'vt-btn-outline-light' : 'vt-btn-light' ?>" href="<?= url('/demo') ?>">Demander une démo</a></div></div>
</section>
