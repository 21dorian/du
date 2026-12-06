// Ajoute au projet Android les modules natifs Entrevo (NFC, terminal Nepting) et les autorisations nécessaires. Sans effet si c'est déjà fait.
const fs = require('fs'), path = require('path');
const root = path.join(__dirname, '..'), app = path.join(root, 'android', 'app', 'src', 'main');
if (!fs.existsSync(app)) { console.error('Projet Android absent : lance d\'abord « npx cap add android ».'); process.exit(1); }
const pkgDir = path.join(app, 'java', 'fr', 'entrevo', 'caisse');
fs.mkdirSync(pkgDir, { recursive: true });
for (const f of fs.readdirSync(path.join(root, 'native', 'android'))) fs.copyFileSync(path.join(root, 'native', 'android', f), path.join(pkgDir, f));
// icônes Foulo Caisse (générées par entrevo-outils/icones-android.js ; remplacent l'icône Capacitor par défaut)
const res = path.join(root, 'native', 'res');
if (fs.existsSync(res)) for (const d of fs.readdirSync(res)) for (const f of fs.readdirSync(path.join(res, d))) { fs.mkdirSync(path.join(app, 'res', d), { recursive: true }); fs.copyFileSync(path.join(res, d, f), path.join(app, 'res', d, f)); }
const bg = path.join(app, 'res', 'values', 'ic_launcher_background.xml');
if (fs.existsSync(bg)) fs.writeFileSync(bg, fs.readFileSync(bg, 'utf8').replace(/<color name="ic_launcher_background">[^<]*<\/color>/, '<color name="ic_launcher_background">#FF3D8B</color>'));
// nom affiché sous l'icône : repris de capacitor.config.json (cap sync ne le met pas à jour)
const str = path.join(app, 'res', 'values', 'strings.xml'), appName = JSON.parse(fs.readFileSync(path.join(root, 'capacitor.config.json'), 'utf8')).appName;
if (fs.existsSync(str)) fs.writeFileSync(str, fs.readFileSync(str, 'utf8').replace(/(<string name="(?:app_name|title_activity_main)">)[^<]*</g, '$1' + appName + '<'));
const mf = path.join(app, 'AndroidManifest.xml');
let x = fs.readFileSync(mf, 'utf8');
const add = [
  '<uses-permission android:name="android.permission.NFC" />',
  '<uses-feature android:name="android.hardware.nfc" android:required="false" />',
  '<uses-permission android:name="android.permission.CAMERA" />',
  '<uses-feature android:name="android.hardware.camera" android:required="false" />',
  '<uses-permission android:name="android.permission.VIBRATE" />',
].filter((l) => !x.includes(l));
if (add.length) { x = x.replace(/(\s*)<application/, '$1' + add.join('$1') + '$1<application'); fs.writeFileSync(mf, x); }
console.log('Android : modules Entrevo copiés, ' + add.length + ' autorisation(s) ajoutée(s).');
