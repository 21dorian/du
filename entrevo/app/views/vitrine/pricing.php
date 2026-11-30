<?php
/** 4.7 : tarifs. @var array $plans, $modules */
$signup = setting('signup_open') === '1';
$hasMods = (bool)array_filter($plans, fn($p) => $p['mods']);
?>
<section class="vt-pagehead"><div class="vt-wrap vt-narrow vt-center">
  <p class="vt-eyebrow">Tarifs</p><h1>Tu ne paies que quand tu vends</h1>
  <p class="vt-lead">Billets gratuits à 0 €. Pour les billets payants, une commission par billet, que tu peux faire payer à l'acheteur. Pas de frais d'installation, pas de matériel imposé.</p></div></section>

<section class="vt-sec vt-sec-tight"><div class="vt-wrap">
  <div class="vt-plans vt-plans-<?= min(3, count($plans)) ?>">
    <?php foreach ($plans as $p): $rec = !empty($p['is_default']) && count($plans) > 1; ?>
      <article class="vt-plan <?= $rec ? 'vt-plan-rec' : '' ?>"><?php if ($rec): ?><span class="vt-plan-tag">Le plus choisi</span><?php endif; ?>
        <h2><?= e($p['name']) ?></h2>
        <?php if (!empty($p['description'])): ?><p class="vt-plan-desc"><?= e($p['description']) ?></p><?php endif; ?>
        <p class="vt-plan-price"><b><?= (int)$p['monthly_price'] ? e(money((int)$p['monthly_price'])) : '0 €' ?></b><span>par mois</span></p>
        <p class="vt-plan-fee"><b><?= e(Vitrine::pct($p['pct'])) ?> %<?= $p['fixed'] ? ' + ' . e(money($p['fixed'])) : '' ?></b> par billet payant<?= !empty($p['fee_cap']) ? ', plafonné à ' . e(money((int)$p['fee_cap'])) : '' ?></p>
        <ul class="vt-list vt-list-sm"><li>Billets gratuits : 0 €</li><li>Billetterie, scan et appli organisateur</li><li><?= $p['mods'] ? count($p['mods']) . ' module(s) avancé(s) sur ' . count($modules) : 'Tous les modules avancés' ?></li><li>Frais payables par l'acheteur</li></ul>
        <?php if ($signup): ?><a class="vt-btn vt-btn-block <?= $rec ? '' : 'vt-btn-ghost' ?>" href="<?= url('/inscription') ?>">Commencer</a><?php else: ?><a class="vt-btn vt-btn-block vt-btn-ghost" href="<?= url('/demo') ?>">Nous contacter</a><?php endif; ?>
      </article>
    <?php endforeach; ?>
    <article class="vt-plan vt-plan-custom"><h2>Sur mesure</h2><p class="vt-plan-desc">Gros volumes, festivals, réseaux de salles : un contrat avec des conditions adaptées à ton volume.</p>
      <p class="vt-plan-price"><b>Sur devis</b></p><ul class="vt-list vt-list-sm"><li>Commission dégressive selon le volume</li><li>Accompagnement au lancement</li><li>Migration de tes données</li></ul>
      <a class="vt-btn vt-btn-block vt-btn-ghost" href="<?= url('/demo') ?>">Parler à l'équipe</a></article>
  </div>
</div></section>

<section class="vt-sec vt-sec-soft"><div class="vt-wrap vt-sim-wrap">
  <div><h2>Simule ce que tu reçois</h2><p>Choisis une formule, un prix de billet et un nombre de billets : le calcul utilise les mêmes commissions que la facturation.</p></div>
  <form class="vt-sim" data-vt-sim data-plans="<?= e(json_encode(array_map(fn($p) => ['n' => $p['name'], 'pct' => $p['pct'], 'fixed' => $p['fixed'], 'cap' => (int)($p['fee_cap'] ?? 0), 'month' => (int)$p['monthly_price']], $plans), JSON_UNESCAPED_UNICODE)) ?>" onsubmit="return false">
    <div class="vt-field"><label for="sim-plan">Formule</label><select id="sim-plan"><?php foreach ($plans as $i => $p): ?><option value="<?= $i ?>"><?= e($p['name']) ?></option><?php endforeach; ?></select></div>
    <div class="vt-field-row"><div class="vt-field"><label for="sim-price">Prix du billet (€)</label><input id="sim-price" type="number" min="0" step="0.5" value="20" inputmode="decimal"></div>
      <div class="vt-field"><label for="sim-qty">Billets vendus</label><input id="sim-qty" type="number" min="0" step="10" value="500" inputmode="numeric"></div></div>
    <fieldset class="vt-field"><legend>Qui paie les frais ?</legend><label class="vt-radio"><input type="radio" name="who" value="buyer" checked> L'acheteur (ajoutés au prix)</label><label class="vt-radio"><input type="radio" name="who" value="me"> Moi (inclus dans le prix)</label></fieldset>
    <dl class="vt-sim-out" aria-live="polite"><div><dt>Frais par billet</dt><dd data-o="fee">—</dd></div><div><dt>L'acheteur paie</dt><dd data-o="pay">—</dd></div><div><dt>Tu reçois</dt><dd data-o="net">—</dd></div></dl>
  </form>
</div></section>

<?php if ($hasMods): ?>
<section class="vt-sec"><div class="vt-wrap"><header class="vt-sechead"><h2>Comparer les formules</h2></header>
  <div class="vt-tablewrap"><table class="vt-table"><thead><tr><th scope="col">Module</th><?php foreach ($plans as $p): ?><th scope="col"><?= e($p['name']) ?></th><?php endforeach; ?></tr></thead><tbody>
    <tr><th scope="row">Billetterie, scan, guichet de base, appli organisateur</th><?php foreach ($plans as $p): ?><td><?= ui_icon('check', 18) ?><span class="vt-sr">Inclus</span></td><?php endforeach; ?></tr>
    <?php foreach ($modules as $k => $l): ?><tr><th scope="row"><?= e($l) ?></th><?php foreach ($plans as $p): $in = !$p['mods'] || in_array($k, $p['mods'], true); ?><td><?= $in ? ui_icon('check', 18) . '<span class="vt-sr">Inclus</span>' : '<span class="vt-no" aria-label="Non inclus">—</span>' ?></td><?php endforeach; ?></tr><?php endforeach; ?>
  </tbody></table></div></div></section>
<?php endif; ?>

<section class="vt-sec vt-sec-soft"><div class="vt-wrap vt-narrow"><header class="vt-sechead"><h2>Questions sur les tarifs</h2></header>
  <div class="vt-faq">
    <details><summary>Les billets gratuits sont vraiment gratuits ?</summary><p>Oui : aucune commission sur les billets gratuits et les invitations, quel que soit leur nombre.</p></details>
    <details><summary>Qui paie la commission ?</summary><p>Tu choisis, événement par événement : elle s'ajoute au prix payé par l'acheteur (frais de service) ou elle est incluse dans ton prix.</p></details>
    <details><summary>Et les frais bancaires ?</summary><p>Ils dépendent du prestataire de paiement (Stripe, Mollie, PayPal ou SumUp) et de ton contrat avec lui.</p></details>
    <details><summary>Quand suis-je payé ?</summary><p>Les ventes en ligne sont reversées par virement, avec un relevé détaillé et une facture de commission chaque mois.</p></details>
    <details><summary>Je peux changer de formule ?</summary><p>Oui, à tout moment, depuis ton espace ou en contactant l'équipe.</p></details>
  </div></div></section>
<?= view('vitrine/_end') ?>
