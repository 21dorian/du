// Scénario de test Entrevo (Playwright). Voir README.md. Variables : BASE (URL du site), CAPTURES (dossier des captures).
// 4.7 : site vitrine (accueil, fonctionnalités, solutions, tarifs) : pages, liens internes, images, accessibilité de base, menus, onglets, simulateur, mobile, référencement, réglage de la page d'accueil.
const __os = require('os'), __path = require('path'), __fs = require('fs');
const BASE = process.env.BASE || 'http://127.0.0.1:8080';
const CAPT = (process.env.CAPTURES || __path.join(__os.tmpdir(), 'entrevo-captures')) + '/'; __fs.mkdirSync(CAPT, { recursive: true });
const { chromium } = require('playwright'); const { execSync } = require('child_process');
const sql = (q) => execSync(`mysql --default-character-set=utf8mb4 -N entrevo -e "${q}"`).toString().trim();
const out = (k, v) => console.log(k.padEnd(26), String(v).replace(/\s+/g, ' ').slice(0, 230));
const PAGES = ['/', '/fonctionnalites', '/fonctionnalites/billetterie', '/fonctionnalites/jour-j', '/fonctionnalites/cashless', '/fonctionnalites/marketing', '/fonctionnalites/pilotage', '/fonctionnalites/applis',
  '/solutions/festivals', '/solutions/salles', '/solutions/associations', '/solutions/salons', '/tarifs', '/organisateurs'];
(async () => { const br = await chromium.launch(); const errs = [];
  const p = await (await br.newContext({ viewport: { width: 1440, height: 900 }, reducedMotion: 'reduce' })).newPage(); p.on('pageerror', e => errs.push(e.message));
  const scroll = (pg) => pg.evaluate(async () => { for (let y = 0; y < document.body.scrollHeight; y += 700) { scrollTo(0, y); await new Promise(r => setTimeout(r, 40)); } });
  const links = new Set(); const bad = [];
  for (const u of PAGES) {
    const r = await p.goto(BASE + u); await scroll(p);
    const a = await p.evaluate(() => ({
      h1: document.querySelectorAll('h1').length, title: document.title, desc: !!document.querySelector('meta[name=description]'), canon: !!document.querySelector('link[rel=canonical]'),
      noAlt: [...document.querySelectorAll('img')].filter(i => !i.hasAttribute('alt')).length,
      broken: [...document.querySelectorAll('img')].filter(i => i.complete && i.naturalWidth === 0).map(i => i.src),
      unnamed: [...document.querySelectorAll('a,button')].filter(x => !(x.innerText.trim() || x.getAttribute('aria-label') || x.querySelector('.vt-sr'))).length,
      soon: /bientôt|en préparation/i.test(document.body.innerText),
      links: [...document.querySelectorAll('a[href]')].map(x => x.getAttribute('href')).filter(h => h.startsWith('/') || h.startsWith(location.origin)) }));
    a.links.forEach(l => links.add(l.replace(BASE, '').split('#')[0].split('?')[0] || '/'));
    if (r.status() !== 200 || a.h1 !== 1 || !a.desc || !a.canon || a.noAlt || a.broken.length || a.unnamed || a.soon) bad.push(`${u} ${r.status()} h1=${a.h1} alt=${a.noAlt} cassées=${a.broken.length} sans-nom=${a.unnamed}${a.soon ? ' « bientôt »' : ''}`);
  }
  out('Pages vitrine', PAGES.length + ' · problèmes : ' + (bad.length ? bad.join(' | ') : 'aucun'));
  const dead = [];
  for (const l of [...links].filter(l => !/\.(jpg|png|css|js|svg)$/.test(l) && !l.startsWith('/assets'))) { const r = await p.request.get(BASE + l, { maxRedirects: 5 }); if (r.status() >= 400) dead.push(r.status() + ' ' + l); }
  out('Liens internes', links.size + ' testés · cassés : ' + (dead.length ? dead.join(', ') : 'aucun'));

  // menus, onglets, simulateur
  await p.goto(BASE + '/'); await p.focus('[data-vt-dd] button'); await p.keyboard.press('Enter');
  out('Menu Fonctionnalités', (await p.locator('[data-vt-dd].open .vt-ddpanel a').count()) + ' liens · Échap ferme : ' + await p.keyboard.press('Escape').then(() => p.locator('[data-vt-dd].open').count()).then(n => n === 0));
  await p.focus('[role=tab][aria-selected=true]'); await p.keyboard.press('ArrowRight');
  out('Onglets (flèche droite)', await p.locator('[role=tab][aria-selected=true]').innerText() + ' · panneaux visibles ' + await p.locator('[role=tabpanel]:not([hidden])').count());
  await p.screenshot({ path: CAPT + 'vitrine-accueil.png' });
  await p.goto(BASE + '/tarifs'); await p.fill('#sim-price', '30'); await p.fill('#sim-qty', '100'); await p.check('input[name=who][value=me]');
  const pl = sql("SELECT CONCAT(IFNULL(fee_percent,''),'|',IFNULL(fee_fixed,''),'|',monthly_price) FROM plans WHERE active=1 AND public=1 ORDER BY sort, monthly_price, id LIMIT 1").split('|');
  const pct = pl[0] === '' ? 3 : parseFloat(pl[0]), fx = pl[1] === '' ? 50 : parseInt(pl[1], 10), fee = Math.round(3000 * pct / 100) + fx;
  out('Simulateur', `frais ${await p.textContent('[data-o=fee]')} (attendu ${(fee / 100).toFixed(2).replace('.', ',')} €) · reçu ${await p.textContent('[data-o=net]')} (attendu ${((3000 - fee) * 100 / 100 - pl[2] / 100).toFixed(2)})`);
  out('Comparatif formules', (await p.locator('.vt-table tbody tr').count()) + ' lignes · ' + (await p.locator('.vt-plan').count()) + ' formules');
  // mobile
  const m = await (await br.newContext({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, reducedMotion: 'reduce' })).newPage(); m.on('pageerror', e => errs.push(e.message));
  const over = []; for (const u of PAGES) { await m.goto(BASE + u); const d = await m.evaluate(() => document.documentElement.scrollWidth - innerWidth); if (d > 0) over.push(u + ' +' + d); }
  out('Mobile débordement', over.length ? over.join(', ') : 'aucun');
  await m.goto(BASE + '/'); await m.click('[data-vt-burger]'); out('Menu mobile', (await m.locator('#vt-nav.open').count() ? 'ouvert' : 'FERMÉ') + ' · ' + await m.getAttribute('[data-vt-burger]', 'aria-expanded'));
  await m.screenshot({ path: CAPT + 'vitrine-mobile-menu.png' });
  // référencement
  const sm = await (await p.request.get(BASE + '/sitemap.xml')).text(); const rb = await (await p.request.get(BASE + '/robots.txt')).text();
  out('sitemap.xml', (sm.match(/<loc>/g) || []).length + ' adresses · robots ' + (rb.includes('Sitemap:') ? 'ok' : 'MANQUE'));
  const ld = await p.goto(BASE + '/').then(() => p.evaluate(() => JSON.parse(document.querySelector('script[type="application/ld+json"]').textContent)['@type']));
  out('Données structurées', ld);
  // agenda et réglage de la page d'accueil
  await p.goto(BASE + '/evenements'); out('Agenda /evenements', (await p.locator('.searchbar').count()) ? 'ok' : 'MANQUE');
  const prev = sql("SELECT IFNULL((SELECT v FROM settings WHERE k='home_mode'),'')");
  sql("REPLACE INTO settings (k, v) VALUES ('home_mode', 'agenda')"); await p.goto(BASE + '/'); const ag = await p.locator('.searchbar').count();
  if (prev) sql(`REPLACE INTO settings (k, v) VALUES ('home_mode', '${prev}')`); else sql("DELETE FROM settings WHERE k='home_mode'");
  await p.goto(BASE + '/'); out('Réglage page d\'accueil', `agenda=${ag ? 'agenda' : '?'} · vitrine=${(await p.locator('.vt-hero').count()) ? 'vitrine' : '?'}`);
  out('Catalogue « bientôt »', execSync(`php -r '$_SERVER["HTTP_HOST"]="x";require "${__path.resolve(__dirname, '../entrevo/app/bootstrap.php')}"; echo implode(", ", array_keys(array_filter(Features::all(), fn($f) => $f["status"] === "soon")));'`).toString());
  // connecté (organisateur) : lien « Mon espace » à la place de « Connexion »
  await p.goto(BASE + '/connexion'); await p.fill('#email', 'orga@demo.entrevo'); await p.fill('#password', 'demo1234'); await p.click('button.btn-lg'); await p.waitForLoadState();
  const logged = []; for (const u of ['/', '/tarifs', '/fonctionnalites/cashless']) { const r = await p.goto(BASE + u); logged.push(r.status() + ' ' + u); }
  out('Connecté', logged.join(', ') + ' · ' + (await p.locator('.vt-nav a:has-text("Mon espace")').count() ? 'Mon espace ok' : 'Mon espace MANQUE'));
  out('JS', JSON.stringify(errs)); await br.close(); })();
