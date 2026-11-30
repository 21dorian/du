<?php
/** 4.6 : liste d'attente et bourse aux billets. @var array $ev, $list, $resales, $wstats, $rstats, $sessions, $rank; string $st; ?int $sid */
$base = '/pro/evenements/' . $ev['id'] . '/attente';
$lab = ['waiting' => ['En attente', ''], 'offered' => ['Place proposée', 'warn'], 'converted' => ['A acheté', 'ok'], 'expired' => ['Offre expirée', 'bad'], 'cancelled' => ['Retiré', '']];
?>
<div class="kpis">
  <div class="kpi"><small>En attente</small><b><?= (int)$wstats['waiting'] ?></b><div class="sub"><?= (int)$wstats['waiting_q'] ?> place(s) demandée(s)</div></div>
  <div class="kpi"><small>Offres en cours</small><b><?= (int)$wstats['offered'] ?></b><div class="sub">gardées <?= Waitlist::hours($ev) ?> h</div></div>
  <div class="kpi"><small>Conversion</small><b><?= $wstats['rate'] === null ? '—' : $wstats['rate'] . ' %' ?></b><div class="sub"><?= (int)$wstats['converted'] ?> achat(s), <?= (int)$wstats['expired'] ?> expirée(s)</div></div>
  <div class="kpi"><small>Revente</small><b><?= (int)($rstats['sold'] ?? 0) ?></b><div class="sub"><?= (int)($rstats['listed'] ?? 0) ?> en vente · <?= e(money((int)($rstats['amount'] ?? 0))) ?> revendus</div></div>
</div>

<div class="card table-card">
  <div class="card-head"><h2>Liste d'attente</h2><span class="grow"></span>
    <a class="btn btn-sm btn-light" href="<?= url('/pro/evenements/' . $ev['id'] . '/messages', ['who' => 'waitlist']) ?>">Écrire aux inscrits</a>
    <a class="btn btn-sm btn-light" href="<?= url($base, ['export' => 'attente']) ?>">Exporter (CSV)</a></div>
  <?php if (!$ev['waitlist_enabled']): ?><p class="notice">Désactivée : les visiteurs ne peuvent plus s'inscrire quand c'est complet. Active-la dans les réglages ci-dessous.</p><?php endif; ?>
  <div class="row wl-bar">
    <form method="post" class="row"><?= csrf_field() ?><input type="hidden" name="action" value="offer_next">
      <label for="wl-n" class="muted">Proposer une place aux</label><input id="wl-n" type="number" name="n" min="1" max="500" value="<?= max(1, min(10, (int)$wstats['free'] ?: 1)) ?>"><span class="muted">suivants</span>
      <?php if ($sessions): ?><label for="wl-s" class="sr-only">Date</label><select id="wl-s" name="session_id"><option value="">toutes dates</option><?php foreach ($sessions as $x): ?><option value="<?= (int)$x['id'] ?>"><?= e(short_date($x['starts_at'])) ?></option><?php endforeach; ?></select><?php endif; ?>
      <button class="btn btn-sm" data-confirm="Proposer une place à ces personnes, même si la jauge est pleine ?">Proposer</button></form>
    <form method="post"><?= csrf_field() ?><button class="btn btn-sm btn-ghost" name="action" value="process" title="<?= (int)$wstats['free'] ?> place(s) libre(s) actuellement">Proposer les places libres (<?= (int)$wstats['free'] ?>)</button></form>
  </div>
  <nav class="row wl-filters" aria-label="Filtrer">
    <?php foreach (['' => 'Toutes', 'waiting' => 'En attente', 'offered' => 'Offres en cours', 'converted' => 'Ont acheté', 'expired' => 'Expirées', 'cancelled' => 'Retirées'] as $k => $l): ?><a class="chip <?= $st === $k ? 'on' : '' ?>" href="<?= url($base, array_filter(['statut' => $k, 'seance' => $sid])) ?>"><?= e($l) ?></a><?php endforeach; ?>
    <?php if ($sessions): ?><span class="grow"></span><?php foreach ($sessions as $x): ?><a class="chip <?= $sid === (int)$x['id'] ? 'on' : '' ?>" href="<?= url($base, array_filter(['statut' => $st, 'seance' => $sid === (int)$x['id'] ? null : $x['id']])) ?>"><?= e(short_date($x['starts_at'])) ?></a><?php endforeach; ?><?php endif; ?>
  </nav>
  <div class="table-wrap"><table class="table"><thead><tr><th>Rang</th><th>Personne</th><th class="num">Places</th><th>Statut</th><th>Inscrit le</th><th></th></tr></thead><tbody>
  <?php foreach ($list as $w): [$l, $c] = $lab[$w['status']]; ?><tr>
    <td><?= isset($rank[(int)$w['id']]) ? '<b>' . $rank[(int)$w['id']] . '</b>' : '—' ?></td>
    <td><?= e(trim($w['first_name'] . ' ' . $w['last_name'])) ?: '—' ?><br><small class="muted"><?= e($w['email']) ?><?= $w['s_start'] ? ' · ' . e(short_date($w['s_start'])) : '' ?></small></td>
    <td class="num"><?= (int)$w['qty'] ?></td>
    <td><span class="ch-state <?= $c ?>"><?= $l ?></span><?= $w['status'] === 'offered' ? '<br><small class="muted">jusqu\'au ' . e(short_date($w['expires_at'])) . '</small>' : '' ?><?= $w['o_ref'] ? '<br><a href="' . url('/pro/commandes/' . $w['order_id']) . '"><small>' . e($w['o_ref']) . '</small></a>' : '' ?></td>
    <td><small><?= e(short_date($w['created_at'])) ?></small></td>
    <td class="right"><form method="post" class="ch-actions wl-actions"><?= csrf_field() ?><input type="hidden" name="waitlist_id" value="<?= (int)$w['id'] ?>">
      <?php if (in_array($w['status'], ['waiting', 'expired'], true)): ?><button class="btn btn-sm" name="action" value="offer" data-confirm="Proposer une place à <?= e($w['email']) ?> maintenant (même si la jauge est pleine) ?">Proposer</button><?php endif; ?>
      <?php if ($w['status'] === 'offered'): ?><button class="btn btn-sm btn-light" name="action" value="resend" title="Renvoie l'e-mail avec un nouveau délai">Relancer</button><?php endif; ?>
      <?php if (in_array($w['status'], ['waiting', 'offered'], true)): ?><button class="btn btn-sm btn-ghost" name="action" value="cancel">Retirer</button><?php endif; ?>
      <?php if (in_array($w['status'], ['cancelled', 'expired'], true)): ?><button class="btn btn-sm btn-ghost" name="action" value="restore">Remettre en attente</button><?php endif; ?></form></td></tr><?php endforeach; ?>
  <?php if (!$list): ?><tr><td colspan="6" class="empty">Personne ici.</td></tr><?php endif; ?>
  </tbody></table></div>
</div>

<div class="card table-card mt">
  <div class="card-head"><h2>Bourse aux billets</h2><span class="grow"></span><?php if (($rstats['fees'] ?? 0) > 0): ?><small class="muted"><?= e(money((int)$rstats['fees'])) ?> de frais de revente</small><?php endif; ?></div>
  <?php if (!$ev['resale_enabled']): ?><p class="notice">Désactivée. Les acheteurs qui ne peuvent plus venir revendent leur billet au prix payé : tu ne perds rien et tu évites le marché noir. Active-la ci-dessous.</p><?php endif; ?>
  <?php if (!empty($rstats['failed'])): ?><p class="flash error"><?= (int)$rstats['failed'] ?> vendeur(s) n'ont pas pu être remboursés automatiquement : relance le remboursement ci-dessous.</p><?php endif; ?>
  <div class="table-wrap"><table class="table"><thead><tr><th>Billet</th><th>Vendeur → acheteur</th><th class="num">Prix</th><th>Statut</th><th>Remboursement vendeur</th><th></th></tr></thead><tbody>
  <?php foreach ($resales as $x): ?><tr><td><b><?= e($x['rate_name']) ?></b><br><small class="muted"><?= e(trim($x['first_name'] . ' ' . $x['last_name'])) ?> · mis en vente le <?= e(short_date($x['created_at'])) ?></small></td>
    <td><a href="<?= url('/pro/commandes/' . $x['seller_id']) ?>"><?= e($x['seller_ref']) ?></a><?= $x['buyer_ref'] ? ' → <a href="' . url('/pro/commandes/' . $x['buyer_id']) . '">' . e($x['buyer_ref']) . '</a>' : '' ?></td>
    <td class="num"><?= e(money((int)$x['price'])) ?><br><small class="muted">frais <?= e(money((int)$x['fee'])) ?></small></td>
    <td><?= ['listed' => '<span class="ch-state warn">En vente</span>', 'sold' => '<span class="ch-state ok">Revendu</span>', 'cancelled' => '<span class="ch-state">' . ($x['cancelled_by'] === 'orga' ? 'Retiré par toi' : 'Annulé') . '</span>'][$x['status']] ?? e($x['status']) ?></td>
    <td><?= $x['status'] !== 'sold' ? '—' : ($x['refund_status'] === 'failed' ? '<span class="u-red">Échec</span><br><small>' . e((string)$x['refund_info']) . '</small>' : e(money((int)$x['price'] - (int)$x['fee'])) . ' remboursés') ?></td>
    <td class="right"><?php if ($x['status'] === 'listed'): ?>
      <details class="menu"><summary class="btn btn-sm btn-ghost">Retirer</summary><div class="menu-list"><form method="post" class="stack"><?= csrf_field() ?><input type="hidden" name="action" value="resale_withdraw"><input type="hidden" name="resale_id" value="<?= (int)$x['id'] ?>">
        <div class="field mb0"><label for="why-<?= (int)$x['id'] ?>">Raison (envoyée au vendeur)</label><input id="why-<?= (int)$x['id'] ?>" name="why" maxlength="190" placeholder="Facultatif"></div><button class="btn btn-sm">Retirer l'annonce</button></form></div></details>
    <?php elseif ($x['status'] === 'sold' && $x['refund_status'] === 'failed'): ?>
      <form method="post"><?= csrf_field() ?><input type="hidden" name="resale_id" value="<?= (int)$x['id'] ?>"><button class="btn btn-sm" name="action" value="resale_retry">Relancer le remboursement</button></form><?php endif; ?></td></tr><?php endforeach; ?>
  <?php if (!$resales): ?><tr><td colspan="6" class="empty">Aucune revente.</td></tr><?php endif; ?>
  </tbody></table></div>
</div>

<form method="post" class="card stack mt"><?= csrf_field() ?><input type="hidden" name="action" value="settings">
  <h2>Réglages</h2>
  <div class="grid2">
    <div class="stack"><label class="check"><input type="checkbox" name="waitlist_enabled" value="1" <?= $ev['waitlist_enabled'] ? 'checked' : '' ?>> Liste d'attente quand c'est complet</label>
      <div class="grid2"><div class="field mb0"><label for="wl-h">Place gardée</label><div class="input-suffix"><input id="wl-h" type="number" name="waitlist_hours" min="1" max="168" value="<?= Waitlist::hours($ev) ?>"><span>h</span></div></div>
        <div class="field mb0"><label for="wl-m">Minuteur de paiement</label><div class="input-suffix"><input id="wl-m" type="number" name="hold_minutes" min="5" max="60" value="<?= (int)($ev['hold_minutes'] ?? 0) ?: '' ?>" placeholder="<?= (int)setting('pending_minutes', 20) ?>"><span>min</span></div></div></div>
      <small class="muted">Dès qu'une place se libère, la première personne reçoit un e-mail et sa place est gardée ce temps-là, puis on passe à la suivante.</small></div>
    <div class="stack"><label class="check"><input type="checkbox" name="resale_enabled" value="1" <?= $ev['resale_enabled'] ? 'checked' : '' ?>> Bourse aux billets officielle</label>
      <div class="field mb0"><label for="wl-f">Frais de revente payés par le vendeur</label><div class="input-suffix"><input id="wl-f" name="resale_fee_percent" inputmode="decimal" value="<?= e(str_replace('.', ',', rtrim(rtrim(number_format((float)($ev['resale_fee_percent'] ?? 5), 2, '.', ''), '0'), '.'))) ?>"><span>%</span></div></div>
      <small class="muted">Prix plafonné au prix payé. Les 5 premiers inscrits de la liste d'attente sont prévenus à chaque mise en vente.</small></div>
  </div>
  <div><button class="btn btn-light">Enregistrer</button></div>
</form>
