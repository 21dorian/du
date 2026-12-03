<?php $flt = $flt ?? ['session' => 0, 'type' => '', 'channel' => '', 'answer' => '', 'nfc' => false]; $qs = array_filter(['q' => $q, 'rate' => $rate ?: null, 'st' => $st ?: null, 'session' => $flt['session'] ?: null, 'type' => $flt['type'] ?: null, 'channel' => $flt['channel'] ?: null, 'answer' => $flt['answer'] ?: null, 'nfc' => $flt['nfc'] ? 1 : null]); ?>
<form class="toolbar" method="get">
  <input type="search" name="q" value="<?= e($q) ?>" placeholder="Nom, e-mail, code billet, commande…" aria-label="Rechercher un participant">
  <select name="rate" aria-label="Tarif"><option value="">Tous les tarifs</option><?php foreach ($rates as $r): ?><option value="<?= (int)$r['id'] ?>" <?= $rate === (int)$r['id'] ? 'selected' : '' ?>><?= e($r['name']) ?></option><?php endforeach; ?></select>
  <select name="st" aria-label="Statut">
    <option value="">Billets valides</option><option value="in" <?= $st === 'in' ? 'selected' : '' ?>>Déjà entrés</option><option value="inside" <?= $st === 'inside' ? 'selected' : '' ?>>Sur place maintenant</option>
    <option value="out" <?= $st === 'out' ? 'selected' : '' ?>>Pas encore arrivés</option><option value="cancelled" <?= $st === 'cancelled' ? 'selected' : '' ?>>Annulés</option>
  </select>
  <?php if (!empty($sessions)): ?><select name="session" aria-label="Date"><option value="">Toutes les dates</option><?php foreach ($sessions as $x): ?><option value="<?= (int)$x['id'] ?>" <?= (int)$flt['session'] === (int)$x['id'] ? 'selected' : '' ?>><?= e(short_date($x['starts_at'])) ?></option><?php endforeach; ?></select><?php endif; ?>
  <details class="menu"><summary class="btn btn-sm btn-light">Plus de filtres<?= ($flt['type'] || $flt['channel'] || $flt['answer'] || $flt['nfc']) ? ' ·' : '' ?></summary><div class="menu-list stack" style="min-width:280px;padding:12px">
    <div class="field mb0"><label>Type de billet</label><select name="type"><option value="">Tous</option><?php foreach (['ticket' => 'Billets vendus', 'invitation' => 'Invitations', 'accreditation' => 'Accréditations', 'external' => 'Importés'] as $k => $l): ?><option value="<?= $k ?>" <?= $flt['type'] === $k ? 'selected' : '' ?>><?= $l ?></option><?php endforeach; ?></select></div>
    <div class="field mb0"><label>Canal de vente</label><select name="channel"><option value="">Tous</option><?php foreach (['online' => 'En ligne', 'guichet' => 'Guichet', 'appli' => 'Appli organisateur', 'widget' => 'Widget', 'reservation' => 'Réservation', 'stock' => 'Billets imprimés', 'complement' => 'Complément de commande', 'invitation' => 'Invitation'] as $k => $l): ?><option value="<?= $k ?>" <?= $flt['channel'] === $k ? 'selected' : '' ?>><?= $l ?></option><?php endforeach; ?></select></div>
    <div class="field mb0"><label>Réponse au formulaire contient</label><input name="answer" value="<?= e($flt['answer']) ?>" placeholder="Végétarien, Lyon…"></div>
    <label class="check"><input type="checkbox" name="nfc" value="1" <?= $flt['nfc'] ? 'checked' : '' ?>> <span>Avec bracelet NFC</span></label>
  </div></details>
  <input type="hidden" name="sort" value="<?= e($sort) ?>"><input type="hidden" name="dir" value="<?= e(strtolower($dir)) ?>">
  <button class="btn btn-sm">Filtrer</button>
</form>
<?php
// 4.11 : tri, pagination, pointage et renvoi depuis la liste
$base = '/pro/evenements/' . $ev['id'] . '/participants';
$sq = $qs + ['sort' => $sort, 'dir' => strtolower($dir)];
$th = function (string $k, string $label) use ($qs, $sort, $dir, $base) {
    $on = $sort === $k; $d = $on && $dir === 'ASC' ? 'desc' : 'asc';
    return '<th aria-sort="' . ($on ? ($dir === 'ASC' ? 'ascending' : 'descending') : 'none') . '"><a class="th-sort' . ($on ? ' on' : '') . '" href="' . e(url($base, $qs + ['sort' => $k, 'dir' => $d])) . '">' . e($label) . '<span class="th-arrow">' . ($on ? ($dir === 'ASC' ? '↑' : '↓') : '') . '</span></a></th>';
};
$from = $total ? ($page - 1) * $per + 1 : 0;
?>
<div class="att-sum">
  <span><b><?= number_format($total, 0, ',', ' ') ?></b> participant<?= $total > 1 ? 's' : '' ?><?= $qs ? ' dans ce filtre' : '' ?></span>
  <span><b><?= (int)($counts['inn'] ?? 0) ?></b> entrés</span>
  <span><b><?= (int)($counts['inside'] ?? 0) ?></b> sur place</span>
  <span class="grow"></span>
  <details class="menu"><summary class="btn btn-sm btn-ghost">Export (CSV)</summary><div class="menu-list" style="min-width:300px;padding:12px">
    <form method="get" class="stack"><?php foreach ($qs as $k => $v): ?><input type="hidden" name="<?= e($k) ?>" value="<?= e((string)$v) ?>"><?php endforeach; ?><input type="hidden" name="csv" value="1">
      <b class="u-fs13">Colonnes</b>
      <div class="grid2"><?php foreach ($allCols ?? [] as $k => $l): ?><label class="check"><input type="checkbox" name="cols[]" value="<?= $k ?>" <?= in_array($k, ['code', 'first', 'last', 'rate', 'status', 'entered', 'ref', 'email'], true) ? 'checked' : '' ?>> <span class="u-fs13"><?= e($l) ?></span></label><?php endforeach; ?></div>
      <?php if ($fields): ?><b class="u-fs13">Questions du formulaire</b><?php foreach ($fields as $f): ?><label class="check"><input type="checkbox" name="fcols[]" value="<?= (int)$f['id'] ?>" checked> <span class="u-fs13"><?= e($f['label']) ?></span></label><?php endforeach; ?><?php endif; ?>
      <button class="btn btn-sm">Télécharger</button>
      <a class="u-fs13" href="<?= url('/pro/evenements/' . $ev['id'] . '/participants', $qs + ['csv' => 1]) ?>">Export complet (toutes les colonnes)</a>
    </form></div></details>
</div>
<form method="post" class="card table-card" data-bulk><?= csrf_field() ?>
  <input type="hidden" name="all" value="0" data-bulk-all>
  <div class="bulk-bar" data-bulk-bar hidden>
    <b data-bulk-count>0 sélectionné</b><span class="grow"></span>
    <button class="btn btn-sm btn-light" name="bulk" value="checkin">Pointer l'entrée</button>
    <button class="btn btn-sm btn-light" name="bulk" value="checkout">Pointer la sortie</button>
    <button class="btn btn-sm btn-light" name="bulk" value="resend" data-confirm="Renvoyer le billet par e-mail aux participants sélectionnés ?">Renvoyer le billet</button>
  </div>
  <div class="table-head-row"><span class="muted"><?= $total ? 'Participants ' . $from . '–' . ($from + count($rows) - 1) . ' sur ' . number_format($total, 0, ',', ' ') : 'Aucun résultat' ?></span></div>
  <div class="table-wrap"><table class="table">
    <thead><tr><th class="cb"><input type="checkbox" data-bulk-toggle aria-label="Tout sélectionner sur cette page"></th><?= $th('name', 'Participant') ?><?= $th('rate', 'Tarif') ?><th>Code</th><?= $th('bought', 'Commande') ?><?= $th('entry', 'Entrée') ?><?php foreach (array_slice($fields, 0, 2) as $f): ?><th><?= e($f['label']) ?></th><?php endforeach; ?><th><span class="sr-only">Actions</span></th></tr></thead>
    <tbody>
    <?php foreach ($rows as $r): $ta = json_decode((string)$r['answers'], true) ?: []; $oa = (json_decode((string)$r['order_answers'], true) ?: [])['order'] ?? []; $valid = $r['status'] === 'valid'; ?>
      <tr>
        <td class="cb"><?php if ($valid): ?><input type="checkbox" name="ids[]" value="<?= (int)$r['id'] ?>" aria-label="Sélectionner <?= e(trim($r['first_name'] . ' ' . $r['last_name'])) ?>"><?php endif; ?></td>
        <td><a href="<?= url('/pro/billets/' . $r['id']) ?>"><b><?= e($r['last_name']) ?></b> <?= e($r['first_name']) ?></a><br><small><?= e($r['holder_email'] ?: $r['email']) ?></small><?= $r['nfc_uid'] ? ' <span class="badge grey">NFC</span>' : '' ?></td>
        <td><?= e($r['rate_name']) ?></td>
        <td class="mono u-fs13"><?= e($r['code']) ?></td>
        <td><a href="<?= url('/pro/commandes/' . $r['order_id']) ?>"><?= e($r['ref']) ?></a><br><small><?= e(method_label($r['method'])) ?> · <?= e(short_date($r['created_at'])) ?></small></td>
        <td><?= !$valid ? badge('cancelled') : ($r['entries'] > 0 ? '<span class="badge green">' . ((int)$r['inside'] ? 'Sur place' : 'Ressorti') . ' · ' . e(date('H:i', strtotime((string)$r['checked_in_at']))) . '</span>' : '<span class="badge grey">Pas arrivé</span>') ?></td>
        <?php foreach (array_slice($fields, 0, 2) as $f): ?><td><?= e(($f['per_ticket'] ? $ta : $oa)[$f['id']]['value'] ?? '') ?></td><?php endforeach; ?>
        <td class="row-actions"><?php if ($valid): ?><button class="btn btn-sm btn-light" formaction="<?= url('/pro/billets/' . $r['id']) ?>" name="action" value="<?= (int)$r['inside'] ? 'checkout' : 'checkin' ?>"><?= (int)$r['inside'] ? 'Sortie' : 'Pointer' ?></button><?php endif; ?></td>
      </tr>
    <?php endforeach; ?>
    <?php if (!$rows): ?><tr><td colspan="9" class="empty"><?= $qs ? 'Personne ne correspond à ces filtres. <a href="' . url($base) . '">Tout afficher</a>' : 'Personne pour l\'instant. Partage le lien de ta billetterie !' ?></td></tr><?php endif; ?>
    </tbody>
  </table></div>
  <?php if ($pages > 1): ?>
  <nav class="pager" aria-label="Pages">
    <?php if ($page > 1): ?><a class="btn btn-sm btn-light" href="<?= url($base, $sq + ['page' => $page - 1]) ?>">← Précédente</a><?php endif; ?>
    <?php for ($i = 1; $i <= $pages; $i++): if ($i !== 1 && $i !== $pages && abs($i - $page) > 2) { if (abs($i - $page) === 3) echo '<span class="muted">…</span>'; continue; } ?>
      <a class="pager-n<?= $i === $page ? ' on' : '' ?>" href="<?= url($base, $sq + ['page' => $i]) ?>" <?= $i === $page ? 'aria-current="page"' : '' ?>><?= $i ?></a>
    <?php endfor; ?>
    <?php if ($page < $pages): ?><a class="btn btn-sm btn-light" href="<?= url($base, $sq + ['page' => $page + 1]) ?>">Suivante →</a><?php endif; ?>
  </nav>
  <?php endif; ?>
</form>
