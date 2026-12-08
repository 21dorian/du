<?php /** 4.8 : badges opérateurs à imprimer (code + QR). @var array $ev, $ops, $apName */ $pn = (string)setting('platform_name', 'Foulo'); ?>
<!doctype html><html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Badges opérateurs · <?= e($ev['name']) ?></title>
<style>@font-face{font-family:Archivo;font-weight:100 900;font-stretch:62% 125%;src:url(<?= e(abs_url('/assets/fonts/archivo-latin-wdth-wght.woff2')) ?>) format("woff2")}
body{font-family:Archivo,"Helvetica Neue",Arial,sans-serif;margin:24px;color:#1B1033}h1{font-size:20px;margin:0 0 4px}p{color:#6B6385;margin:0 0 20px}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(240px,1fr));gap:14px}.b{border:1px dashed #aaa;border-radius:12px;padding:16px;text-align:center;break-inside:avoid}
.b b{display:block;font-size:18px;margin-bottom:6px}.b code{display:block;font:700 22px ui-monospace,monospace;letter-spacing:.15em;margin-top:6px}.b small{color:#6B6385}
.b svg{width:150px;height:150px}@media print{body{margin:10mm}.np{display:none}}</style></head><body>
<h1>Badges opérateurs · <?= e($ev['name']) ?></h1><p>Ouvrir <?= e(abs_url('/scan')) ?> et entrer le code, ou scanner le QR code avec l'appareil photo. <button class="np" onclick="print()">Imprimer</button></p>
<div class="grid"><?php foreach ($ops as $o): $ids = array_filter(explode(',', (string)$o['ap_ids'])); ?><div class="b"><b><?= e($o['name']) ?></b><small><?= $ids ? e(implode(', ', array_map(fn($i) => $apName[(int)$i] ?? '?', $ids))) : 'Tous les postes' ?></small>
  <?= Qr::svg(abs_url('/scan', ['op' => $o['code']]), 150) ?><code><?= e($o['code']) ?></code><small><?= e($pn) ?> Scan</small></div><?php endforeach; ?></div>
<?php if (!$ops): ?><p>Aucun opérateur actif.</p><?php endif; ?></body></html>
