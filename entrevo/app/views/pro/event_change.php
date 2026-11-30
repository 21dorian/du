<?php
/** 4.5 : annuler ou reporter. @var array $ev, $sessions, $scopes, $rows, $history, $others; ?array $running, $show, $stats; string $filter */
$base = '/pro/evenements/' . $ev['id'] . '/annuler-reporter';
$stateLbl = ['todo' => ['À traiter', ''], 'busy' => ['En cours', ''], 'waiting' => ['Attend son choix', 'warn'], 'done' => ['Traité', 'ok'], 'error' => ['Erreur', 'bad']];
$byLbl = ['buyer' => 'par l\'acheteur', 'orga' => 'par l\'organisation', 'auto' => 'par défaut'];
?>
<?php if ($show): $c = $show; $pct = $stats['total'] ? (int)round($stats['done'] / $stats['total'] * 100) : 100; $opts = array_filter(explode(',', (string)$c['options'])); ?>
<div class="page-head"><div><p class="muted u-mt0"><?= e(EventChange::label($c, $ev)) ?> · lancé le <?= e(fr_date((string)$c['created_at'])) ?> · <?= e(EventChange::POLICIES[$c['kind']][$c['policy']] ?? $c['policy']) ?><?= $c['deadline'] ? ' · choix jusqu\'au ' . e(fr_date((string)$c['deadline'])) : '' ?></p></div>
  <div class="row"><a class="btn btn-light btn-sm" href="<?= url($base . '/' . $c['id'] . '.csv') ?>">Exporter (CSV)</a><?php if (!$running): ?><a class="btn btn-sm" href="<?= url($base) ?>">Nouvelle annulation ou report</a><?php endif; ?></div></div>

<div class="kpis">
  <div class="kpi"><small>Commandes</small><b><?= (int)$stats['total'] ?></b><div class="sub"><?= $c['status'] === 'done' ? 'Terminé le ' . e(short_date((string)$c['finished_at'])) : 'En cours' ?></div></div>
  <div class="kpi"><small>Traitées</small><b><?= (int)$stats['done'] ?></b><div class="sub"><?= $pct ?> %<?= $stats['buyer'] ? ' · ' . (int)$stats['buyer'] . ' choix d\'acheteurs' : '' ?></div></div>
  <div class="kpi"><small>Attendent leur choix</small><b><?= (int)$stats['waiting'] ?></b><div class="sub"><?= $c['deadline'] ? 'Défaut : ' . e(mb_strtolower(EventChange::CHOICES[$c['default_choice']] ?? '')) : '—' ?></div></div>
  <div class="kpi"><small>Remboursé · avoirs</small><b><?= e(money((int)$stats['refunded'])) ?></b><div class="sub"><?= e(money((int)$stats['credited'])) ?> en avoirs</div></div>
</div>
<div class="card ch-progress" role="group" aria-label="Avancement">
  <div class="bar-track"><i style="width:<?= $pct ?>%"></i></div>
  <div class="row u-mt12">
    <?php foreach ($stats['by'] as $k => $n): ?><span class="chip"><?= e(EventChange::CHOICES[$k] ?? ($k === 'none' ? 'Gratuits annulés' : $k)) ?> · <?= (int)$n ?></span><?php endforeach; ?>
    <?php if ($stats['errors']): ?><span class="chip ch-bad"><?= (int)$stats['errors'] ?> en erreur</span><?php endif; ?>
    <span class="grow"></span>
    <?php if ($running): ?>
      <form method="post" class="ch-actions"><?= csrf_field() ?><?php if ($stats['todo']): ?><button class="btn btn-sm" name="action" value="process">Traiter maintenant (<?= (int)$stats['todo'] ?>)</button><?php endif; ?>
        <?php if ($stats['errors']): ?><button class="btn btn-sm btn-light" name="action" value="retry">Réessayer les erreurs</button><?php endif; ?>
        <?php if ($stats['waiting']): ?><button class="btn btn-sm btn-light" name="action" value="remind" data-confirm="Renvoyer l'e-mail de choix aux <?= (int)$stats['waiting'] ?> acheteur(s) qui n'ont pas répondu ?">Relancer les indécis</button>
          <button class="btn btn-sm btn-ghost" name="action" value="close" data-confirm="Appliquer tout de suite le choix par défaut (<?= e(mb_strtolower(EventChange::CHOICES[$c['default_choice']] ?? '')) ?>) aux <?= (int)$stats['waiting'] ?> commande(s) sans réponse ?">Clore les choix maintenant</button><?php endif; ?></form>
    <?php endif; ?>
  </div>
  <?php if ($running && $stats['todo']): ?><p class="muted u-m0 u-mt12 u-fs13">Le reste est traité automatiquement par lots, toutes les minutes environ (tâches de fond).</p><?php endif; ?>
</div>

<div class="card table-card">
  <div class="card-head"><h2>Commande par commande</h2><span class="grow"></span>
    <nav class="row" aria-label="Filtrer"><?php foreach (['' => 'Toutes', 'waiting' => 'En attente', 'error' => 'Erreurs', 'done' => 'Traitées'] as $k => $l): ?><a class="chip <?= $filter === $k ? 'on' : '' ?>" href="<?= url($base, array_filter(['etat' => $k, 'suivi' => $running ? null : $c['id']])) ?>"><?= e($l) ?></a><?php endforeach; ?></nav></div>
  <?php if (!$rows): ?><p class="muted ch-empty">Rien ici.</p><?php else: ?>
  <div class="table-wrap"><table class="table"><thead><tr><th>Commande</th><th>Acheteur</th><th>État</th><th>Choix</th><th class="num">Montant</th><th>Détail</th><th></th></tr></thead><tbody>
  <?php foreach ($rows as $r): [$sl, $sc] = $stateLbl[$r['state']] ?? [$r['state'], '']; ?>
    <tr><td><a href="<?= url('/pro/commandes/' . $r['order_id']) ?>"><b><?= e($r['ref']) ?></b></a></td>
      <td><?= e(trim($r['first_name'] . ' ' . $r['last_name'])) ?><br><small class="muted"><?= e((string)$r['email']) ?></small></td>
      <td><span class="ch-state <?= $sc ?>"><?= e($sl) ?></span></td>
      <td><?= $r['choice'] ? e(EventChange::CHOICES[$r['choice']] ?? ($r['choice'] === 'none' ? 'Annulés (gratuits)' : $r['choice'])) . '<br><small class="muted">' . e($byLbl[$r['chosen_by']] ?? '') . '</small>' : '—' ?></td>
      <td class="num"><?= $r['amount'] ? e(money((int)$r['amount'])) : '—' ?></td>
      <td><small><?= e((string)$r['result']) ?></small></td>
      <td><?php if ($running && in_array($r['state'], ['waiting', 'error'], true)): ?>
        <details class="menu"><summary class="btn btn-sm btn-light">Choisir pour lui</summary><div class="menu-list">
          <form method="post" class="stack"><?= csrf_field() ?><input type="hidden" name="action" value="apply"><input type="hidden" name="row_id" value="<?= (int)$r['id'] ?>">
            <div class="field mb0"><label for="ch-<?= (int)$r['id'] ?>">Solution</label><select id="ch-<?= (int)$r['id'] ?>" name="choice"><?php foreach (array_unique(array_merge($opts, [$c['policy'] !== 'choice' ? $c['policy'] : $c['default_choice']])) as $k): ?><option value="<?= e($k) ?>"><?= e(EventChange::CHOICES[$k] ?? $k) ?></option><?php endforeach; ?></select></div>
            <?php if ($others && in_array('exchange', $opts, true)): ?><div class="field mb0"><label for="tg-<?= (int)$r['id'] ?>">Nouvelle date (si changement)</label><select id="tg-<?= (int)$r['id'] ?>" name="target"><?php foreach ($others as $s): ?><option value="<?= (int)$s['id'] ?>"><?= e(fr_date($s['starts_at'])) ?></option><?php endforeach; ?></select></div><?php endif; ?>
            <button class="btn btn-sm">Appliquer</button></form></div></details>
      <?php endif; ?></td></tr>
  <?php endforeach; ?></tbody></table></div><?php endif; ?>
</div>
<?php endif; ?>

<?php if (!$running): $p0 = $scopes[0]['p']; ?>
<?php if (!$show): ?><div class="page-head"><div><p class="muted u-mt0">Annule ou reporte tout l'événement<?= $sessions ? ' ou une seule date' : '' ?> : les acheteurs sont prévenus par e-mail, remboursés, reçoivent un avoir ou choisissent eux-mêmes. Tout est tracé, commande par commande.</p></div></div><?php endif; ?>

<form method="post" class="card stack ch-form" id="assistant"><?= csrf_field() ?><input type="hidden" name="action" value="start">
  <h2><?= $show ? 'Nouvelle annulation ou nouveau report' : 'Que se passe-t-il ?' ?></h2>
  <div class="ch-kinds" role="radiogroup" aria-label="Type de changement">
    <label class="ch-kind"><input type="radio" name="kind" value="cancel" required><span><b>Annuler</b><small>L'événement<?= $sessions ? ' ou la date' : '' ?> n'aura pas lieu : billets annulés, remboursement ou avoir.</small></span></label>
    <label class="ch-kind"><input type="radio" name="kind" value="postpone"><span><b>Reporter</b><small>Nouvelle date<?= $sessions ? ' pour une séance' : '' ?> : les billets restent valables, mêmes QR codes.</small></span></label>
  </div>

  <div class="field mb0"><label for="ch-scope">Ce qui est concerné</label>
    <select id="ch-scope" name="session_id"><?php foreach ($scopes as $sid => $sc): $p = $sc['p']; ?><option value="<?= (int)$sid ?>"><?= e($sc['label']) ?> — <?= (int)$p['orders'] ?> commande(s), <?= (int)$p['tickets'] ?> billet(s), <?= e(money((int)$p['amount'])) ?></option><?php endforeach; ?></select>
    <?php if ($sessions): ?><small>Un report concerne une date précise. Une annulation peut viser tout l'événement ou une seule date.</small><?php endif; ?></div>

  <dl class="kv ch-preview" aria-label="Aperçu pour tout l'événement">
    <dt>Commandes payées</dt><dd><b><?= (int)$p0['orders'] ?></b> (<?= (int)$p0['tickets'] ?> billets<?= $p0['free'] ? ', dont ' . (int)$p0['free'] . ' gratuites ou offertes' : '' ?>)</dd>
    <dt>Montant en jeu</dt><dd><b><?= e(money((int)$p0['amount'])) ?></b><?= $p0['fees'] ? ' dont ' . e(money((int)$p0['fees'])) . ' de frais de service' : '' ?> · <?= (int)$p0['online'] ?> paiement(s) en ligne, remboursés automatiquement chez le prestataire</dd>
    <?php if ($p0['pending']): ?><dt>Non payées</dt><dd><?= (int)$p0['pending'] ?> commande(s) en attente ou réservations : annulées, places libérées</dd><?php endif; ?>
  </dl>

  <fieldset class="cancel-set" data-show-if="kind=postpone"><legend>Nouvelle date</legend>
    <div class="grid3"><div class="field mb0"><label for="ch-nd">Date</label><input id="ch-nd" type="date" name="new_date" min="<?= date('Y-m-d') ?>"></div>
      <div class="field mb0"><label for="ch-nt">Heure</label><input id="ch-nt" type="time" name="new_time" value="<?= e(date('H:i', strtotime((string)$ev['starts_at']))) ?>"></div>
      <div class="field mb0"><label for="ch-nv">Nouveau lieu <small class="muted">(si changement)</small></label><input id="ch-nv" name="new_venue" maxlength="190" placeholder="<?= e((string)$ev['venue']) ?>"></div></div>
    <small class="muted">La fin est décalée d'autant. Les billets sont renvoyés à jour.</small>
  </fieldset>

  <fieldset class="cancel-set" data-show-if="kind=cancel"><legend>Et les billets ?</legend>
    <?php foreach (EventChange::POLICIES['cancel'] as $k => $l): ?><label class="check"><input type="radio" name="policy_cancel" value="<?= $k ?>" <?= $k === 'choice' ? 'checked' : '' ?>> <?= e($l) ?></label><?php endforeach; ?>
    <div data-show-if="policy_cancel=choice" class="stack u-mt12">
      <div class="row"><span class="muted">Possibilités proposées :</span>
        <label class="check"><input type="checkbox" name="options_cancel[]" value="refund" checked> Remboursement</label>
        <label class="check"><input type="checkbox" name="options_cancel[]" value="credit" checked> Avoir</label>
        <?php if (count($sessions) > 1): ?><label class="check"><input type="checkbox" name="options_cancel[]" value="exchange" checked> Autre date <small class="muted">(annulation d'une date)</small></label><?php endif; ?></div>
      <div class="field mb0"><label for="ch-dc">Sans réponse à l'échéance</label><select id="ch-dc" name="default_cancel"><option value="refund">Rembourser</option><option value="credit">Émettre un avoir</option></select></div>
    </div>
  </fieldset>

  <fieldset class="cancel-set" data-show-if="kind=postpone"><legend>Et les billets ?</legend>
    <?php foreach (EventChange::POLICIES['postpone'] as $k => $l): ?><label class="check"><input type="radio" name="policy_postpone" value="<?= $k ?>" <?= $k === 'choice' ? 'checked' : '' ?>> <?= e($l) ?></label><?php endforeach; ?>
    <div data-show-if="policy_postpone=choice" class="stack u-mt12">
      <div class="row"><span class="muted">En plus de garder ses billets :</span>
        <label class="check"><input type="checkbox" name="options_postpone[]" value="refund" checked> Remboursement</label>
        <label class="check"><input type="checkbox" name="options_postpone[]" value="credit" checked> Avoir</label></div>
      <input type="hidden" name="default_postpone" value="keep"><small class="muted">Sans réponse à l'échéance, les billets sont conservés pour la nouvelle date.</small>
    </div>
  </fieldset>

  <div class="grid3">
    <div class="field mb0"><label for="ch-dl">Date limite pour choisir</label><input id="ch-dl" type="date" name="deadline" value="<?= date('Y-m-d', strtotime('+14 days')) ?>" min="<?= date('Y-m-d', strtotime('+1 day')) ?>"><small>Relance automatique 3 jours avant.</small></div>
    <div class="field mb0"><label for="ch-bo">Bonus sur l'avoir</label><div class="input-suffix"><input id="ch-bo" type="number" name="bonus_pct" min="0" max="50" value="0"><span>%</span></div><small>Ex. 10 % pour encourager l'avoir.</small></div>
    <div class="field mb0"><span class="ch-lbl">Frais de service</span><label class="check"><input type="checkbox" name="refund_fees" value="1" checked> Les rembourser aussi</label></div>
  </div>

  <div class="field mb0"><label for="ch-re">Raison, telle que les acheteurs la liront</label><input id="ch-re" name="reason" required maxlength="190" list="ch-reasons" placeholder="Alerte météo, artiste malade…"><datalist id="ch-reasons"><option value="Alerte météo"><option value="Artiste malade ou empêché"><option value="Décision préfectorale"><option value="Problème technique sur le lieu"><option value="Nombre de participants insuffisant"></datalist></div>
  <div class="field mb0"><label for="ch-ms">Message aux acheteurs <small class="muted">(facultatif)</small></label><textarea id="ch-ms" name="message" rows="4" placeholder="Un mot d'excuse, les nouvelles infos pratiques…"></textarea></div>
  <label class="check ch-confirm"><input type="checkbox" name="confirm" value="1" required> Je confirme : tous les acheteurs concernés seront prévenus par e-mail et les opérations choisies seront appliquées.</label>
  <div><button class="btn btn-danger" data-confirm="Lancer maintenant ? C'est irréversible pour les commandes déjà traitées.">Lancer</button></div>
</form>
<?php endif; ?>

<?php if ($history): ?>
<div class="card table-card mt"><div class="card-head"><h2>Historique</h2></div>
  <div class="table-wrap"><table class="table"><thead><tr><th>Quand</th><th>Quoi</th><th>Billets</th><th>État</th><th></th></tr></thead><tbody>
  <?php foreach ($history as $h): ?><tr><td><?= e(short_date((string)$h['created_at'])) ?></td><td><?= e(EventChange::label($h, $ev)) ?><br><small class="muted"><?= e((string)$h['reason']) ?></small></td>
    <td><?= e(EventChange::POLICIES[$h['kind']][$h['policy']] ?? '') ?></td><td><?= $h['status'] === 'done' ? 'Terminé' : 'En cours' ?></td>
    <td><a href="<?= url($base, $h['status'] === 'running' ? [] : ['suivi' => $h['id']]) ?>">Suivi</a></td></tr><?php endforeach; ?>
  </tbody></table></div></div>
<?php endif; ?>
