// Scénario de test Entrevo (Playwright). Voir README.md. Variables : BASE (URL du site), CAPTURES (dossier des captures).
// 4.8 : contrôle d'accès hors ligne — opérateur par code/QR, téléchargement complet de 12 000 billets, scan sans réseau, validation instantanée,
// doublon entre deux appareils hors ligne, pastille de synchro, code PIN, mode terminal (gâchette), fin de contrôle, effacement à distance, rapport.
const __os = require('os'), __path = require('path'), __fs = require('fs');
const BASE = process.env.BASE || 'http://127.0.0.1:8080';
const CAPT = (process.env.CAPTURES || __path.join(__os.tmpdir(), 'entrevo-captures')) + '/'; __fs.mkdirSync(CAPT, { recursive: true });
const N = parseInt(process.env.BILLETS || '12000', 10);
const { chromium } = require('playwright'); const { execSync } = require('child_process');
const sql = (q) => execSync(`mysql --default-character-set=utf8mb4 -N entrevo -e "${q}"`).toString().trim();
const out = (k, v) => console.log(k.padEnd(28), String(v).replace(/\s+/g, ' ').slice(0, 230));
(async () => {
  const ev = execSync(`php ${__path.resolve(__dirname, 'controle-seed.php')} ${N}`).toString().trim();
  const br = await chromium.launch(); const errs = [];
  // espace pro : créer deux opérateurs
  const pro = await (await br.newContext({ viewport: { width: 1440, height: 1000 } })).newPage(); pro.on('pageerror', e => errs.push('pro: ' + e.message)); pro.on('dialog', d => d.accept());
  await pro.goto(BASE + '/connexion'); await pro.fill('#email', 'orga@demo.entrevo'); await pro.fill('#password', 'demo1234'); await pro.click('button.btn-lg'); await pro.waitForLoadState();
  const team = BASE + '/pro/evenements/' + ev + '/controle/equipe';
  for (const name of ['Porte A', 'Porte B']) { await pro.goto(team); const f = pro.locator('form:has(input[name=action][value=add])'); await f.locator('input[name=name]').fill(name); await f.locator('button').click(); await pro.waitForLoadState(); }
  const [codeA, codeB] = sql(`SELECT GROUP_CONCAT(code ORDER BY id) FROM scan_operators WHERE event_id=${ev}`).split(',');
  out('Opérateurs créés', codeA + ', ' + codeB);
  await pro.screenshot({ path: CAPT + 'controle-equipe.png', fullPage: true });
  const code = sql(`SELECT code FROM tickets WHERE event_id=${ev} AND status='valid' ORDER BY id DESC LIMIT 1`);
  const code2 = sql(`SELECT code FROM tickets WHERE event_id=${ev} AND status='valid' ORDER BY id DESC LIMIT 1 OFFSET 5`);
  const ref = sql(`SELECT o.ref FROM orders o WHERE o.event_id=${ev} AND o.status='paid' ORDER BY o.id LIMIT 1`);

  // appareil A : connexion par le lien du QR code, téléchargement complet
  const device = async (opCode, label) => {
    const ctx = await br.newContext({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true });
    const p = await ctx.newPage(); p.on('pageerror', e => errs.push(label + ': ' + e.message)); p.on('dialog', d => { p.lastDialog = d.message(); d.accept(); });
    await p.goto(BASE + '/scan?op=' + opCode); await p.waitForSelector('#s-events:not([hidden])', { timeout: 15000 });
    const t0 = Date.now(); await p.locator('#events-list .pick', { hasText: 'Festival test contrôle' }).first().click();
    await p.waitForFunction(() => /billets sur cet appareil/.test(document.getElementById('dl-text').textContent), null, { timeout: 120000 });
    out(label + ' téléchargement', ((Date.now() - t0) / 1000).toFixed(1) + ' s · ' + (await p.textContent('#dl-text')));
    out(label + ' prêt hors ligne', (await p.locator('#ready li').allInnerTexts()).join(' | '));
    await p.locator('#ap-list .pick', { hasText: label === 'A' ? 'Entrée A' : 'Entrée B' }).click();
    return [ctx, p];
  };
  const [ctxA, A] = await device(codeA, 'A');
  await A.screenshot({ path: CAPT + 'controle-preparation.png', fullPage: true });
  await A.click('#start-btn'); await A.waitForSelector('#s-scan:not([hidden])');
  const [ctxB, B] = await device(codeB, 'B'); await B.click('#start-btn'); await B.waitForSelector('#s-scan:not([hidden])');

  // les deux appareils perdent le réseau et scannent le même billet
  await ctxA.setOffline(true); await ctxB.setOffline(true);
  const scan = async (p, c) => { await p.fill('#manual-input', c); const t = Date.now(); await p.press('#manual-input', 'Enter'); await p.waitForFunction(() => !document.getElementById('result').classList.contains('idle')); const ms = Date.now() - t;
    return (await p.textContent('#r-label')).trim() + ' · ' + (await p.textContent('#r-name')).trim() + ' · ' + (await p.textContent('#r-info')).trim() + ' (' + ms + ' ms)'; };
  out('A hors ligne, billet 1', await scan(A, code));
  await A.screenshot({ path: CAPT + 'controle-scan-ok.png' });
  out('A hors ligne, même billet', await scan(A, code));
  out('B hors ligne, même billet', await scan(B, code));
  out('B hors ligne, billet 2', await scan(B, code2));
  out('Pastille hors ligne A', (await A.getAttribute('#net', 'class')) + ' · ' + (await A.textContent('#pending')));
  // retour du réseau : A synchronise d'abord, puis B → doublon détecté
  await ctxA.setOffline(false); await A.click('#net'); await A.click('#m-sync'); await A.waitForTimeout(2500); await A.click('[data-close=menu]');
  await ctxB.setOffline(false); await B.click('#net'); await B.click('#m-sync'); await B.waitForTimeout(3500);
  out('Doublons en base', sql(`SELECT CONCAT(COUNT(*), ' · ', IFNULL(MAX(CONCAT(holder,' / 1er : ',IFNULL(first_device,'?'),' à ',TIME(first_at))),'')) FROM scan_conflicts WHERE event_id=${ev}`));
  await B.click('[data-close=menu]').catch(() => {}); await B.click('#net'); await B.click('#m-conflicts');
  out('B liste des doublons', (await B.locator('#conflicts-list').innerText()).replace(/\n/g, ' · '));
  await B.screenshot({ path: CAPT + 'controle-doublons.png' }); await B.click('[data-close=conflicts]');
  out('Pastille après synchro A', await A.getAttribute('#net', 'class'));
  out('Entrées en base', sql(`SELECT CONCAT(SUM(result='ok'),' ok, ',SUM(result='already'),' déjà, hors ligne ',SUM(offline)) FROM scans WHERE event_id=${ev}`));

  // recherche par numéro de commande (A en ligne)
  await A.click('#search-btn'); await A.fill('#search-input', ref.toLowerCase().slice(0, 6)); await A.waitForTimeout(200);
  out('Recherche par commande', (await A.locator('#search-list .search-item').count()) + ' résultat(s) pour ' + ref.slice(0, 6));
  await A.click('[data-close=search]');

  // mode terminal (gâchette d'un PDA = clavier rapide + Entrée)
  await A.click('#net'); await A.click('#m-terminal'); await A.click('[data-close=menu]');
  const code3 = sql(`SELECT code FROM tickets WHERE event_id=${ev} AND status='valid' ORDER BY id DESC LIMIT 1 OFFSET 9`);
  await A.locator('body').click({ position: { x: 5, y: 400 } }).catch(() => {}); await A.evaluate(() => document.activeElement && document.activeElement.blur());
  await A.keyboard.type(code3, { delay: 8 }); await A.keyboard.press('Enter'); await A.waitForTimeout(300);
  out('Mode terminal (gâchette)', (await A.textContent('#r-label')).trim() + ' · caméra ' + ((await A.locator('#cam-off').isVisible()) ? 'masquée' : 'active'));
  await A.screenshot({ path: CAPT + 'controle-terminal.png' });

  // code PIN : le menu le demande ensuite
  await A.click('#net'); await A.click('#m-pin');
  for (const k of '2580') await A.click(`#pin-pad [data-pin="${k}"]`); await A.click('.pin-ok');
  for (const k of '2580') await A.click(`#pin-pad [data-pin="${k}"]`); await A.click('.pin-ok');
  await A.click('#net'); const locked = await A.locator('#s-lock:not([hidden])').count();
  for (const k of '2580') await A.click(`#pin-pad [data-pin="${k}"]`); await A.waitForTimeout(200);
  out('Code PIN', (locked ? 'menu verrouillé' : 'menu NON verrouillé') + ' · après le code : ' + ((await A.locator('#s-menu:not([hidden])').count()) ? 'menu ouvert' : 'menu fermé'));
  await A.click('[data-close=menu]');

  // fin de contrôle sur B : tout est envoyé, puis les billets sont effacés
  await B.click('#net'); await B.click('#m-end'); await B.waitForTimeout(2500);
  out('B fin de contrôle', (await B.evaluate(() => JSON.stringify(JSON.parse(localStorage.getItem('entrevo:cfg')).offline))) + ' · écran ' + ((await B.locator('#s-events:not([hidden])').count()) ? 'événements' : '?'));
  const idbLeft = await B.evaluate(evId => new Promise(r => { const q = indexedDB.open('entrevo-scan', 1); q.onsuccess = () => { const g = q.result.transaction('kv').objectStore('kv').get('ev:' + evId); g.onsuccess = () => r(g.result ? 'encore là' : 'effacés'); }; }), ev);
  out('B billets sur l\'appareil', idbLeft);

  // effacement à distance de A depuis l'espace pro
  for (let i = 0; i < 45 && sql(`SELECT COUNT(*) FROM scan_devices WHERE event_id=${ev}`) === '0'; i++) await A.waitForTimeout(1000); // le signal de vie part toutes les 30 s
  await pro.goto(team); await pro.locator('tr', { hasText: 'Porte A' }).last().locator('button[value=wipe]').click().catch(async () => { await pro.locator('button[value=wipe]').first().click(); });
  await pro.waitForLoadState();
  await A.reload(); await A.waitForTimeout(4000);
  out('A effacement à distance', (A.lastDialog || 'pas d\'alerte') + ' · ' + sql(`SELECT CONCAT('demandé ',wipe_at IS NOT NULL,', fait ',wiped_at IS NOT NULL) FROM scan_devices WHERE event_id=${ev} AND operator_id=(SELECT id FROM scan_operators WHERE code='${codeA}')`));

  // rapport de contrôle
  await pro.goto(BASE + '/pro/evenements/' + ev + '/controle/rapport'); await pro.screenshot({ path: CAPT + 'controle-rapport.png', fullPage: true });
  out('Rapport', (await pro.locator('.kpi b').allInnerTexts()).join(' | '));
  for (const x of ['participation', 'scans', 'doublons']) { const r = await pro.request.get(BASE + '/pro/evenements/' + ev + '/controle/rapport?export=' + x); out('Export ' + x, r.status() + ' · ' + ((await r.text()).split('\n').length - 1) + ' lignes'); }
  await pro.goto(team); out('Appareils', (await pro.locator('.table-card:last-of-type tbody tr').allInnerTexts()).map(t => t.replace(/\s+/g, ' ').slice(0, 70)).join(' | '));
  const m = await (await br.newContext({ viewport: { width: 390, height: 844 }, storageState: await pro.context().storageState() })).newPage();
  for (const u of ['/controle/equipe', '/controle/rapport', '/acces']) { await m.goto(BASE + '/pro/evenements/' + ev + u); out('Mobile débordement', u + ' ' + await m.evaluate(() => document.documentElement.scrollWidth - innerWidth)); }
  out('JS', JSON.stringify(errs));
  await br.close();
  if (!process.env.GARDER) execSync(`php ${__path.resolve(__dirname, 'nettoyer-tests.php')}`);
})();
