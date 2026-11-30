<?php $signup = setting('signup_open') === '1'; ?>
<section class="vt-end"><div class="vt-wrap"><h2>On en parle ?</h2><p>Crée ta billetterie en cinq minutes, ou montre-nous ton projet en visio.</p>
  <div class="vt-cta vt-center"><?php if ($signup): ?><a class="vt-btn vt-btn-lg vt-btn-light" href="<?= url('/inscription') ?>">Créer ma billetterie</a><?php endif; ?><a class="vt-btn vt-btn-lg <?= $signup ? 'vt-btn-outline-light' : 'vt-btn-light' ?>" href="<?= url('/demo') ?>">Demander une démo</a></div></div></section>
