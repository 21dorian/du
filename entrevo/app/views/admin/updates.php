<?php if ($result): ?>
<div class="card mb" id="update-result" style="border-color:var(--green)">
  <h2>Version <?= e($result['version']) ?> installée</h2>
  <?php if (array_key_exists('signed', $result)): ?><p class="u-fs14 <?= $result['signed'] ? 'muted' : 'u-red' ?>"><?= $result['signed'] ? 'Paquet signé et vérifié.' : 'Paquet non signé, installé avec ta confirmation.' ?></p><?php endif; ?>
  <p class="mb0">Avant : <?= e($result['previous']) ?> · <?= (int)$result['files'] ?> fichier(s) mis à jour<?= $result['deleted'] ? ', ' . (int)$result['deleted'] . ' supprimé(s)' : '' ?>. Sauvegarde : <span class="mono"><?= e($result['backup']) ?></span></p>
  <?php if ($result['notes']): ?><div class="notice mt prose"><?= e($result['notes']) ?></div><?php endif; ?>
  <p class="mt mb0" id="health" data-url="<?= url('/sante') ?>" data-rescue="<?= url('/maj-secours.php', ['jeton' => $result['rescue']]) ?>">Vérification que le site répond…</p>
</div>
<script>
(function(){var h=document.getElementById('health');fetch(h.dataset.url,{cache:'no-store'}).then(function(r){return r.json()}).then(function(j){
  h.innerHTML=j.ok?'Le site répond normalement (version '+j.version+'). Tout roule.':'Problème détecté. <a href="'+h.dataset.rescue+'">Revenir à la version précédente</a>';
}).catch(function(){h.innerHTML='Le site ne répond plus correctement. <a href="'+h.dataset.rescue+'"><b>Revenir immédiatement à la version précédente</b></a> (lien valable 1 h).';});})();
</script>
<?php endif; ?>
<div class="split-3">
  <div>
    <?php $lim = (function (string $v): int { $n = (int)$v; $u = strtolower(substr(trim($v), -1)); return $u === 'g' ? $n << 30 : ($u === 'm' ? $n << 20 : ($u === 'k' ? $n << 10 : $n)); })((string)$limits['upload']); ?>
    <form class="card" method="post" enctype="multipart/form-data" id="upload-form" data-chunk="<?= max(256 * 1024, min(1024 * 1024, (int)($lim * 0.8))) ?>"><?= csrf_field() ?><input type="hidden" name="action" value="install"><input type="hidden" name="upload_id" value="">
      <div class="card-head"><h2>Installer une mise à jour</h2><span class="badge accent">Version actuelle <?= e(app_version()) ?></span></div>
      <label class="dropzone">
        <input type="file" name="package" accept=".zip,application/zip" hidden>
        <span style="font-size:34px"></span>
        <b>Dépose ici le fichier maj-x.y.z.zip</b>
        <span class="muted dz-name">ou clique pour le choisir</span>
      </label>
      <details class="mt unsigned-box"><summary class="muted u-fs14">Paquet non signé (fait par un autre prestataire) ?</summary>
        <p class="muted u-fs14">Les paquets officiels sont signés et vérifiés avant d'être installés. Un paquet non signé peut contenir n'importe quel code : ne l'installe que si tu sais d'où il vient.</p>
        <label class="check"><input type="checkbox" name="unsigned" value="1"> J'installe quand même ce paquet non signé</label>
        <div class="field mb0"><label for="confirm_password">Ton mot de passe, pour confirmer</label><input type="password" id="confirm_password" name="confirm_password" autocomplete="current-password"></div>
      </details>
      <div class="row mt between">
        <label class="check"><input type="checkbox" name="force" value="1"> Forcer (réinstaller ou revenir à une version plus ancienne)</label>
        <button class="btn btn-lg" data-confirm="Installer cette mise à jour ? Une sauvegarde est faite automatiquement avant.">Installer</button>
      </div>
      <p class="muted mt mb0 u-fs14">Avant chaque installation, les fichiers remplacés sont sauvegardés. Tes données (base, billets, images, config.php) ne sont jamais touchées. Le fichier est envoyé par morceaux : la limite d'envoi de l'hébergement (<?= e($limits['upload']) ?>) ne bloque plus les grosses mises à jour.<?= !$limits['zip'] ? ' <b class="u-red">L\'extension PHP zip est désactivée : active-la dans cPanel.</b>' : '' ?></p>
    </form>
    <div class="card">
      <h2>Historique</h2>
      <div class="table-wrap"><table class="table">
        <thead><tr><th>Date</th><th>Action</th><th>Version</th><th>Par</th><th>Notes</th></tr></thead>
        <tbody>
        <?php foreach ($log as $l): ?><tr><td class="nowrap"><?= e(short_date($l['created_at'])) ?></td><td><?= $l['action'] === 'install' ? '<span class="badge green">Installée</span>' : '<span class="badge orange">Retour arrière</span>' ?></td>
          <td class="nowrap"><?= e($l['previous']) ?> → <b><?= e($l['version']) ?></b></td><td><?= e($l['user_name']) ?></td><td style="max-width:360px"><small class="prose"><?= e(mb_strimwidth((string)$l['notes'], 0, 240, '…')) ?></small></td></tr><?php endforeach; ?>
        <?php if (!$log): ?><tr><td colspan="5" class="empty">Aucune mise à jour pour l'instant. Tout neuf</td></tr><?php endif; ?>
        </tbody>
      </table></div>
    </div>
  </div>
  <div>
    <div class="card">
      <h2>Revenir en arrière</h2>
      <p class="muted u-fs14">Chaque sauvegarde contient les fichiers d'avant une mise à jour. La base de données n'est pas modifiée par un retour arrière.</p>
      <?php foreach (array_slice($backups, 0, 8) as $b): ?>
        <form method="post" class="list-item"><?= csrf_field() ?><input type="hidden" name="action" value="rollback"><input type="hidden" name="backup" value="<?= e($b['name']) ?>">
          <span class="grow"><b>Revenir à la <?= e($b['version_avant'] ?? '?') ?></b><br><small>avant la <?= e($b['version_apres'] ?? '?') ?> · <?= e(short_date($b['date'] ?? '')) ?></small></span>
          <button class="btn btn-sm btn-light" data-confirm="Revenir à la version <?= e($b['version_avant'] ?? '?') ?> ?">Restaurer</button></form>
      <?php endforeach; ?>
      <?php if (!$backups): ?><p class="muted mb0">Aucune sauvegarde pour l'instant.</p><?php endif; ?>
    </div>
    <div class="card">
      <h2>Sauvegarde des données</h2>
      <p class="muted u-fs14">Télécharge toute la base (événements, commandes, billets, comptes) en un fichier .sql. À faire avant chaque gros événement, on n'est jamais trop prudent.</p>
      <a class="btn btn-block btn-ghost" href="<?= url('/admin/sauvegarde') ?>">Télécharger la sauvegarde</a>
    </div>
  </div>
</div>
<script>
/* 4.7 : envoi de la mise à jour par morceaux, puis installation */
(function () {
  var f = document.getElementById('upload-form'); if (!f || !window.fetch || !window.Blob || !Blob.prototype.slice) return;
  f.addEventListener('submit', function (e) {
    var input = f.querySelector('input[name=package]'), file = input && input.files[0];
    if (e.defaultPrevented || !file || f.dataset.sending === 'done') return;
    var size = parseInt(f.dataset.chunk, 10) || 1048576;
    if (file.size <= size) return; // petit fichier : envoi classique en une fois
    e.preventDefault(); if (f.dataset.sending) return; f.dataset.sending = '1';
    var total = Math.max(1, Math.ceil(file.size / size)), id = '';
    var a = new Uint8Array(12); (window.crypto || window.msCrypto).getRandomValues(a); a.forEach(function (b) { id += ('0' + b.toString(16)).slice(-2); });
    var btn = f.querySelector('button.btn-lg'), label = btn.textContent, csrf = f.querySelector('input[name=_csrf]').value;
    var send = function (i) {
      btn.disabled = true; btn.textContent = 'Envoi ' + Math.round(i / total * 100) + ' %';
      var d = new FormData(); d.append('_csrf', csrf); d.append('action', 'chunk'); d.append('upload_id', id); d.append('index', i); d.append('total', total); d.append('chunk', file.slice(i * size, (i + 1) * size), 'morceau');
      fetch(f.getAttribute('action') || location.href, { method: 'POST', body: d, credentials: 'same-origin', headers: { 'X-Requested-With': 'fetch', Accept: 'application/json' } })
        .then(function (r) { return r.json(); })
        .then(function (j) {
          if (!j.ok) throw new Error(j.error || 'Envoi interrompu.');
          if (i + 1 < total) return send(i + 1);
          btn.textContent = 'Installation…';
          f.querySelector('input[name=action]').value = 'install_chunked'; f.querySelector('input[name=upload_id]').value = id;
          input.disabled = true; f.dataset.sending = 'done'; f.submit();
        })
        .catch(function (err) { f.dataset.sending = ''; btn.disabled = false; btn.textContent = label; alert('La mise à jour n\'a pas pu être envoyée : ' + err.message); });
    };
    send(0);
  });
})();
</script>
