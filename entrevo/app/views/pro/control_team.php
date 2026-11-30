<?php /** 4.8 : équipe de contrôle. @var array $ev, $ops, $devices, $aps; int $total */
$apName = array_column($aps, 'name', 'id');
$opForm = function (?array $o) use ($aps) {
    $p = ($o ?? []) + ['id' => 0, 'name' => '', 'ap_ids' => '', 'can_search' => 1, 'can_exit' => 1, 'event_id' => 1];
    $sel = array_map('intval', array_filter(explode(',', (string)$p['ap_ids'])));
    ob_start(); ?>
  <form method="post" class="stack"><?= csrf_field() ?><input type="hidden" name="action" value="<?= $o ? 'save' : 'add' ?>"><input type="hidden" name="op_id" value="<?= (int)$p['id'] ?>">
    <div class="field mb0"><label for="opn-<?= (int)$p['id'] ?>">Nom</label><input id="opn-<?= (int)$p['id'] ?>" name="name" required maxlength="80" value="<?= e($p['name']) ?>" placeholder="Entrée A, Marie, Équipe sécurité…"></div>
    <?php if ($aps): ?><div class="field mb0"><span class="label-like">Postes autorisés</span><div class="row"><?php foreach ($aps as $a): ?><label class="check"><input type="checkbox" name="ap_ids[]" value="<?= (int)$a['id'] ?>" <?= in_array((int)$a['id'], $sel, true) ? 'checked' : '' ?>> <?= e($a['name']) ?></label><?php endforeach; ?></div><small>Aucun coché = tous les postes.</small></div><?php endif; ?>
    <div class="row"><label class="check"><input type="checkbox" name="can_search" value="1" <?= $p['can_search'] ? 'checked' : '' ?>> Recherche par nom et entrée manuelle</label>
      <label class="check"><input type="checkbox" name="can_exit" value="1" <?= $p['can_exit'] ? 'checked' : '' ?>> Peut enregistrer des sorties</label>
      <label class="check"><input type="checkbox" name="scope" value="all" <?= $o && $p['event_id'] === null ? 'checked' : '' ?>> Valable sur tous mes événements</label></div>
    <div><button class="btn btn-sm"><?= $o ? 'Enregistrer' : 'Créer l\'opérateur' ?></button></div>
  </form>
<?php return ob_get_clean(); }; ?>
<div class="page-head"><div><p class="muted u-mt0">Les opérateurs se connectent à l'appli de scan avec un <b>code</b> ou un <b>QR code</b>, sans compte ni mot de passe de l'organisation. Chaque appareil télécharge les billets pour toute la soirée et fonctionne hors ligne.</p></div>
  <div class="row"><a class="btn btn-light btn-sm" href="<?= url('/pro/evenements/' . $ev['id'] . '/controle/equipe', ['imprimer' => 1]) ?>" target="_blank">Imprimer les badges opérateurs</a><a class="btn btn-sm" href="<?= url('/pro/evenements/' . $ev['id'] . '/controle/rapport') ?>">Rapport de contrôle</a></div></div>

<div class="card table-card"><div class="card-head"><h2>Opérateurs</h2></div>
  <?php if (!$ops): ?><p class="muted ch-empty">Aucun opérateur : crée le premier ci-dessous.</p><?php else: ?>
  <div class="table-wrap"><table class="table"><thead><tr><th>Opérateur</th><th>Code</th><th>Postes</th><th>Droits</th><th class="num">Entrées</th><th>Dernière connexion</th><th></th></tr></thead><tbody>
  <?php foreach ($ops as $o): $ids = array_filter(explode(',', (string)$o['ap_ids'])); ?>
    <tr class="<?= $o['active'] ? '' : 'muted' ?>"><td><b><?= e($o['name']) ?></b><?= $o['event_id'] === null ? '<br><small class="muted">tous les événements</small>' : '' ?><?= $o['active'] ? '' : '<br><small>désactivé</small>' ?></td>
      <td><details class="menu"><summary class="btn btn-sm btn-light mono"><?= e($o['code']) ?></summary><div class="menu-list op-qr"><?= Qr::svg(abs_url('/scan', ['op' => $o['code']]), 180) ?><small class="muted">À scanner avec l'appareil photo du téléphone</small></div></details></td>
      <td><?= $ids ? e(implode(', ', array_map(fn($i) => $apName[(int)$i] ?? '?', $ids))) : 'Tous' ?></td>
      <td><small><?= $o['can_search'] ? 'Recherche' : 'Scan seul' ?><?= $o['can_exit'] ? ' · sorties' : '' ?></small></td>
      <td class="num"><?= (int)$o['n_ok'] ?></td><td><small><?= $o['last_used_at'] ? e(short_date($o['last_used_at'])) : 'jamais' ?></small></td>
      <td class="right"><details class="menu"><summary class="btn btn-sm btn-ghost">Gérer</summary><div class="menu-list"><?= $opForm($o) ?>
        <form method="post" class="ch-actions"><?= csrf_field() ?><input type="hidden" name="op_id" value="<?= (int)$o['id'] ?>"><button class="linklike" name="action" value="toggle"><?= $o['active'] ? 'Désactiver' : 'Réactiver' ?></button><button class="linklike" name="action" value="newcode" data-confirm="Générer un nouveau code ? L'ancien ne fonctionnera plus.">Nouveau code</button><button class="linklike u-red" name="action" value="delete" data-confirm="Supprimer cet opérateur ?">Supprimer</button></form></div></details></td></tr>
  <?php endforeach; ?></tbody></table></div><?php endif; ?>
</div>
<div class="card mt"><h2>Nouvel opérateur</h2><?= $opForm(null) ?></div>

<div class="card table-card mt"><div class="card-head"><h2>Appareils</h2><span class="grow"></span><small class="muted"><?= (int)$total ?> billets à télécharger par appareil</small></div>
  <?php if (!$devices): ?><p class="muted ch-empty">Aucun appareil n'a encore ouvert cet événement.</p><?php else: ?>
  <div class="table-wrap"><table class="table"><thead><tr><th>Appareil</th><th>Poste</th><th>Billets hors ligne</th><th class="num">À envoyer</th><th>Batterie</th><th>Vu</th><th></th></tr></thead><tbody>
  <?php foreach ($devices as $d): $fresh = strtotime((string)$d['last_seen']) > time() - 120; $full = $d['tickets'] !== null && (int)$d['tickets'] >= $total; ?>
    <tr><td><b><?= e($d['name'] ?: $d['device']) ?></b><br><small class="muted"><?= e($d['op_name'] ?: ($d['user_name'] ?: '')) ?><?= $d['app_v'] ? ' · v' . e($d['app_v']) : '' ?></small></td>
      <td><?= e((string)$d['ap_name']) ?: '—' ?><br><small class="muted"><?= $d['direction'] === 'out' ? 'sorties' : 'entrées' ?></small></td>
      <td><span class="ch-state <?= $d['tickets'] === null ? '' : ($full ? 'ok' : 'warn') ?>"><?= $d['tickets'] === null ? 'inconnu' : (int)$d['tickets'] . ' / ' . (int)$total ?></span><?= $d['data_at'] ? '<br><small class="muted">chargés le ' . e(short_date($d['data_at'])) . '</small>' : '' ?></td>
      <td class="num"><?= (int)$d['pending'] ?: '—' ?></td><td><?= $d['battery'] !== null ? (int)$d['battery'] . ' %' : '—' ?></td>
      <td><span class="ch-state <?= $fresh ? 'ok' : '' ?>"><?= $fresh ? 'en ligne' : e(short_date((string)$d['last_seen'])) ?></span><?= $d['wipe_at'] && !$d['wiped_at'] ? '<br><small class="u-red">effacement en attente</small>' : ($d['wiped_at'] ? '<br><small class="muted">effacé le ' . e(short_date($d['wiped_at'])) . '</small>' : '') ?></td>
      <td class="right"><form method="post" class="ch-actions"><?= csrf_field() ?><input type="hidden" name="device" value="<?= e($d['device']) ?>">
        <?php if ($d['revoked']): ?><button class="btn btn-sm btn-light" name="action" value="restore">Autoriser</button><?php else: ?>
        <button class="btn btn-sm btn-light" name="action" value="wipe" data-confirm="Effacer les billets de cet appareil à distance ? Les passages en attente sont envoyés avant.">Effacer</button>
        <button class="btn btn-sm btn-ghost u-red" name="action" value="revoke" data-confirm="Déconnecter cet appareil (perdu, volé) et effacer ses données ?">Déconnecter</button><?php endif; ?></form></td></tr>
  <?php endforeach; ?></tbody></table></div><?php endif; ?>
</div>
