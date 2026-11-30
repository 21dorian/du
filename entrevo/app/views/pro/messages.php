<?php
/** 4.6 : messages aux participants. @var array $ev, $rates, $sessions, $history, $rcpts, $f; ?array $reuse, $view; int $preview */
$base = '/pro/evenements/' . $ev['id'] . '/messages';
$stCls = ['scheduled' => 'warn', 'queued' => '', 'sending' => '', 'sent' => 'ok', 'cancelled' => ''];
$rState = ['todo' => 'À envoyer', 'busy' => 'En cours', 'sent' => 'Envoyé', 'failed' => 'Échec', 'skipped' => 'Annulé'];
$tpl = array_map(fn($t) => ['s' => $t[1], 'b' => $t[2]], Broadcast::TEMPLATES);
?>
<?php if ($view): $done = (int)$view['sent'] + (int)$view['failed']; $pct = $view['recipients'] ? (int)round($done / (int)$view['recipients'] * 100) : 0; ?>
<div class="card msg-detail">
  <div class="card-head"><h2><?= e($view['subject']) ?></h2><span class="grow"></span><span class="ch-state <?= $stCls[$view['status']] ?? '' ?>"><?= e(Broadcast::STATUS[$view['status']] ?? $view['status']) ?></span><a class="btn btn-sm btn-light" href="<?= url($base) ?>">Fermer</a></div>
  <p class="muted u-m0"><?= $view['scheduled_at'] ? 'Programmé le ' . e(fr_date((string)$view['scheduled_at'])) . ' · ' : '' ?>créé le <?= e(fr_date((string)$view['created_at'])) ?> par <?= e((string)($view['user_name'] ?? '') ?: '—') ?> · <?= e(Broadcast::AUDIENCES[(json_decode((string)$view['filters'], true)['who'] ?? 'all')] ?? '') ?></p>
  <?php if ($view['recipients']): ?><div class="bar-track u-mt12"><i style="width:<?= $pct ?>%"></i></div><p class="muted u-fs13"><?= (int)$view['sent'] ?> envoyé(s) · <?= (int)$view['failed'] ?> échec(s) · <?= max(0, (int)$view['recipients'] - $done) ?> restant(s) sur <?= (int)$view['recipients'] ?></p><?php endif; ?>
  <div class="msg-body"><?= nl2br(e((string)$view['body'])) ?></div>
  <?php if ($rcpts): ?><div class="table-wrap"><table class="table"><thead><tr><th>Destinataire</th><th>État</th><th>Envoyé le</th><th>Détail</th></tr></thead><tbody>
    <?php foreach ($rcpts as $r): ?><tr><td><?= e(trim($r['first_name'] . ' ' . $r['last_name'])) ?: '—' ?><br><small class="muted"><?= e($r['email']) ?></small></td>
      <td><span class="ch-state <?= ['sent' => 'ok', 'failed' => 'bad'][$r['state']] ?? '' ?>"><?= e($rState[$r['state']] ?? $r['state']) ?></span></td><td><?= $r['sent_at'] ? e(short_date($r['sent_at'])) : '—' ?></td><td><small><?= e((string)$r['error']) ?></small></td></tr><?php endforeach; ?>
  </tbody></table></div><?php endif; ?>
</div>
<?php endif; ?>

<div class="split-3">
  <form class="card stack" method="post" data-msg-form data-count-url="<?= e(url($base)) ?>" data-templates="<?= e(json_encode($tpl, JSON_UNESCAPED_UNICODE)) ?>"
    data-sample="<?= e(json_encode(['{prenom}' => 'Camille', '{nom}' => 'Martin', '{evenement}' => $ev['name'], '{date}' => fr_date((string)$ev['starts_at']), '{lieu}' => trim((string)$ev['venue'] . ($ev['city'] ? ', ' . $ev['city'] : ''), ', '), '{lien_billets}' => abs_url('/commande/…')], JSON_UNESCAPED_UNICODE)) ?>"><?= csrf_field() ?>
    <div class="card-head"><h2><?= $reuse ? 'Réutiliser un message' : 'Écrire aux participants' ?></h2></div>
    <div class="row msg-tpls"><span class="muted u-fs13">Modèles :</span><?php foreach (Broadcast::TEMPLATES as $k => $t): ?><button type="button" class="chip" data-tpl="<?= e($k) ?>"><?= e($t[0]) ?></button><?php endforeach; ?></div>
    <div class="grid3">
      <div class="field mb0"><label for="msg-who">Qui ?</label><select id="msg-who" name="who" data-count><?php foreach (Broadcast::AUDIENCES as $k => $l): ?><option value="<?= $k ?>" <?= $f['who'] === $k ? 'selected' : '' ?>><?= e($l) ?></option><?php endforeach; ?></select></div>
      <div class="field mb0" data-show-if="who=all|out|in"><label for="msg-rate">Tarif</label><select id="msg-rate" name="rate" data-count><option value="">Tous</option><?php foreach ($rates as $r): ?><option value="<?= (int)$r['id'] ?>" <?= $f['rate'] === (int)$r['id'] ? 'selected' : '' ?>><?= e($r['name']) ?></option><?php endforeach; ?></select></div>
      <?php if ($sessions): ?><div class="field mb0"><label for="msg-session">Date</label><select id="msg-session" name="session" data-count><option value="">Toutes</option><?php foreach ($sessions as $x): ?><option value="<?= (int)$x['id'] ?>" <?= $f['session'] === (int)$x['id'] ? 'selected' : '' ?>><?= e(short_date($x['starts_at'])) ?></option><?php endforeach; ?></select></div><?php endif; ?>
    </div>
    <p class="msg-count" aria-live="polite"><b data-count-n><?= (int)$preview ?></b> destinataire(s), un seul e-mail par adresse.</p>
    <div class="field mb0"><label for="msg-subject">Objet</label><input id="msg-subject" name="subject" required maxlength="190" value="<?= e((string)($reuse['subject'] ?? '')) ?>" placeholder="Infos pratiques pour samedi"></div>
    <div class="field mb0"><label for="msg-body">Message</label><textarea id="msg-body" name="body" rows="10" required placeholder="Salut {prenom} ! Les portes ouvrent à 19 h…"><?= e((string)($reuse['body'] ?? '')) ?></textarea>
      <div class="row msg-vars"><span class="muted u-fs13">Insérer :</span><?php foreach (Broadcast::VARS as $k => $l): ?><button type="button" class="chip" data-var="<?= e($k) ?>" title="<?= e($l) ?>"><?= e($k) ?></button><?php endforeach; ?></div></div>
    <details class="msg-preview"><summary>Aperçu</summary><div class="msg-body" data-preview></div><p class="muted u-fs13 u-m0">Un bouton « Voir mes billets » est ajouté sous le message des détenteurs de billets.</p></details>
    <fieldset class="cancel-set"><legend>Envoi</legend>
      <label class="check"><input type="radio" name="when" value="now" checked> Tout de suite</label>
      <label class="check"><input type="radio" name="when" value="later"> Programmer</label>
      <div class="grid2" data-show-if="when=later"><div class="field mb0"><label for="msg-date">Le</label><input id="msg-date" type="date" name="send_date" min="<?= date('Y-m-d') ?>" value="<?= e(date('Y-m-d', max(time(), strtotime((string)$ev['starts_at']) - 86400))) ?>"></div>
        <div class="field mb0"><label for="msg-time">À</label><input id="msg-time" type="time" name="send_time" value="10:00"></div></div>
      <small class="muted">Les destinataires sont calculés au moment de l'envoi : les acheteurs arrivés entre-temps le reçoivent aussi.</small>
    </fieldset>
    <div class="form-actions"><button class="btn" data-confirm="Envoyer (ou programmer) ce message ?">Envoyer</button><button class="btn btn-ghost" name="action" value="test" formnovalidate>M'envoyer un test</button></div>
  </form>

  <div class="card"><h2>Historique</h2>
    <?php foreach ($history as $m): $left = max(0, (int)$m['recipients'] - (int)$m['sent'] - (int)$m['failed']); ?>
      <div class="list-item msg-item"><span class="grow"><b><?= e($m['subject']) ?></b> <span class="ch-state <?= $stCls[$m['status']] ?? '' ?>"><?= e(Broadcast::STATUS[$m['status']] ?? $m['status']) ?></span><br>
        <small class="muted"><?= $m['status'] === 'scheduled' ? 'Le ' . e(short_date((string)$m['scheduled_at'])) : e(short_date($m['created_at'])) ?> · <?= e((string)$m['user_name'] ?: ($m['source'] === 'appli' ? 'appli' : '—')) ?> · <?= (int)$m['sent'] ?>/<?= (int)$m['recipients'] ?> envoyé(s)<?= $m['failed'] ? ', ' . (int)$m['failed'] . ' échec(s)' : '' ?></small>
        <span class="row msg-actions"><a href="<?= url($base, ['voir' => $m['id']]) ?>">Voir</a><a href="<?= url($base, ['reprendre' => $m['id']]) ?>">Réutiliser</a>
          <?php if (in_array($m['status'], ['scheduled', 'queued', 'sending'], true) || $m['failed']): ?><form method="post" class="ch-actions"><?= csrf_field() ?><input type="hidden" name="message_id" value="<?= (int)$m['id'] ?>">
            <?php if ($m['status'] === 'scheduled'): ?><button class="linklike" name="action" value="now">Envoyer maintenant</button><?php endif; ?>
            <?php if (in_array($m['status'], ['scheduled', 'queued', 'sending'], true)): ?><button class="linklike" name="action" value="cancel" data-confirm="Annuler cet envoi<?= $left ? ' (' . $left . ' restant(s))' : '' ?> ?">Annuler</button><?php endif; ?>
            <?php if ($m['failed'] && $m['status'] !== 'cancelled'): ?><button class="linklike" name="action" value="retry">Renvoyer les échecs</button><?php endif; ?></form><?php endif; ?></span></span></div>
    <?php endforeach; ?>
    <?php if (!$history): ?><p class="muted mb0">Aucun message envoyé.</p><?php endif; ?>
  </div>
</div>
