// Scénario de test Entrevo (Playwright). Voir README.md. Variables : BASE (URL du site), CAPTURES (dossier des captures).
// 4.6 : messages aux participants (file, programmation, échecs, variables) ; liste d'attente et bourse aux billets.
// Lance un serveur SMTP de capture (smtp-capture.py) sur 127.0.0.1:2525 : réglages smtp_host=127.0.0.1, smtp_port=2525, smtp_secure vide.
const __os = require('os'), __path = require('path'), __fs = require('fs');
const BASE = process.env.BASE || 'http://127.0.0.1:8080';
const CAPT = (process.env.CAPTURES || __path.join(__os.tmpdir(), 'entrevo-captures')) + '/'; __fs.mkdirSync(CAPT, { recursive: true });
const { chromium } = require('playwright'); const { execSync, spawn } = require('child_process');
const sql = (q) => execSync(`mysql --default-character-set=utf8mb4 -N entrevo -e "${q}"`).toString().trim();
const seed = (name, dates, n) => execSync(`php ${__path.resolve(__dirname, 'annuler-reporter-seed.php')} "${name}" ${dates} ${n}`).toString().trim();
const php = (code) => execSync(`php -r '$_SERVER["HTTP_HOST"]="x";require "${__path.resolve(__dirname, '../entrevo/app/bootstrap.php')}"; ${code}'`).toString().trim();
const out = (k, v) => console.log(k.padEnd(26), String(v).replace(/\s+/g, ' ').slice(0, 230));
// réglages SMTP du test (serveur de capture), remis comme avant à la fin
const SMTP0 = sql(`SELECT CONCAT(k, '=', IFNULL(v, '')) FROM settings WHERE k IN ('smtp_host','smtp_port','smtp_secure')`).split('\n').filter(Boolean);
sql(`REPLACE INTO settings (k, v) VALUES ('smtp_host','127.0.0.1'),('smtp_port','2525'),('smtp_secure','')`);
process.on('exit', () => { try { sql(`DELETE FROM settings WHERE k IN ('smtp_host','smtp_port','smtp_secure')`); SMTP0.forEach(l => { const i = l.indexOf('='); sql(`INSERT INTO settings (k, v) VALUES ('${l.slice(0, i)}', '${l.slice(i + 1)}')`); }); } catch (e) {} });
const MAILS = __fs.mkdtempSync(__path.join(__os.tmpdir(), 'mails-'));
let smtp; const smtpOn = () => { smtp = spawn('python3', [__path.resolve(__dirname, 'smtp-capture.py'), '2525', MAILS], { stdio: 'ignore' }); return new Promise(r => setTimeout(r, 500)); };
const smtpOff = () => { smtp.kill(); return new Promise(r => setTimeout(r, 300)); };
const mails = () => __fs.readdirSync(MAILS).map(f => __fs.readFileSync(__path.join(MAILS, f), 'utf8'));
const decoded = (m) => m.includes('quoted-printable') ? m.replace(/=\r?\n/g, '').replace(/=([0-9A-F]{2})/g, (_, h) => String.fromCharCode(parseInt(h, 16))) : m;
(async () => { await smtpOn(); const br = await chromium.launch(); const errs = [];
  const ctx = await br.newContext({ viewport: { width: 1440, height: 1100 } });
  const p = await ctx.newPage(); p.on('pageerror', e => errs.push(e.message)); p.on('dialog', d => d.accept());
  const flash = async () => (await p.locator('.toasts, .flash').first().innerText().catch(() => '')).trim();
  await p.goto(BASE + '/connexion'); await p.fill('#email', 'orga@demo.entrevo'); await p.fill('#password', 'demo1234'); await p.click('button.btn-lg'); await p.waitForLoadState();
  const ev = seed('Test messages et attente', 0, 4); const M = BASE + '/pro/evenements/' + ev + '/messages', W = BASE + '/pro/evenements/' + ev + '/attente';
  const last = () => sql(`SELECT CONCAT(status,' ',sent,'/',recipients,' échecs=',failed) FROM messages WHERE event_id=${ev} ORDER BY id DESC LIMIT 1`);
  const lastId = () => sql(`SELECT id FROM messages WHERE event_id=${ev} ORDER BY id DESC LIMIT 1`);

  // M1. modèle, compteur en direct, aperçu
  await p.goto(M); await p.click('[data-tpl=veille]'); const n0 = await p.textContent('[data-count-n]');
  await p.selectOption('#msg-who', 'in'); await p.waitForTimeout(600); const nIn = await p.textContent('[data-count-n]');
  await p.selectOption('#msg-who', 'all'); await p.waitForTimeout(600);
  out('M1 destinataires', `tous=${n0} entrés=${nIn} (base : ${sql(`SELECT COUNT(DISTINCT o.email) FROM tickets t JOIN orders o ON o.id=t.order_id WHERE t.event_id=${ev} AND t.status='valid'`)})`);
  await p.click('.msg-preview summary'); out('M1 aperçu', await p.textContent('[data-preview]'));
  await p.locator('[data-var="{lien_billets}"]').click();
  await p.screenshot({ path: CAPT + 'messages-formulaire.png', fullPage: true });
  // M2. envoi immédiat
  await p.click('form[data-msg-form] button.btn:not([value])'); await p.waitForLoadState(); out('M2 envoi', await flash()); out('M2 base', last());
  const m = decoded(mails().find(x => x.includes('acheteur0@test.fr')) || '');
  out('M2 e-mail', ['C\'est demain', 'Salut Acheteur0', 'Voir mes billets', '/commande/'].map(s => s + (m.includes(s) ? ' ok' : ' MANQUE')).join(' · '));
  // M3. programmé puis envoyé tout de suite ; programmé puis annulé
  for (const act of ['now', 'cancel']) {
    await p.goto(M); await p.fill('#msg-subject', 'Programmé ' + act + ' {evenement}'); await p.fill('#msg-body', 'Bonjour {prenom}'); await p.check('input[name=when][value=later]');
    const d = new Date(Date.now() + 2 * 864e5).toISOString().slice(0, 10); await p.fill('#msg-date', d);
    await p.click('form[data-msg-form] button.btn:not([value])'); await p.waitForLoadState(); out('M3 programmé', await flash() + ' · ' + last());
    await p.click(`.msg-item:has-text("Programmé ${act}") button[value=${act}]`); await p.waitForLoadState(); out('M3 ' + act, await flash() + ' · ' + last());
  }
  // M4. échecs (SMTP coupé) puis nouvel essai
  await smtpOff(); await p.goto(M); await p.fill('#msg-subject', 'Échec puis reprise'); await p.fill('#msg-body', 'Test {prenom}'); await p.click('form[data-msg-form] button.btn:not([value])'); await p.waitForLoadState();
  out('M4 SMTP coupé', last()); await smtpOn(); await p.click('.msg-item:has-text("Échec puis reprise") button[value=retry]'); await p.waitForLoadState(); out('M4 reprise', await flash() + ' · ' + last());
  // M5. détail et tâche de fond pour un message en file
  await p.goto(M + '?voir=' + lastId()); await p.screenshot({ path: CAPT + 'messages-detail.png', fullPage: true }); out('M5 détail', (await p.locator('.msg-detail tbody tr').count()) + ' ligne(s)');
  php(`$e = one("SELECT * FROM events WHERE id = ${ev}"); $m = Broadcast::queue($e, "Programmé passé", "x", ["who"=>"all"], date("Y-m-d H:i", time() + 120)); q("UPDATE messages SET scheduled_at = NOW() - INTERVAL 1 MINUTE WHERE id = ?", [$m["id"]]);`);
  out('M5 tâche de fond', php('echo Broadcast::process(80);') + ' envoi(s) · ' + last());

  // W1. liste d'attente
  for (let i = 0; i < 4; i++) sql(`INSERT INTO waitlist (event_id, email, first_name, last_name, qty, status, token, created_at) VALUES (${ev}, 'attente${i}@test.fr', 'Attente${i}', 'Test', 1, 'waiting', '${ev}w${i}${Date.now()}', NOW())`);
  await p.goto(M + '?who=waitlist'); out('W1 destinataires liste', await p.textContent('[data-count-n]'));
  await p.goto(W); await p.fill('#wl-n', '2'); await p.click('form:has([value=offer_next]) button'); await p.waitForLoadState(); out('W1 2 suivants', await flash());
  await p.click('tr:has-text("attente0@test.fr") button[value=resend]'); await p.waitForLoadState(); out('W1 relance', await flash());
  await p.click('tr:has-text("attente3@test.fr") button[value=cancel]'); await p.waitForLoadState();
  await p.click('tr:has-text("attente3@test.fr") button[value=restore]'); await p.waitForLoadState(); out('W1 retiré puis remis', await flash());
  out('W1 statuts', sql(`SELECT GROUP_CONCAT(status ORDER BY id) FROM waitlist WHERE event_id=${ev}`));
  const csv = await (await p.request.get(W + '?export=attente')).text(); out('W1 export', csv.split('\n').filter(Boolean).length - 1 + ' ligne(s)');
  out('W1 e-mail offre', decoded(mails().find(x => x.includes('attente0@test.fr')) || '').includes('Je prends ma place') ? 'bouton ok' : 'MANQUE');
  // W2. bourse aux billets : réglages, retrait d'une annonce, nouvel essai de remboursement vendeur
  await p.check('input[name=resale_enabled]'); await p.fill('#wl-f', '7'); await p.click('form:has([value=settings]) button'); await p.waitForLoadState(); out('W2 réglages', await flash() + ' · ' + sql(`SELECT CONCAT(resale_enabled,' ',resale_fee_percent) FROM events WHERE id=${ev}`));
  const t = sql(`SELECT t.id FROM tickets t JOIN orders o ON o.id=t.order_id WHERE t.event_id=${ev} AND t.status='valid' AND o.method='online' AND t.price>0 ORDER BY t.id LIMIT 1`);
  php(`$t = one("SELECT * FROM tickets WHERE id = ${t}"); echo Resale::list($t, one("SELECT * FROM orders WHERE id = ?", [$t["order_id"]]), one("SELECT * FROM events WHERE id = ${ev}"));`);
  await p.goto(W); await p.locator('details:has(button:text("Retirer l\'annonce"))').evaluate(d => d.open = true); await p.fill('input[name=why]', 'Billet nominatif'); await p.click('button:text("Retirer l\'annonce")'); await p.waitForLoadState();
  out('W2 retrait', await flash() + ' · ' + sql(`SELECT CONCAT(x.status,' ',x.cancelled_by,' billet=',IFNULL(t.resale_status,'libre')) FROM resales x JOIN tickets t ON t.id=x.ticket_id WHERE x.ticket_id=${t} ORDER BY x.id DESC LIMIT 1`));
  sql(`INSERT INTO resales (ticket_id, event_id, seller_order_id, price, fee, status, refund_status, refund_info, created_at, sold_at) SELECT id, event_id, order_id, price, 140, 'sold', 'failed', 'Délai dépassé', NOW(), NOW() FROM tickets WHERE id=${t}`);
  await p.goto(W); await p.screenshot({ path: CAPT + 'attente-revente.png', fullPage: true });
  await p.click('button[value=resale_retry]'); await p.waitForLoadState(); out('W2 remboursement', await flash());
  // mobile
  const mo = await (await br.newContext({ viewport: { width: 390, height: 844 }, storageState: await ctx.storageState() })).newPage();
  for (const u of [M, W, M + '?voir=' + lastId()]) { await mo.goto(u); out('Mobile débordement', u.split('/').slice(-1)[0] + ' ' + await mo.evaluate(() => document.documentElement.scrollWidth - innerWidth)); }
  await mo.goto(W); await mo.screenshot({ path: CAPT + 'attente-mobile.png', fullPage: true });
  out('E-mails capturés', mails().length); out('JS', JSON.stringify(errs)); if (!process.env.GARDER) execSync(`php ${__path.resolve(__dirname, 'nettoyer-tests.php')}`); // GARDER=1 pour inspecter les données de test
  await br.close(); await smtpOff(); __fs.rmSync(MAILS, { recursive: true, force: true }); })();
