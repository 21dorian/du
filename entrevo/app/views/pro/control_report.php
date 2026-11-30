<?php /** 4.8 : rapport de contrôle. @var array $ev, $tot, $res, $perAp, $perRate, $perDev, $curve, $conflicts */
$base = '/pro/evenements/' . $ev['id'] . '/controle/rapport';
$sold = (int)$tot['sold']; $came = (int)$tot['came']; $pct = $sold ? round($came / $sold * 100) : 0;
$ko = 0; foreach ($res as $r) if (!in_array($r['result'], ['ok', 'exit'], true)) $ko += (int)$r['n'];
$mx = 1; foreach ($curve as $c) $mx = max($mx, (int)$c['n']);
?>
<div class="page-head"><div><p class="muted u-mt0">Tout ce qui s'est passé aux portes : entrées, refus, postes, appareils, doublons hors ligne.</p></div>
  <div class="row"><a class="btn btn-light btn-sm" href="<?= url($base, ['export' => 'participation']) ?>">Participation (CSV)</a><a class="btn btn-light btn-sm" href="<?= url($base, ['export' => 'scans']) ?>">Historique des scans (CSV)</a><?php if ($conflicts): ?><a class="btn btn-light btn-sm" href="<?= url($base, ['export' => 'doublons']) ?>">Doublons (CSV)</a><?php endif; ?></div></div>
<div class="kpis">
  <div class="kpi"><small>Entrés</small><b><?= $came ?></b><div class="sub"><?= $pct ?> % des <?= $sold ?> billets</div></div>
  <div class="kpi"><small>Sur place</small><b><?= (int)$tot['inside'] ?></b><div class="sub">à l'instant</div></div>
  <div class="kpi"><small>Refus</small><b><?= $ko ?></b><div class="sub">tous motifs confondus</div></div>
  <div class="kpi"><small>Doublons hors ligne</small><b><?= count($conflicts) ?></b><div class="sub">billets entrés sur deux appareils</div></div>
</div>
<div class="card"><div class="card-head"><h2>Arrivées par quart d'heure</h2></div>
  <?php if (!$curve): ?><p class="muted">Pas encore d'entrée.</p><?php else: ?>
  <div class="cr-chart" role="img" aria-label="Entrées par quart d'heure, maximum <?= (int)$mx ?>"><?php foreach ($curve as $c): ?><div class="cr-col" title="<?= e($c['label']) ?> : <?= (int)$c['n'] ?> entrée(s)"><i style="height:<?= max(2, round((int)$c['n'] / $mx * 100)) ?>%"></i><small><?= e(substr($c['label'], 6)) ?></small></div><?php endforeach; ?></div>
  <?php endif; ?></div>
<div class="grid2 mt">
  <div class="card table-card"><div class="card-head"><h2>Par poste</h2></div><div class="table-wrap"><table class="table"><thead><tr><th>Poste</th><th class="num">Entrées</th><th class="num">Sorties</th><th class="num">Refus</th></tr></thead><tbody>
    <?php foreach ($perAp as $a): ?><tr><td><?= e($a['name']) ?></td><td class="num"><?= (int)$a['ok'] ?></td><td class="num"><?= (int)$a['ex'] ?: '—' ?></td><td class="num"><?= (int)$a['ko'] ?: '—' ?></td></tr><?php endforeach; ?>
    <?php if (!$perAp): ?><tr><td colspan="4" class="empty">Aucun passage.</td></tr><?php endif; ?></tbody></table></div></div>
  <div class="card table-card"><div class="card-head"><h2>Par tarif</h2></div><div class="table-wrap"><table class="table"><thead><tr><th>Tarif</th><th class="num">Billets</th><th class="num">Venus</th><th>Taux</th></tr></thead><tbody>
    <?php foreach ($perRate as $r): $p = $r['sold'] ? round($r['came'] / $r['sold'] * 100) : 0; ?><tr><td><?= e($r['name']) ?></td><td class="num"><?= (int)$r['sold'] ?></td><td class="num"><?= (int)$r['came'] ?></td><td><div class="bar-track"><i style="width:<?= $p ?>%"></i></div><small class="muted"><?= $p ?> %</small></td></tr><?php endforeach; ?></tbody></table></div></div>
</div>
<div class="grid2 mt">
  <div class="card table-card"><div class="card-head"><h2>Refus par motif</h2></div><div class="table-wrap"><table class="table"><tbody>
    <?php $any = false; foreach ($res as $r): if (in_array($r['result'], ['ok', 'exit'], true)) continue; $any = true; ?><tr><td><?= e(Tickets::LABELS[$r['result']] ?? $r['result']) ?></td><td class="num"><?= (int)$r['n'] ?></td></tr><?php endforeach; ?>
    <?php if (!$any): ?><tr><td class="empty">Aucun refus.</td></tr><?php endif; ?></tbody></table></div></div>
  <div class="card table-card"><div class="card-head"><h2>Par appareil et opérateur</h2></div><div class="table-wrap"><table class="table"><thead><tr><th>Appareil</th><th class="num">Entrées</th><th class="num">Refus</th><th class="num">Hors ligne</th><th>Période</th></tr></thead><tbody>
    <?php foreach ($perDev as $d): ?><tr><td><b><?= e($d['name']) ?></b><?= $d['who'] ? '<br><small class="muted">' . e($d['who']) . '</small>' : '' ?></td><td class="num"><?= (int)$d['ok'] ?></td><td class="num"><?= (int)$d['ko'] ?: '—' ?></td><td class="num"><?= (int)$d['offline'] ?: '—' ?></td><td><small><?= e(substr((string)$d['first'], 11, 5)) ?> → <?= e(substr((string)$d['last'], 11, 5)) ?></small></td></tr><?php endforeach; ?>
    <?php if (!$perDev): ?><tr><td colspan="5" class="empty">Aucun passage.</td></tr><?php endif; ?></tbody></table></div></div>
</div>
<div class="card table-card mt"><div class="card-head"><h2>Doublons hors ligne</h2><span class="grow"></span><small class="muted">Billets acceptés par un appareil sans réseau alors qu'ils étaient déjà entrés ailleurs (capture d'écran partagée, billet photocopié…)</small></div>
  <div class="table-wrap"><table class="table"><thead><tr><th>Porteur</th><th>Entré à</th><th>Déjà entré à</th></tr></thead><tbody>
  <?php foreach ($conflicts as $c): ?><tr><td><b><?= e((string)$c['holder'] ?: $c['code']) ?></b><br><small class="muted mono"><?= e($c['code']) ?><?= $c['rate_name'] ? ' · ' . e($c['rate_name']) : '' ?></small></td>
    <td><?= e(substr((string)$c['scanned_at'], 11, 5)) ?><br><small class="muted"><?= e(trim(($c['ap_name'] ?? '') . ' · ' . ($c['device_name'] ?: $c['device']), ' ·')) ?></small></td>
    <td><?= e(substr((string)$c['first_at'], 11, 5)) ?><br><small class="muted"><?= e(trim(($c['first_ap'] ?? '') . ' · ' . ($c['first_device'] ?? ''), ' ·')) ?></small></td></tr><?php endforeach; ?>
  <?php if (!$conflicts): ?><tr><td colspan="3" class="empty">Aucun doublon : chaque billet n'est entré qu'une fois.</td></tr><?php endif; ?></tbody></table></div></div>
