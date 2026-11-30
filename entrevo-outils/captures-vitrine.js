// Génère les captures du produit utilisées par le site vitrine (entrevo/assets/img/vitrine/*.jpg), à partir des données de démo.
// Usage : BASE=http://127.0.0.1:8080 node entrevo-outils/captures-vitrine.js   (compte orga@demo.entrevo / demo1234)
const path = require('path'), fs = require('fs');
const BASE = process.env.BASE || 'http://127.0.0.1:8080';
const OUT = path.resolve(__dirname, '../entrevo/assets/img/vitrine'); fs.mkdirSync(OUT, { recursive: true });
const { chromium } = require('playwright');
const HIDE = '.announce,.toasts,.flash,.topbar-announce,[data-announce],.dev-banner{display:none!important}';
const desktop = [
  ['tableau-de-bord', '/pro'], ['evenement', '/pro/evenements/1'], ['tarifs', '/pro/evenements/1/tarifs'], ['guichet', '/pro/evenements/1/guichet'],
  ['controle', '/pro/evenements/1/controle'], ['statistiques', '/pro/evenements/1/stats'], ['messages', '/pro/evenements/1/messages'], ['participants', '/pro/evenements/1/participants'],
  ['cashless', '/pay/pro/e/1'], ['pc-securite', '/pro/evenements/1/pc'], ['page-evenement', '/e/festival-lumieres-d-ete', true], ['campagnes', '/pro/campagnes'],
];
const mobile = [['appli-orga', '/pro/app'], ['achat-mobile', '/e/festival-lumieres-d-ete', true], ['scan', '/scan']];
(async () => {
  const br = await chromium.launch();
  const ctx = await br.newContext({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 1.5 });
  const p = await ctx.newPage();
  await p.goto(BASE + '/connexion'); await p.fill('#email', 'orga@demo.entrevo'); await p.fill('#password', 'demo1234'); await p.click('button.btn-lg'); await p.waitForLoadState();
  const anon = await (await br.newContext({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 1.5 })).newPage();
  for (const [name, url, pub] of desktop) {
    const pg = pub ? anon : p; const r = await pg.goto(BASE + url); await pg.addStyleTag({ content: HIDE }); await pg.waitForTimeout(900);
    await pg.screenshot({ path: path.join(OUT, name + '.jpg'), type: 'jpeg', quality: 78 }); console.log(r.status(), name);
  }
  const mctx = await br.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, storageState: await ctx.storageState(), isMobile: true, hasTouch: true });
  const manon = await (await br.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true })).newPage();
  const mp = await mctx.newPage();
  for (const [name, url, pub] of mobile) {
    const pg = pub ? manon : mp; const r = await pg.goto(BASE + url); await pg.addStyleTag({ content: HIDE }); await pg.waitForTimeout(1200);
    await pg.screenshot({ path: path.join(OUT, name + '.jpg'), type: 'jpeg', quality: 78 }); console.log(r.status(), name);
  }
  await br.close();
  // conversion en WebP allégé (1280 px de large, 600 px pour le mobile) : le site pèse 4 fois moins et les paquets de mise à jour restent sous 2 Mo
  try {
    require('child_process').execFileSync('python3', ['-c', `
import os, sys
from PIL import Image
d = sys.argv[1]
for f in os.listdir(d):
    if not f.endswith('.jpg') or f == 'partage.jpg': continue
    im = Image.open(os.path.join(d, f)).convert('RGB'); w = 1280 if im.width > 1000 else 600
    im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS); im.save(os.path.join(d, f[:-4] + '.webp'), 'WEBP', quality=62, method=6)
    if f == 'tableau-de-bord.jpg': im.resize((1200, 750)).save(os.path.join(d, 'partage.jpg'), quality=72, optimize=True)
    os.remove(os.path.join(d, f))
`, OUT], { stdio: 'inherit' });
    console.log('Captures converties en WebP.');
  } catch (e) { console.log('Conversion WebP impossible (python3 + Pillow requis) : les JPEG sont conservés.'); }
})();
