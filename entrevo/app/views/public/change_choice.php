<?php
/** 4.5 : choix de l'acheteur après une annulation ou un report. @var array $o, $ev, $options, $others; ?array $r, $c, $last; int $amount */
$orderUrl = url('/commande/' . $o['ref'], ['t' => $o['token']]);
?>
<div class="card auth-box ch-buyer">
<?php if ($r): $cancel = $c['kind'] === 'cancel'; $when = $c['session_id'] ? ' du ' . fr_date((string)$c['old_starts_at']) : ''; ?>
  <div class="state-mark wait"><?= ui_icon($cancel ? 'x' : 'calendar', 30) ?></div>
  <h1><?= $cancel ? e($ev['name']) . e($when) . ' est annulé' . ($c['session_id'] ? 'e' : '') : e($ev['name']) . ' est reporté' ?></h1>
  <p class="muted"><?= $cancel ? 'On est désolés, ' . e((string)$o['first_name']) . '.' : 'Nouvelle date : <b>' . e(fr_date((string)$c['new_starts_at'])) . '</b>' . ($c['new_venue'] ? ' · ' . e((string)$c['new_venue']) : '') . '.' ?> Raison : <?= e((string)$c['reason']) ?>.</p>
  <?php if (!empty($c['message'])): ?><blockquote class="ch-quote"><?= nl2br(e((string)$c['message'])) ?></blockquote><?php endif; ?>
  <form method="post" class="stack u-mt12"><?= csrf_field() ?>
    <fieldset class="ch-choices"><legend class="sr-only">Ton choix</legend>
      <?php foreach ($options as $k): ?>
        <label class="ch-choice"><input type="radio" name="choice" value="<?= e($k) ?>" required <?= $k === $c['default_choice'] ? 'checked' : '' ?>>
          <span><b><?= e(EventChange::choiceText($c, $k, $amount)) ?></b>
            <small><?= e(['keep' => 'Tes billets et leurs QR codes restent valables, rien à faire.', 'exchange' => 'Tes billets sont déplacés sur la date choisie, mêmes QR codes.',
              'credit' => 'Un code à utiliser sur la billetterie de l\'organisateur, valable plusieurs mois.', 'refund' => $o['method'] === 'online' ? 'Sur ton moyen de paiement, sous quelques jours.' : 'Rendu par l\'organisateur.'][$k] ?? '') ?></small></span></label>
        <?php if ($k === 'exchange' && $others): ?><div class="ch-dates" data-show-if="choice=exchange">
          <?php foreach ($others as $s): ?><label class="exchange-opt <?= $s['ok'] ? '' : 'off' ?>"><input type="radio" name="session_id" value="<?= (int)$s['id'] ?>" <?= $s['ok'] ? '' : 'disabled' ?>>
            <span><b><?= e(fr_date((string)$s['starts_at'])) ?></b><?= !empty($s['label']) ? '<small>' . e((string)$s['label']) . '</small>' : '' ?></span><span class="exchange-tag"><?= $s['ok'] ? 'Disponible' : 'Complet' ?></span></label><?php endforeach; ?>
        </div><?php endif; ?>
      <?php endforeach; ?>
    </fieldset>
    <p class="muted u-fs13 u-m0">Tu as jusqu'au <b><?= e(fr_date((string)$c['deadline'])) ?></b>. Sans réponse : <?= e(mb_strtolower(EventChange::choiceText($c, (string)$c['default_choice'], $amount))) ?>.</p>
    <button class="btn btn-lg btn-block">Valider mon choix</button>
  </form>
<?php else: $cancel = $last['kind'] === 'cancel'; ?>
  <div class="state-mark"><?= ui_icon('check', 30) ?></div>
  <h1><?= $last['state'] === 'done' ? 'C\'est réglé' : 'C\'est en cours' ?></h1>
  <p class="muted"><?= $last['choice'] ? 'Ton choix : <b>' . e(EventChange::CHOICES[$last['choice']] ?? ($last['choice'] === 'none' ? 'billets annulés' : $last['choice'])) . '</b>' . ($last['amount'] ? ' · ' . e(money((int)$last['amount'])) : '') . '.' : 'On traite ta commande, tu recevras un e-mail.' ?>
    <?= !$cancel ? '<br>Nouvelle date : <b>' . e(fr_date((string)$last['new_starts_at'])) . '</b>.' : '' ?></p>
<?php endif; ?>
  <p class="u-mt12"><a href="<?= $orderUrl ?>">Voir ma commande <?= e($o['ref']) ?></a></p>
</div>
