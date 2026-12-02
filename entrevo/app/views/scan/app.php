<!doctype html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="theme-color" content="#17112F">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<title>Scan · <?= e(setting('platform_name')) ?></title>
<link rel="manifest" href="<?= url('/scan/manifest.webmanifest') ?>">
<link rel="apple-touch-icon" href="<?= url('assets/img/icon-192.png') ?>">
<link rel="icon" href="<?= url('assets/img/icon.svg') ?>" type="image/svg+xml">
<link rel="stylesheet" href="<?= asset('css/app.css') ?>">
<link rel="stylesheet" href="<?= asset('css/scan.css') ?>">
<style>:root{--primary:<?= e(setting('primary_color', '#5B3DF5')) ?>}</style>
</head>
<body class="pub scan-app" data-base="<?= e(base_path()) ?>" data-logged="<?= $u ? '1' : '0' ?>" data-csrf="<?= e(csrf_token()) ?>" data-op="<?= !empty($_SESSION['scan_op']) ? '1' : '0' ?>" data-v="<?= e(app_version()) ?>">

<!-- Pas connecté -->
<section class="screen" id="s-login" hidden>
  <div class="screen-center">
    <div class="logo" style="justify-content:center;margin-bottom:26px"><?= view('partials/logo') ?><span><?= e(setting('platform_name')) ?> Scan</span></div>
    <h1>Prêt à scanner ?</h1>
    <p class="muted">Entre le code opérateur donné par l'organisation (ou scanne son QR code avec l'appareil photo).</p>
    <form id="op-form" class="op-form" autocomplete="off"><label class="sr-only" for="op-code">Code opérateur</label><input id="op-code" inputmode="text" autocapitalize="characters" spellcheck="false" maxlength="12" placeholder="Code opérateur" required><button class="btn btn-lg btn-block">Commencer</button><p class="op-err" id="op-err" role="alert" hidden></p></form>
    <p class="muted u-fs14 center">Tu as un compte organisateur ou contrôleur ?</p>
    <a class="btn btn-ghost btn-block" href="<?= url('/connexion', ['suite' => '/scan']) ?>">Me connecter avec mon compte</a>
  </div>
</section>

<!-- Choix de l'événement -->
<section class="screen" id="s-events" hidden>
  <header class="scan-head"><div class="logo"><?= view('partials/logo') ?><span>Scan</span></div><button class="icon-btn" data-go="menu" aria-label="Menu"><?= ui_icon('menu', 20) ?></button></header>
  <div class="scan-pad">
    <p class="muted mb0" id="hello"></p>
    <h1>Quel événement ?</h1>
    <div id="events-list" class="pick-list"></div>
    <p class="muted center" id="events-empty" hidden>Aucun événement à contrôler pour l'instant</p>
  </div>
</section>

<!-- Préparation : point d'accès + sens -->
<section class="screen" id="s-setup" hidden>
  <header class="scan-head"><button class="icon-btn" data-go="events" aria-label="Retour">←</button><b id="setup-title" class="head-title"></b><span></span></header>
  <div class="scan-pad">
    <div id="session-box" hidden><h2>Quelle date ?</h2><div id="session-list" class="pick-list"></div><div class="mt"></div></div>
    <h2>Quelle porte ?</h2>
    <div id="ap-list" class="pick-list"></div>
    <h2 class="mt">Dans quel sens ?</h2>
    <div class="seg"><button data-dir="in" class="on">Entrée</button><button data-dir="out">Sortie</button></div>
    <p class="muted u-fs14" id="reentry-note"></p>
    <div class="dl-box" id="dl-box"><span id="dl-text">Téléchargement des billets…</span><div class="bar"><i id="dl-bar" style="width:0"></i></div></div>
    <ul class="ready" id="ready" aria-label="Prêt pour la soirée"></ul>
    <button type="button" class="dl-again" id="dl-again">Tout retélécharger</button>
    <button class="btn btn-lg btn-block mt" id="start-btn" disabled>C'est parti</button>
  </div>
</section>

<!-- Scanner -->
<section class="screen" id="s-scan" hidden>
  <header class="scan-head">
    <button class="icon-btn" data-go="setup" aria-label="Changer de porte">←</button>
    <div class="head-title"><b id="scan-ev"></b><small id="scan-ap"></small></div>
    <span class="gauge-chip" id="gauge" hidden title="Jauge : personnes sur place / capacité"></span>
    <button type="button" class="net" id="net" title="Réseau" data-go="menu"><i></i><em id="pending"></em></button>
    <button class="icon-btn" data-go="menu" aria-label="Menu"><?= ui_icon('menu', 20) ?></button>
  </header>
  <div class="pc-msg" id="pc-msg" hidden role="alert"><span class="pc-msg-tag">PC <small id="pc-msg-at"></small></span><span class="pc-msg-text" id="pc-msg-text"></span><button type="button" id="pc-msg-ok">OK</button></div>
  <div class="nfc-bar" id="nfc-bar" hidden role="status"><span id="nfc-text"></span><button type="button" id="nfc-stop">Arrêter</button></div>
  <div class="cam" id="cam">
    <video id="video" playsinline muted></video>
    <canvas id="canvas" hidden></canvas>
    <div class="cam-frame"></div>
    <div class="cam-off" id="cam-off" hidden>
      <p>Caméra éteinte</p>
      <button class="btn" id="cam-start">Activer la caméra</button>
      <small class="muted" id="cam-msg"></small>
    </div>
    <button class="icon-btn torch" id="torch" hidden aria-label="Lampe"><?= ui_icon('flash', 20) ?></button>
    <button type="button" class="dir-pill" id="dir-pill" aria-label="Changer le sens (entrée / sortie)">Entrée</button>
  </div>
  <div class="result idle" id="result">
    <div class="r-badge" id="r-badge" aria-hidden="true"><svg viewBox="0 0 72 72"><circle class="rb-track" cx="36" cy="36" r="30"/><circle class="rb-arc" cx="36" cy="36" r="30" pathLength="100"/><path class="rb-check" d="M24 37l8 8 16-17"/><path class="rb-cross" d="M27 27l18 18M45 27L27 45"/></svg><span id="r-initials"></span></div>
    <div class="r-txt">
    <div class="result-label" id="r-label">Vise un QR code</div>
    <div class="result-name" id="r-name">Ou tape le code en dessous</div>
    <div class="result-info" id="r-info"></div>
    </div>
    <div class="result-rule" id="r-rule" hidden><i id="r-rule-color"></i><b id="r-rule-text"></b></div>
    <button class="linklike result-undo" id="r-undo" hidden>Annuler ce passage</button>
  </div>
  <form class="manual" id="manual" autocomplete="off">
    <input id="manual-input" placeholder="Code billet ou douchette" autocapitalize="characters" spellcheck="false" enterkeyhint="go">
    <button class="btn" type="submit">OK</button>
    <button class="btn btn-ghost" type="button" id="search-btn" aria-label="Chercher par nom"><?= ui_icon('search', 20) ?></button>
  </form>
  <div class="counters">
    <div><b id="c-checked">0</b><small>entrés</small></div>
    <div><b id="c-sold">0</b><small>billets</small></div>
    <div><b id="c-inside">0</b><small>sur place</small></div>
    <div><b id="c-mine">0</b><small>par toi</small></div>
  </div>
</section>

<!-- Recherche par nom -->
<section class="screen overlay" id="s-search" hidden>
  <header class="scan-head"><button class="icon-btn" data-close="search" aria-label="Fermer"><?= ui_icon('x', 20) ?></button><b class="head-title">Chercher un nom</b><span></span></header>
  <div class="scan-pad">
    <input id="search-input" type="search" placeholder="Nom, prénom ou code…" autocomplete="off">
    <div id="search-list" class="search-list"></div>
  </div>
</section>

<!-- Liste des invités -->
<section class="screen overlay" id="s-guests" hidden>
  <header class="scan-head"><button class="icon-btn" data-close="guests" aria-label="Fermer"><?= ui_icon('x', 20) ?></button><b class="head-title">Liste des invités</b><span></span></header>
  <div class="scan-pad">
    <input id="guests-input" type="search" placeholder="Filtrer par nom…" autocomplete="off" aria-label="Filtrer les invités">
    <p class="muted u-fs13" id="guests-count"></p>
    <div id="guests-list" class="search-list"></div>
  </div>
</section>

<!-- Historique de l'appareil -->
<section class="screen overlay" id="s-history" hidden>
  <header class="scan-head"><button class="icon-btn" data-close="history" aria-label="Fermer"><?= ui_icon('x', 20) ?></button><b class="head-title">Mes derniers passages</b><span></span></header>
  <div class="scan-pad"><p class="muted u-mt0">Les 150 derniers passages scannés sur ce téléphone. Une erreur ? Annule-la ici.</p><div id="history-list" class="search-list"></div></div>
</section>

<!-- Stats en direct -->
<section class="screen overlay" id="s-stats" hidden>
  <header class="scan-head"><button class="icon-btn" data-close="stats" aria-label="Fermer"><?= ui_icon('x', 20) ?></button><b class="head-title">En direct</b><span></span></header>
  <div class="scan-pad" id="stats-body"><p class="muted">Chargement…</p></div>
</section>

<!-- Menu -->
<section class="screen overlay" id="s-menu" hidden>
  <header class="scan-head"><button class="icon-btn" data-close="menu" aria-label="Fermer"><?= ui_icon('x', 20) ?></button><b class="head-title">Menu</b><span></span></header>
  <div class="scan-pad pick-list">
    <button class="pick" id="m-history"><b>Mes derniers passages</b><small>Voir et annuler une erreur</small></button>
    <button class="pick" id="m-stats"><b>Stats en direct</b><small>Par porte, par heure, file d'attente</small></button>
    <button class="pick" id="m-guests"><b>Liste des invités</b><small>Invitations et accréditations, sans QR code</small></button>
    <button class="pick" id="m-nfc"><b>Lire les bracelets NFC</b><small id="m-nfc-info">Approche le bracelet du téléphone</small></button>
    <button class="pick" id="m-link"><b>Associer des bracelets</b><small>Scanne le billet, puis approche le bracelet</small></button>
    <button class="pick" id="m-sync"><b>Synchroniser maintenant</b><small id="m-sync-info"></small></button>
    <button class="pick" id="m-conflicts"><b>Doublons détectés</b><small id="m-conflicts-info">Billets entrés sur deux appareils hors ligne</small></button>
    <button class="pick" id="m-instant"><b>Validation instantanée</b><small id="m-instant-info"></small></button>
    <button class="pick" id="m-syncfreq"><b>Synchronisation automatique</b><small id="m-syncfreq-info"></small></button>
    <button class="pick" id="m-terminal"><b>Mode terminal (gâchette)</b><small id="m-terminal-info"></small></button>
    <button class="pick" id="m-device"><b>Nom de cet appareil</b><small id="m-device-info"></small></button>
    <button class="pick" id="m-pin"><b>Code de verrouillage</b><small id="m-pin-info"></small></button>
    <button class="pick" id="m-lock"><b>Verrouiller maintenant</b><small>Le scan reste possible ; le menu demande le code</small></button>
    <button class="pick" id="m-end"><b>Terminer le contrôle</b><small>Envoie tout, puis efface les billets de cet appareil</small></button>
    <button class="pick" id="m-sound"><b>Son</b><small id="m-sound-info"></small></button>
    <button class="pick" id="m-awake"><b>Écran toujours allumé</b><small id="m-awake-info"></small></button>
    <button class="pick" data-go="events"><b>Changer d'événement</b></button>
    <button class="pick" id="m-home" hidden><b>Changer d'appli ou de site</b><small>Retour à l'accueil d'Entrevo Pro</small></button>
    <a class="pick" href="<?= url('/') ?>"><b>Retour au site</b></a>
    <form method="post" action="<?= url('/deconnexion') ?>" id="logout-form"><input type="hidden" name="_csrf" value="<?= e(csrf_token()) ?>"><button class="pick" style="width:100%"><b>Me déconnecter</b><small>Les passages pas encore envoyés seront perdus : synchronise avant.</small></button></form>
  </div>
</section>

<!-- 4.8 : doublons entre appareils -->
<section class="screen overlay" id="s-conflicts" hidden>
  <header class="scan-head"><button class="icon-btn" data-close="conflicts" aria-label="Fermer"><?= ui_icon('x', 20) ?></button><b class="head-title">Doublons détectés</b><span></span></header>
  <div class="scan-pad"><p class="muted u-mt0">Billets acceptés hors ligne par cet appareil alors qu'ils étaient déjà entrés ailleurs. Signale-les au responsable : ils figurent aussi dans le rapport de contrôle.</p><div id="conflicts-list" class="search-list"></div></div>
</section>

<!-- 4.8 : verrouillage par code -->
<section class="screen overlay lock" id="s-lock" hidden>
  <div class="screen-center">
    <h1 id="lock-title">Code de verrouillage</h1>
    <p class="muted" id="lock-help">Tape le code pour continuer.</p>
    <div class="pin-dots" id="pin-dots" aria-live="polite"></div>
    <div class="pin-pad" id="pin-pad"><?php foreach ([1, 2, 3, 4, 5, 6, 7, 8, 9] as $n): ?><button type="button" data-pin="<?= $n ?>"><?= $n ?></button><?php endforeach; ?><button type="button" data-pin="cancel" aria-label="Annuler">Annuler</button><button type="button" data-pin="0">0</button><button type="button" data-pin="del" aria-label="Effacer">←</button></div>
    <p class="op-err" id="pin-err" role="alert" hidden></p>
  </div>
</section>

<div class="flash-screen" id="flash"></div>
<script src="<?= asset('js/jsQR.js') ?>"></script>
<script src="<?= asset('js/scan.js') ?>"></script>
</body>
</html>
