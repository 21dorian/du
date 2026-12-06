<?php
declare(strict_types=1);

// ---------- Affichage ----------
function e($v): string { return htmlspecialchars((string)($v ?? ''), ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8'); }

function base_path(): string
{
    static $b = null;
    if ($b === null) {
        $b = rtrim(str_replace('\\', '/', dirname($_SERVER['SCRIPT_NAME'] ?? '/')), '/');
    }
    return $b;
}

function url(string $path = '/', array $query = []): string
{
    $u = base_path() . '/' . ltrim($path, '/');
    if ($query) $u .= (str_contains($u, '?') ? '&' : '?') . http_build_query($query);
    return $u;
}

function abs_url(string $path = '/', array $query = []): string
{
    $base = rtrim((string)setting('base_url', ''), '/');
    // 2.5 : marque blanche — liens sur le domaine de l'organisateur
    if (class_exists('WhiteLabel')) {
        if (WhiteLabel::org()) $base = '';
        elseif ($mo = WhiteLabel::mailOrg()) $base = rtrim(WhiteLabel::url($mo, '/'), '/');
    }
    if ($base === '') {
        $https = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') || (($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https');
        $base = ($https ? 'https' : 'http') . '://' . ($_SERVER['HTTP_HOST'] ?? 'localhost') . base_path();
    }
    $u = $base . '/' . ltrim($path, '/');
    if ($query) $u .= (str_contains($u, '?') ? '&' : '?') . http_build_query($query);
    return $u;
}

function asset(string $path): string
{
    $f = ROOT . '/assets/' . $path;
    return url('assets/' . $path) . '?v=' . (is_file($f) ? filemtime($f) : app_version());
}

function app_version(): string
{
    static $v = null;
    if ($v === null) $v = trim((string)@file_get_contents(ROOT . '/VERSION')) ?: '0.0.0';
    return $v;
}

function redirect(string $to, array $flash = []): never
{
    foreach ($flash as $type => $msg) flash($type, $msg);
    if (!preg_match('~^https?://~', $to)) $to = url($to);
    header('Location: ' . $to, true, 303);
    exit;
}

function back(array $flash = []): never
{
    $ref = $_SERVER['HTTP_REFERER'] ?? '';
    $host = $_SERVER['HTTP_HOST'] ?? '';
    if ($ref && parse_url($ref, PHP_URL_HOST) === explode(':', $host)[0]) {
        foreach ($flash as $type => $msg) flash($type, $msg);
        header('Location: ' . $ref, true, 303);
        exit;
    }
    redirect('/', $flash);
}

function flash(?string $type = null, ?string $msg = null)
{
    if ($type !== null) { $_SESSION['flash'][] = [$type, $msg]; return null; }
    $f = $_SESSION['flash'] ?? [];
    unset($_SESSION['flash']);
    return $f;
}

function render_flash(): string
{
    $h = '';
    foreach (flash() as [$t, $m]) $h .= '<div class="flash ' . e($t) . '">' . e($m) . '</div>';
    return $h;
}

/** Rend une vue (app/views/NAME.php) avec des variables. */
function view(string $name, array $vars = []): string
{
    extract($vars, EXTR_SKIP);
    ob_start();
    require APP . '/views/' . $name . '.php';
    return (string)ob_get_clean();
}

function json_out($data, int $code = 200): never
{
    http_response_code($code);
    header('Content-Type: application/json; charset=utf-8');
    header('Cache-Control: no-store');
    echo json_encode(class_exists('I18n', false) ? I18n::data($data) : $data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function abort(int $code, string $msg = ''): never
{
    http_response_code($code);
    $titles = [403 => 'Pas par ici', 404 => 'Page introuvable', 500 => 'Oups'];
    $default = [403 => 'Cette porte est réservée au staff.', 404 => 'Cette page a quitté la soirée sans prévenir.'][$code] ?? 'Un truc a coincé.';
    echo view('layout_public', ['title' => strip_tags($titles[$code] ?? 'Erreur'), 'content' =>
        '<div class="card center auth-box"><h1>' . e($titles[$code] ?? 'Erreur') . '</h1><p class="muted">' . e($msg ?: $default) . '</p><p><a class="btn" href="' . url('/') . '">Retour à l\'accueil</a></p></div>']);
    exit;
}

// ---------- Requête ----------
function input(string $key, $default = '')
{
    $v = $_POST[$key] ?? $_GET[$key] ?? $default;
    return is_string($v) ? trim($v) : $v;
}
function is_post(): bool { return ($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'POST'; }
function checked(string $key): int { return !empty($_POST[$key]) ? 1 : 0; }

// ---------- CSRF ----------
function csrf_token(): string
{
    if (empty($_SESSION['csrf'])) $_SESSION['csrf'] = bin2hex(random_bytes(16));
    return $_SESSION['csrf'];
}
function csrf_field(): string { return '<input type="hidden" name="_csrf" value="' . e(csrf_token()) . '">'; }
function csrf_check(): void
{
    $t = $_POST['_csrf'] ?? $_SERVER['HTTP_X_CSRF'] ?? '';
    if (!is_string($t) || !hash_equals(csrf_token(), $t)) {
        http_response_code(419);
        header('Content-Type: text/html; charset=utf-8');
        exit('<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Session expirée</title><body style="font-family:Schibsted,system-ui,sans-serif;max-width:520px;margin:12vh auto;padding:0 20px;color:#1B1033"><h1 style="font-size:22px">Ta session a expiré</h1><p>Recharge la page et recommence : rien n\'a été enregistré.</p><p><a href="javascript:history.back()" style="color:#E0156F">Revenir en arrière</a></p></body>'); // 4.11 : page lisible au lieu d'un texte brut
    }
}

// ---------- Réglages de la plateforme ----------
function setting_defaults(): array
{
    return [
        'platform_name' => APP_NAME,
        'tagline' => 'Des billets, des QR codes, et des soirées réussies',
        'contact_email' => '',
        'base_url' => '',
        'company_info' => '',
        'fee_percent' => '3',
        'fee_fixed' => '50',
        'fee_mode_default' => 'buyer',
        'pending_minutes' => '20',
        'refund_fees' => '0',
        'demo_enabled' => '1',
        'stripe_enabled' => '0', 'stripe_secret' => '', 'stripe_public' => '',
        'paypal_enabled' => '0', 'paypal_client_id' => '', 'paypal_secret' => '', 'paypal_sandbox' => '1',
        'sumup_enabled' => '0', 'sumup_api_key' => '', 'sumup_merchant_code' => '',
        'mollie_enabled' => '0', 'mollie_api_key' => '',
        'smtp_host' => '', 'smtp_port' => '587', 'smtp_secure' => 'tls', 'smtp_user' => '', 'smtp_pass' => '',
        'mail_from' => '', 'mail_from_name' => '',
        'cgv' => '',
        'legal' => '',
        'signup_open' => '1',
        'primary_color' => '#E0156F',
    ];
}

function setting(string $key, $default = null)
{
    static $cache = null;
    if ($key === '__reset') { $cache = null; return null; }
    if ($cache === null) {
        $cache = setting_defaults();
        try { foreach (all('SELECT k, v FROM settings') as $r) $cache[$r['k']] = $r['v']; } catch (Throwable $e) { /* pas encore installé */ }
    }
    if (isset($GLOBALS['__setting_override'][$key])) return $GLOBALS['__setting_override'][$key];
    return $cache[$key] ?? $default;
}

function set_setting(string $key, $value): void
{
    q('REPLACE INTO settings (k, v) VALUES (?, ?)', [$key, (string)$value]);
    setting('__reset');
}

// ---------- Formats ----------
function money(?int $cents): string
{
    $v = number_format(($cents ?? 0) / 100, 2, ',', "\u{202F}");
    return $v . "\u{00A0}€";
}

function parse_money($v): int
{
    $v = str_replace([' ', "\u{00A0}", "\u{202F}", '€'], '', (string)$v);
    $v = str_replace(',', '.', $v);
    if ($v === '' || !is_numeric($v)) return 0;
    return max(0, (int)round((float)$v * 100));
}

/** 4.11 : vrai si la saisie est vide ou un montant lisible (« 12 », « 12,50 », « 12.5 € »), faux pour « abc » ou « 12,5x ». */
function money_ok($v): bool
{
    $v = str_replace([' ', "\u{00A0}", "\u{202F}", '€'], '', (string)$v);
    return $v === '' || (is_numeric(str_replace(',', '.', $v)) && (float)str_replace(',', '.', $v) >= 0);
}

function money_input(?int $cents): string { return number_format(($cents ?? 0) / 100, 2, ',', ''); }

function now(): string { return date('Y-m-d H:i:s'); }

function dt_input(?string $dt): string { return $dt ? date('Y-m-d\TH:i', strtotime($dt)) : ''; }
function dt_from_input($v): ?string { $v = trim((string)$v); if ($v === '') return null; $t = strtotime($v); return $t ? date('Y-m-d H:i:s', $t) : null; }

function fr_date(?string $dt, bool $time = true): string
{
    if (!$dt) return '';
    $t = strtotime($dt);
    $jours = ['dim.', 'lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.'];
    $mois = ['', 'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
    $s = $jours[(int)date('w', $t)] . ' ' . date('j', $t) . ' ' . $mois[(int)date('n', $t)] . ' ' . date('Y', $t);
    if ($time) $s .= ' à ' . date('H\hi', $t);
    return $s;
}

function short_date(?string $dt): string { return $dt ? date('d/m/y H:i', strtotime($dt)) : ''; }

function slugify(string $s): string
{
    $s = iconv('UTF-8', 'ASCII//TRANSLIT//IGNORE', $s) ?: $s;
    $s = strtolower(preg_replace('~[^a-zA-Z0-9]+~', '-', $s));
    return trim(substr($s, 0, 80), '-') ?: 'evenement';
}

function unique_slug(string $table, string $base, ?int $exceptId = null): string
{
    $slug = slugify($base);
    $i = 1;
    $candidate = $slug;
    while (val("SELECT id FROM `$table` WHERE slug = ?" . ($exceptId ? ' AND id <> ' . (int)$exceptId : ''), [$candidate])) {
        $candidate = $slug . '-' . (++$i);
    }
    return $candidate;
}

function random_code(int $len): string
{
    $alpha = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    $s = '';
    for ($i = 0; $i < $len; $i++) $s .= $alpha[random_int(0, strlen($alpha) - 1)];
    return $s;
}

function token(int $bytes = 20): string { return rtrim(strtr(base64_encode(random_bytes($bytes)), '+/', '-_'), '='); }

function is_email(string $s): bool { return (bool)filter_var($s, FILTER_VALIDATE_EMAIL); }

function badge(string $status): string
{
    $map = [
        'paid' => ['Payée', 'green'], 'pending' => ['En attente', 'orange'], 'cancelled' => ['Annulée', 'red'],
        'refunded' => ['Remboursée', 'red'], 'expired' => ['Expirée', 'grey'], 'valid' => ['Valide', 'green'],
        'draft' => ['Brouillon', 'grey'], 'published' => ['En vente', 'green'], 'closed' => ['Clôturé', 'orange'],
        'active' => ['Actif', 'green'], 'suspended' => ['Suspendu', 'red'],
    ];
    [$l, $c] = $map[$status] ?? [$status, 'grey'];
    return '<span class="badge ' . $c . '">' . e($l) . '</span>';
}

function method_label(string $m): string { return ['online' => 'En ligne', 'guichet' => 'Guichet', 'invitation' => 'Invitation', 'partner' => 'Partenaire', 'gratuit' => 'Gratuit', 'free' => 'Gratuit', 'import' => 'Import', 'accred' => 'Accréditation', 'resale' => 'Revente'][$m] ?? $m; }
function role_label(string $r): string { return ['superadmin' => 'Super-admin', 'owner' => 'Responsable', 'manager' => 'Gestionnaire', 'scanner' => 'Contrôleur', 'cashless' => 'Équipe cashless', 'operator' => 'Exploitant'][$r] ?? $r; }
function provider_label(?string $p): string { return ['stripe' => 'Stripe', 'paypal' => 'PayPal', 'sumup' => 'SumUp', 'mollie' => 'Mollie', 'alma' => 'Alma', 'demo' => 'Démo', 'free' => 'Gratuit',
    // 4.11 : moyens de paiement du guichet et de l'appli (plus de « cb » brut dans les fiches et les exports)
    'cb' => 'Carte bancaire', 'especes' => 'Espèces', 'cheque' => 'Chèque', 'virement' => 'Virement', 'mixte' => 'Mixte', 'pass' => 'Pass Culture / chèque-vacances', 'offert' => 'Offert', 'autre' => 'Autre',
    'online' => 'En ligne', 'guichet' => 'Guichet', 'invitation' => 'Invitation'][$p ?? ''] ?? (string)$p; }
/** 4.11 : canal de vente lisible. */
function channel_label(?string $c): string { return ['web' => 'Site', 'online' => 'En ligne', 'guichet' => 'Guichet', 'appli' => 'Appli organisateur', 'widget' => 'Widget', 'reservation' => 'Réservation', 'stock' => 'Billets imprimés',
    'complement' => 'Complément de commande', 'invitation' => 'Invitation', 'partenaire' => 'Partenaire', 'partner' => 'Partenaire', 'revente' => 'Revente', 'groupe' => 'Groupe', 'import' => 'Import', 'caisse' => 'Caisse', 'card' => 'Carte'][$c ?? ''] ?? (string)$c; }

function csv_download(string $filename, array $rows): never
{
    header('Content-Type: text/csv; charset=utf-8');
    header('Content-Disposition: attachment; filename="' . $filename . '"');
    $out = fopen('php://output', 'w');
    fwrite($out, "\xEF\xBB\xBF");
    foreach ($rows as $r) fputcsv($out, $r, ';', '"', '\\');
    fclose($out);
    exit;
}

function upload_image(string $field): ?string
{
    if (empty($_FILES[$field]) || $_FILES[$field]['error'] === UPLOAD_ERR_NO_FILE) return null;
    $f = $_FILES[$field];
    if ($f['error'] !== UPLOAD_ERR_OK) throw new RuntimeException('Envoi de l\'image impossible (code ' . $f['error'] . ').');
    $maxMb = max(1, (int)(setting('max_upload_mb', '5') ?: 5));
    if ($f['size'] > $maxMb * 1024 * 1024) throw new RuntimeException('Image trop lourde (' . $maxMb . ' Mo maximum).');
    $info = @getimagesize($f['tmp_name']);
    $ext = ['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp', 'image/gif' => 'gif'][$info['mime'] ?? ''] ?? null;
    if (!$ext) throw new RuntimeException('Format d\'image non accepté (JPG, PNG, WebP ou GIF).');
    $dir = ROOT . '/uploads/' . date('Y-m');
    if (!is_dir($dir)) mkdir($dir, 0755, true);
    $name = token(12) . '.' . $ext;
    if (!move_uploaded_file($f['tmp_name'], $dir . '/' . $name)) throw new RuntimeException('Enregistrement de l\'image impossible.');
    return 'uploads/' . date('Y-m') . '/' . $name;
}

function log_line(string $file, string $line): void
{
    @file_put_contents(STORAGE . '/logs/' . $file . '.log', '[' . now() . '] ' . $line . "\n", FILE_APPEND);
}

/** « il y a 5 min », « hier », … */
function ago(?string $dt): string
{
    if (!$dt) return '';
    $s = time() - strtotime($dt);
    if ($s < 60) return 'à l\'instant';
    if ($s < 3600) return 'il y a ' . intdiv($s, 60) . ' min';
    if ($s < 86400) return 'il y a ' . intdiv($s, 3600) . ' h';
    if ($s < 172800) return 'hier';
    if ($s < 7 * 86400) return 'il y a ' . intdiv($s, 86400) . ' j';
    return date('d/m/y', strtotime($dt));
}

/** « Dans 3 j 4 h », « Dans 2 h 15 min », « C'est parti ! » (rendu serveur du compte à rebours). */
function ago_until(int $ts): string
{
    $s = $ts - time();
    if ($s <= 0) return 'C\'est parti !';
    $d = intdiv($s, 86400); $h = intdiv($s % 86400, 3600); $m = intdiv($s % 3600, 60);
    if ($d > 0) return 'Dans ' . $d . ' j ' . $h . ' h';
    if ($h > 0) return 'Dans ' . $h . ' h ' . str_pad((string)$m, 2, '0', STR_PAD_LEFT) . ' min';
    return 'Dans ' . max(1, $m) . ' min';
}

/** Bouton vers une fonction en développement (ouvre sa page de présentation). */
function soon_btn(string $key, string $label, string $area = 'pro', string $cls = 'btn btn-sm btn-light'): string
{
    if ($area === 'pro' && ($f = Features::get($key)) && $f['status'] !== 'soon' && !empty($f['url'])) return '<a class="' . e($cls) . '" href="' . e(url($f['url'])) . '">' . e($label) . '</a>'; // 4.0 : sorti du développement
    return '<a class="' . e($cls) . ' soon-btn" href="' . e(url('/' . $area . '/bientot/' . $key)) . '" title="En développement : bientôt disponible">' . e($label) . ' <span class="soon-pill dev">dév</span></a>';
}

/** Option (case à cocher grisée) d'une fonction en développement. */
function soon_opt(string $key, string $label, string $desc = '', string $area = 'pro'): string
{
    return '<a class="soon-opt" href="' . e(url('/' . $area . '/bientot/' . $key)) . '" title="En développement : bientôt disponible"><span class="soon-box" aria-hidden="true"></span>'
        . '<span class="grow"><b>' . e($label) . '</b>' . ($desc !== '' ? '<small>' . e($desc) . '</small>' : '') . '</span><span class="soon-pill dev">dév</span></a>';
}

/** Carte regroupant plusieurs options en développement. */
function soon_card(string $title, array $opts, string $area = 'pro'): string
{
    if ($area === 'pro') { $opts = array_filter($opts, fn($k) => ($f = Features::get((string)$k)) === null || $f['status'] === 'soon', ARRAY_FILTER_USE_KEY); if (!$opts) return ''; } // 4.0
    $h = '<div class="card soon-card"><div class="card-head"><h2>' . e($title) . '</h2><span class="soon-pill">En développement</span></div><div class="soon-opts">';
    foreach ($opts as $key => [$label, $desc]) $h .= soon_opt($key, $label, $desc, $area);
    return $h . '</div></div>';
}

/**
 * Fichier envoyé par formulaire, rangé hors d'accès public (storage/<dossier>/), jamais servi directement.
 * @return array{file:string, original:string, mime:string, size:int}
 */
function store_private_upload(string $field, string $dir, int $maxMb = 10): array
{
    $f = $_FILES[$field] ?? null;
    if (!$f || ($f['error'] ?? UPLOAD_ERR_NO_FILE) === UPLOAD_ERR_NO_FILE) throw new RuntimeException('Choisis un fichier.');
    if ($f['error'] !== UPLOAD_ERR_OK) throw new RuntimeException('Envoi interrompu (fichier trop lourd ?).');
    if ($f['size'] > $maxMb * 1048576) throw new RuntimeException('Fichier trop lourd (' . $maxMb . ' Mo maximum).');
    $types = ['application/pdf' => 'pdf', 'image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document' => 'docx', 'application/msword' => 'doc',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' => 'xlsx', 'application/vnd.ms-excel' => 'xls', 'text/plain' => 'txt', 'application/zip' => 'zip'];
    $mime = function_exists('mime_content_type') ? (string)mime_content_type($f['tmp_name']) : (string)$f['type'];
    if (!isset($types[$mime])) throw new RuntimeException('Format refusé : PDF, image, Word, Excel ou texte uniquement.');
    $sub = trim(preg_replace('~[^a-z0-9/_-]~i', '', $dir), '/');
    $abs = STORAGE . '/' . $sub;
    if (!is_dir($abs)) mkdir($abs, 0750, true);
    $name = token(16) . '.' . $types[$mime];
    if (!move_uploaded_file($f['tmp_name'], $abs . '/' . $name)) throw new RuntimeException('Impossible d\'enregistrer le fichier.');
    return ['file' => $sub . '/' . $name, 'original' => mb_substr(basename((string)$f['name']), 0, 190), 'mime' => $mime, 'size' => (int)$f['size']];
}

/** Sert un fichier privé (après contrôle des droits par l'appelant). */
function send_private_file(string $rel, string $name, string $mime, bool $inline = true): never
{
    $abs = realpath(STORAGE . '/' . $rel);
    if (!$abs || !str_starts_with($abs, realpath(STORAGE)) || !is_file($abs)) abort(404);
    header('Content-Type: ' . $mime);
    header('Content-Length: ' . filesize($abs));
    header('X-Content-Type-Options: nosniff');
    header('Content-Disposition: ' . ($inline && preg_match('~^(application/pdf|image/)~', $mime) ? 'inline' : 'attachment') . '; filename="' . str_replace('"', '', $name) . '"');
    readfile($abs);
    exit;
}

function delete_private_file(string $rel): void
{
    $abs = realpath(STORAGE . '/' . $rel);
    if ($abs && str_starts_with($abs, realpath(STORAGE)) && is_file($abs)) @unlink($abs);
}

function human_size(int $b): string { return $b >= 1048576 ? number_format($b / 1048576, 1, ',', ' ') . ' Mo' : max(1, (int)round($b / 1024)) . ' Ko'; }

/** Lien public vers une fonction « Bientôt disponible ». */
function pub_soon(string $key, string $label, string $cls = 'soon-chip'): string
{
    return '<a class="' . e($cls) . '" href="' . e(url('/bientot/' . $key)) . '" title="Bientôt disponible">' . e($label) . ' <span class="soon-tag">bientôt</span></a>';
}


/** Champ du formulaire personnalisé de l'organisateur (page Infos et tiroir d'achat). */
const COUNTRIES = ['France', 'Belgique', 'Suisse', 'Luxembourg', 'Canada', 'Allemagne', 'Espagne', 'Italie', 'Portugal', 'Pays-Bas', 'Royaume-Uni', 'Irlande', 'Autriche', 'Pologne', 'Monaco', 'Maroc', 'Algérie', 'Tunisie', 'Sénégal', "Côte d'Ivoire", 'États-Unis', 'Autre pays'];

function custom_field_html(array $f, string $name, string $val): string
{
    $req = $f['required'] ? ' required' : '';
    $id = 'x' . md5($name);
    // 4.2 : question conditionnelle (affichée seulement si une autre réponse vaut …)
    $cond = !empty($f['cond_field']) ? ' data-cond-field="' . (int)$f['cond_field'] . '" data-cond-value="' . e((string)$f['cond_value']) . '"' : '';
    $help = !empty($f['help']) ? '<small>' . e((string)$f['help']) . '</small>' : '';
    if ($f['type'] === 'title') return '<div class="field form-title"' . $cond . ' data-fid="' . (int)$f['id'] . '"><h3>' . e($f['label']) . '</h3>' . $help . '</div>';
    $h = '<div class="field"' . $cond . ' data-fid="' . (int)$f['id'] . '"><label for="' . $id . '">' . e($f['label']) . ($f['required'] ? ' *' : '') . '</label>';
    switch ($f['type']) {
        case 'textarea': $h .= '<textarea id="' . $id . '" name="' . e($name) . '"' . $req . '>' . e($val) . '</textarea>'; break;
        case 'select': case 'country':
            $h .= '<select id="' . $id . '" name="' . e($name) . '"' . $req . '><option value="">— Choisir —</option>';
            foreach ($f['type'] === 'country' ? COUNTRIES : field_options($f) as $o) $h .= '<option' . ($o === $val ? ' selected' : '') . '>' . e($o) . '</option>';
            $h .= '</select>'; break;
        case 'checkbox':
            $h = '<div class="field"' . $cond . ' data-fid="' . (int)$f['id'] . '"><label class="check"><input type="checkbox" name="' . e($name) . '" value="1"' . ($val || ($val === '' && !empty($f['default_on'])) ? ' checked' : '') . $req . '> ' . e($f['label']) . ($f['required'] ? ' *' : '') . '</label>'; break;
        case 'file':
            $h .= '<input type="file" id="' . $id . '" name="' . e($name) . '" accept=".jpg,.jpeg,.png,.gif,.pdf,.doc,.docx"' . $req . '>'; if ($help === '') $help = '<small>JPG, PNG, PDF ou Word, 5 Mo maximum.</small>'; break;
        default:
            $type = ['date' => 'date', 'email' => 'email', 'phone' => 'tel', 'number' => 'number'][$f['type']] ?? 'text';
            $h .= '<input type="' . $type . '" id="' . $id . '" name="' . e($name) . '" value="' . e($val) . '"' . $req . '>';
    }
    return $h . $help . '</div>';
}

/** 4.2 : fichier envoyé dans un formulaire d'inscription (champ imbriqué « a[b][c] »). @return array{tmp:string,name:string,size:int,error:int}|null */
function posted_file(string $name): ?array
{
    $parts = preg_split('~[\[\]]+~', $name, -1, PREG_SPLIT_NO_EMPTY);
    $root = array_shift($parts);
    if (empty($_FILES[$root])) return null;
    $out = [];
    foreach (['tmp_name' => 'tmp', 'name' => 'name', 'size' => 'size', 'error' => 'error'] as $k => $o) { $v = $_FILES[$root][$k]; foreach ($parts as $p) { if (!is_array($v) || !array_key_exists($p, $v)) return null; $v = $v[$p]; } $out[$o] = $v; }
    return (int)$out['error'] === UPLOAD_ERR_OK && is_uploaded_file((string)$out['tmp']) ? $out : null;
}

/** Icônes fines (trait 1,75, style « SF Symbols ») utilisées à la place des emojis. */
function ui_icon(string $name, int $size = 20): string
{
    static $p = [
        'plus' => '<path d="M12 5v14M5 12h14"/>',
        'menu' => '<path d="M4 7h16M4 12h16M4 17h16"/>',
        'external' => '<path d="M14 4h6v6M20 4l-9 9"/><path d="M18 14v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1h5"/>',
        'copy' => '<rect x="8" y="8" width="12" height="12" rx="2"/><path d="M16 8V5a1 1 0 0 0-1-1H5a1 1 0 0 0-1 1v10a1 1 0 0 0 1 1h3"/>',
        'pencil' => '<path d="M4 20h4L19 9l-4-4L4 16z"/><path d="m13.5 6.5 4 4"/>',
        'trash' => '<path d="M4 7h16M10 11v6M14 11v6M6 7l1 13h10l1-13M9 7V4h6v3"/>',
        'search' => '<circle cx="11" cy="11" r="6.5"/><path d="m20 20-4.2-4.2"/>',
        'flash' => '<path d="M13 3 5 14h6l-1 7 8-11h-6z"/>',
        'ticket' => '<path d="M3 8a2 2 0 0 0 2-2h14a2 2 0 0 0 2 2v2a2 2 0 0 0 0 4v2a2 2 0 0 0-2 2H5a2 2 0 0 0-2-2v-2a2 2 0 0 0 0-4z"/><path d="M14 6v12" stroke-dasharray="2 2"/>',
        'store' => '<path d="M4 9l1.5-5h13L20 9"/><path d="M4 9v10h16V9"/><path d="M4 9h16"/><path d="M10 19v-5h4v5"/>',
        'gift' => '<rect x="3" y="8" width="18" height="4" rx="1"/><path d="M5 12v8h14v-8M12 8v12"/><path d="M12 8S10.5 4 8 4a2 2 0 0 0 0 4zM12 8s1.5-4 4-4a2 2 0 0 1 0 4z"/>',
        'mail' => '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M3 7l9 6 9-6"/>',
        'send' => '<path d="M21 3L10 14"/><path d="M21 3l-7 18-4-7-7-4z"/>',
        'scan' => '<path d="M4 8V5a1 1 0 0 1 1-1h3M16 4h3a1 1 0 0 1 1 1v3M20 16v3a1 1 0 0 1-1 1h-3M8 20H5a1 1 0 0 1-1-1v-3"/><path d="M7 12h10"/>',
        'download' => '<path d="M12 4v11M7 10l5 5 5-5"/><path d="M5 20h14"/>',
        'megaphone' => '<path d="M3 10v4a1 1 0 0 0 1 1h3l6 4V5L7 9H4a1 1 0 0 0-1 1z"/><path d="M17 9a4 4 0 0 1 0 6"/>',
        'calendar' => '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>',
        'chart' => '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
        'euro' => '<path d="M17 6a7 7 0 1 0 0 12"/><path d="M4 10h9M4 14h9"/>',
        'users' => '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0"/><path d="M16 4.5a3.5 3.5 0 0 1 0 7M18 14a6 6 0 0 1 3.5 6"/>',
        'link' => '<path d="M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1"/><path d="M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1"/>',
        'check' => '<path d="M5 12.5l4.5 4.5L19 7"/>',
        'clock' => '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
        'info' => '<circle cx="12" cy="12" r="9"/><path d="M12 11v6M12 7.5v.5"/>',
        'lock' => '<rect x="4" y="11" width="16" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/>',
        'star' => '<path d="M12 3.5l2.6 5.3 5.9.9-4.3 4.1 1 5.8L12 16.9l-5.2 2.7 1-5.8L3.5 9.7l5.9-.9z"/>',
        'shield' => '<path d="M12 3l8 3v6c0 4.5-3.4 8.3-8 9-4.6-.7-8-4.5-8-9V6z"/>',
        'help' => '<circle cx="12" cy="12" r="9"/><path d="M9.5 9a2.5 2.5 0 1 1 3.5 2.3c-.6.3-1 .9-1 1.7M12 17v.5"/>',
        'doc' => '<path d="M6 3h8l4 4v14H6z"/><path d="M14 3v4h4M9 12h6M9 16h6"/>',
        'sparkles' => '<path d="M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8z"/><path d="M19 15l.8 2.2L22 18l-2.2.8L19 21l-.8-2.2L16 18l2.2-.8z"/>',
        'settings' => '<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z"/>',
        'bag' => '<path d="M5 8h14l-1 13H6z"/><path d="M9 8V6a3 3 0 0 1 6 0v2"/>',
        'pin' => '<path d="M12 21s-7-6.3-7-12a7 7 0 0 1 14 0c0 5.7-7 12-7 12z"/><circle cx="12" cy="9" r="2.5"/>',
        'cart' => '<circle cx="9" cy="20" r="1.3"/><circle cx="18" cy="20" r="1.3"/><path d="M2 3h3l2.5 12.5h11.5L21 7H6"/>',
        'refund' => '<path d="M3 12a9 9 0 1 0 3-6.7"/><path d="M3 4v5h5"/>',
        'x' => '<path d="M6 6l12 12M18 6L6 18"/>',
    ];
    $d = $p[$name] ?? $p['sparkles'];
    return '<svg class="ui-ico" width="' . $size . '" height="' . $size . '" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' . $d . '</svg>';
}

/** Icône d'une fonction du catalogue selon sa catégorie. */
function feature_icon(array $f): string
{
    return ui_icon(['sell' => 'ticket', 'market' => 'megaphone', 'onsite' => 'scan', 'money' => 'euro', 'team' => 'users', 'connect' => 'link'][$f['cat'] ?? ''] ?? 'sparkles');
}

/** Durée lisible entre deux dates (« 2 h », « 3 j »). */
function ago_between(string $a, string $b): string
{
    $m = max(0, (int)round((strtotime($b) - strtotime($a)) / 60));
    return $m < 60 ? $m . ' min' : ($m < 1440 ? round($m / 60, 1) . ' h' : round($m / 1440, 1) . ' j');
}

function month_fr(string $ym): string
{
    $m = ['01' => 'janvier', '02' => 'février', '03' => 'mars', '04' => 'avril', '05' => 'mai', '06' => 'juin', '07' => 'juillet', '08' => 'août', '09' => 'septembre', '10' => 'octobre', '11' => 'novembre', '12' => 'décembre'];
    return ($m[substr($ym, 5, 2)] ?? '') . ' ' . substr($ym, 0, 4);
}

/**
 * 2.3 : mise en forme légère pour les pages éditables (aucun HTML accepté) :
 * « ## Titre », « ### Sous-titre », « - élément », **gras**, *italique*, [texte](https://lien), paragraphes.
 */
function rich_text(string $src): string
{
    $out = []; $list = false; $para = [];
    $inline = function (string $t): string {
        $t = e($t);
        $t = preg_replace('~\*\*(.+?)\*\*~', '<b>$1</b>', $t);
        $t = preg_replace('~(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?!\w)~', '<i>$1</i>', $t);
        return preg_replace_callback('~\[([^\]]+)\]\(((?:https?://|/|mailto:)[^\s)]+)\)~', fn($m) => '<a href="' . $m[2] . '"' . (str_starts_with($m[2], 'http') ? ' target="_blank" rel="noopener"' : '') . '>' . $m[1] . '</a>', $t);
    };
    $flush = function () use (&$para, &$out, $inline) { if ($para) { $out[] = '<p>' . implode('<br>', array_map($inline, $para)) . '</p>'; $para = []; } };
    foreach (preg_split('~\R~', $src) as $line) {
        $l = rtrim($line);
        if (preg_match('~^\s*[-•]\s+(.+)$~', $l, $m)) { $flush(); if (!$list) { $out[] = '<ul>'; $list = true; } $out[] = '<li>' . $inline($m[1]) . '</li>'; continue; }
        if ($list) { $out[] = '</ul>'; $list = false; }
        if ($l === '') { $flush(); continue; }
        if (preg_match('~^(#{2,3})\s+(.+)$~', $l, $m)) { $flush(); $h = strlen($m[1]); $out[] = "<h$h>" . $inline($m[2]) . "</h$h>"; continue; }
        $para[] = $l;
    }
    $flush(); if ($list) $out[] = '</ul>';
    return implode("\n", $out);
}

/** 4.11 : SIRET (14 chiffres, clé de Luhn ; exception La Poste) ou numéro RNA d'association (W + 9 chiffres). */
function siret_ok(?string $v): bool
{
    $v = strtoupper(preg_replace('~[\s.-]+~', '', (string)$v));
    if (preg_match('~^W\d{9}$~', $v)) return true;
    if (!preg_match('~^\d{14}$~', $v)) return false;
    if (str_starts_with($v, '356000000')) return array_sum(str_split($v)) % 5 === 0;
    $sum = 0;
    foreach (str_split(strrev($v)) as $i => $c) { $d = (int)$c * ($i % 2 ? 2 : 1); $sum += $d > 9 ? $d - 9 : $d; }
    return $sum % 10 === 0;
}

function iban_valid(?string $iban): bool
{
    $i = strtoupper(preg_replace('~\s+~', '', (string)$iban));
    if (!preg_match('~^[A-Z]{2}\d{2}[A-Z0-9]{10,30}$~', $i)) return false;
    $r = substr($i, 4) . substr($i, 0, 4);
    $num = preg_replace_callback('~[A-Z]~', fn($m) => (string)(ord($m[0]) - 55), $r);
    $mod = 0;
    foreach (str_split($num, 7) as $part) $mod = (int)(($mod . $part) % 97);
    return $mod === 1;
}


/** 4.0 : limite simple par clé (formulaires publics). true = autorisé. */
function rate_limit(string $key, int $max, int $seconds): bool
{
    $f = STORAGE . '/logs/.rl-' . md5($key);
    [$n, $t] = is_file($f) ? array_map('intval', explode(':', (string)@file_get_contents($f)) + [0, 0]) : [0, time()];
    if (time() - $t > $seconds) { $n = 0; $t = time(); }
    if ($n >= $max) return false;
    @file_put_contents($f, ($n + 1) . ':' . $t);
    return true;
}

function client_ip(): string { return (string)($_SERVER['REMOTE_ADDR'] ?? '0.0.0.0'); }

/**
 * 4.2.1 (accessibilité) : relie chaque <label> à son champ quand la vue ne l'a pas fait
 * (« <label>Nom</label><input …> », éventuellement à travers un conteneur de suffixe) : id généré + attribut for.
 */
function a11y_html(string $html): string
{
    if (!str_contains($html, '<label')) return $html;
    static $n = 0;
    return preg_replace_callback(
        '~<label((?:(?!\bfor=)[^>])*)>((?:(?!</label>|<input|<select|<textarea).){0,400}?)</label>(\s*(?:<(?:div|span)\b[^>]*>\s*){0,2})<(input|select|textarea)\b((?:(?!\bid=)[^>])*?)(/?)>~su',
        function ($m) use (&$n) {
            if (preg_match('~type=["\'](?:hidden|submit|button|checkbox|radio)["\']~i', $m[5])) return $m[0];
            $id = 'f' . (++$n) . '-' . substr(md5($m[2]), 0, 4);
            return '<label' . $m[1] . ' for="' . $id . '">' . $m[2] . '</label>' . $m[3] . '<' . $m[4] . ' id="' . $id . '"' . $m[5] . $m[6] . '>';
        }, $html) ?? $html;
}

/** 4.12 : modèles de CGV et de mentions légales à compléter (rien n'est publié tant que le super-admin n'enregistre pas). */
function legal_templates(): array
{
    $p = (string)setting('platform_name', 'Foulo');
    $fees = setting('refund_fees') === '1' ? 'Les frais de service sont remboursés avec le billet.' : 'Les frais de service ne sont pas remboursés, sauf annulation de l\'événement par l\'organisateur.';
    $cgv = "Conditions générales de vente\n\n"
        . "1. Objet\n{$p} est une plateforme de billetterie exploitée par [raison sociale, forme juridique, capital, adresse, RCS/SIRET]. Elle vend des billets au nom et pour le compte des organisateurs d'événements. L'organisateur de chaque événement est indiqué sur sa page ; il est seul responsable de l'événement.\n\n"
        . "2. Commande\nLa commande est ferme après paiement. Les billets sont envoyés par e-mail à l'adresse indiquée et restent disponibles dans l'espace « Mes billets ». Vérifie ton adresse avant de valider.\n\n"
        . "3. Prix\nLes prix sont indiqués en euros, toutes taxes comprises. Des frais de service peuvent s'ajouter ; ils sont affichés avant le paiement.\n\n"
        . "4. Paiement\nLe paiement se fait en ligne auprès de nos prestataires de paiement sécurisés. Les places sont réservées pendant une durée limitée ; au-delà, elles sont remises en vente.\n\n"
        . "5. Droit de rétractation\nConformément à l'article L221-28 12° du Code de la consommation, l'achat d'un billet pour un événement à date déterminée n'ouvre pas droit à rétractation.\n\n"
        . "6. Annulation, report et remboursement\nEn cas d'annulation de l'événement par l'organisateur, le billet est remboursé. En cas de report, le billet reste valable pour la nouvelle date [préciser les conditions de remboursement]. Hors annulation, un remboursement n'est possible que si l'organisateur l'a prévu pour l'événement. {$fees}\n\n"
        . "7. Billets et accès\nChaque billet comporte un code unique, valable pour une seule entrée. Toute copie est refusée après le premier passage. La revente hors de la plateforme est interdite (loi du 27 juin 1919). L'organisateur peut refuser l'accès en cas de non-respect de son règlement.\n\n"
        . "8. Données personnelles\nLes données collectées servent à traiter la commande et l'accès à l'événement. Elles sont transmises à l'organisateur. Tu peux exercer tes droits (accès, rectification, suppression) en écrivant à [adresse e-mail].\n\n"
        . "9. Réclamations et médiation\nPour toute réclamation : [adresse e-mail]. En cas de litige, tu peux recourir gratuitement au médiateur de la consommation [nom et coordonnées du médiateur].\n\n"
        . "10. Droit applicable\nLes présentes conditions sont soumises au droit français.";
    $legal = "Mentions légales\n\n"
        . "Éditeur : [raison sociale], [forme juridique] au capital de [montant], [adresse], RCS [ville] [numéro], TVA [numéro].\n"
        . "Directeur de la publication : [nom].\n"
        . "Contact : " . ((string)setting('contact_email') ?: '[adresse e-mail]') . "\n\n"
        . "Hébergeur : [nom de l'hébergeur, adresse, téléphone].\n\n"
        . "Données personnelles : responsable de traitement [raison sociale] ; contact [adresse e-mail].";
    return ['cgv' => $cgv, 'legal' => $legal];
}
