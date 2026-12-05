<?php
/**
 * Fabrique un paquet de mise à jour Entrevo (maj-X.Y.Z.zip) à déposer dans Super-admin › Mises à jour.
 *
 * Usage (depuis la racine du dépôt) :
 *   php entrevo-outils/creer-maj.php <version> <référence-git-de-départ> "<notes>" [dossier-sortie]
 * Exemple :
 *   php entrevo-outils/creer-maj.php 1.1.0 v1.0.0 "Ajout du plan de salle" livraisons
 *
 * Le paquet contient tous les fichiers de entrevo/ modifiés ou ajoutés depuis la référence git,
 * la liste des fichiers supprimés, et le fichier VERSION mis à jour.
 */
declare(strict_types=1);
if (PHP_SAPI !== 'cli') exit("En ligne de commande uniquement.\n");
[$self, $version, $from, $notes, $out] = array_pad($argv, 5, null);
if (!$version || !$from) exit("Usage : php creer-maj.php <version> <ref-git> \"<notes>\" [dossier-sortie]\n");
if (!preg_match('~^\d+\.\d+\.\d+$~', $version)) exit("Version invalide (format X.Y.Z).\n");
$repo = dirname(__DIR__);
$app = $repo . '/entrevo';
$out = $out ? rtrim($out, '/') : $repo . '/livraisons';
if (!is_dir($out)) mkdir($out, 0755, true);

// version minimale = celle du commit de départ (et non le VERSION actuel, qui peut déjà avoir été monté)
$current = trim((string)shell_exec('cd ' . escapeshellarg($repo) . ' && git show ' . escapeshellarg($from . ':entrevo/VERSION') . ' 2>/dev/null'))
    ?: trim((string)file_get_contents($app . '/VERSION'));
file_put_contents($app . '/VERSION', $version . "\n");

$diff = shell_exec('cd ' . escapeshellarg($repo) . ' && git diff --name-status ' . escapeshellarg($from) . ' -- entrevo/ && git ls-files --others --exclude-standard -- entrevo/');
$changed = [];
$deleted = [];
foreach (preg_split('~\R~', trim((string)$diff)) as $line) {
    if ($line === '') continue;
    $parts = preg_split('~\t~', $line);
    if (count($parts) === 1) { $changed[] = $parts[0]; continue; } // fichier non suivi
    $st = $parts[0][0];
    if ($st === 'D') $deleted[] = $parts[1];
    elseif ($st === 'R') { $deleted[] = $parts[1]; $changed[] = $parts[2]; }
    else $changed[] = $parts[1];
}
$changed[] = 'entrevo/VERSION';
$protected = ['entrevo/config.php', 'entrevo/storage/', 'entrevo/uploads/', 'entrevo/maj-secours.php'];
$keep = fn($p) => !array_filter($protected, fn($x) => $p === rtrim($x, '/') || str_starts_with($p, $x));
$changed = array_values(array_unique(array_filter($changed, $keep)));
$deleted = array_values(array_unique(array_filter($deleted, $keep)));

$zipPath = $out . '/maj-' . $version . '.zip';
@unlink($zipPath);
// 4.12 : empreinte de chaque fichier + signature Ed25519 de maj.json (clé privée hors du dépôt)
$sums = [];
foreach ($changed as $p) if (is_file($repo . '/' . $p)) $sums[substr($p, 8)] = hash_file('sha256', $repo . '/' . $p);
$manifest = json_encode([
    'app' => 'entrevo', 'version' => $version, 'version_min' => $current, 'date' => date('c'),
    'notes' => (string)$notes, 'supprimer' => array_map(fn($p) => substr($p, 8), $deleted), 'empreinte' => empreinte($sums),
], JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
$keyFile = getenv('ENTREVO_CLE_SIGNATURE') ?: (getenv('HOME') . '/.entrevo/cle-signature.txt');
$signed = false;
$zip = new ZipArchive();
$zip->open($zipPath, ZipArchive::CREATE);
$zip->addFromString('maj.json', $manifest);
if (is_file($keyFile) && function_exists('sodium_crypto_sign_detached')) {
    $sk = base64_decode(trim((string)file_get_contents($keyFile)), true);
    if ($sk !== false && strlen($sk) === SODIUM_CRYPTO_SIGN_SECRETKEYBYTES) { $zip->addFromString('maj.sig', base64_encode(sodium_crypto_sign_detached($manifest, $sk))); $signed = true; }
}
foreach ($sums as $rel => $_) { $zip->addFile($app . '/' . $rel, 'fichiers/' . $rel); $zip->setCompressionName('fichiers/' . $rel, ZipArchive::CM_DEFLATE, 9); }
$zip->close();
echo $signed ? "Paquet signé.\n" : "ATTENTION : paquet NON signé (clé introuvable : $keyFile). Il faudra confirmer avec le mot de passe à l'installation.\n";
echo "Paquet créé : $zipPath\n";
echo "  de $current vers $version — " . count($changed) . " fichier(s), " . count($deleted) . " suppression(s)\n";
foreach ($changed as $p) echo "  + $p\n";
foreach ($deleted as $p) echo "  - $p\n";

/** Empreinte globale : SHA-256 des lignes « chemin<TAB>sha256 » triées (même calcul que Updater::digest). */
function empreinte(array $sums): string
{
    ksort($sums, SORT_STRING);
    $s = '';
    foreach ($sums as $rel => $h) $s .= $rel . "\t" . $h . "\n";
    return hash('sha256', $s);
}
