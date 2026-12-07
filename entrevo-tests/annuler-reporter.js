// Scénario de test Entrevo (Playwright). Voir README.md. Variables : BASE (URL du site), CAPTURES (dossier des captures).
// 4.5 : annuler ou reporter un événement ou une date (choix de l'acheteur, choix par l'organisation, défaut à l'échéance, échange de date).
const __os = require('os'), __path = require('path'), __fs = require('fs');
const BASE = process.env.BASE || 'http://127.0.0.1:8080';
const CAPT = (process.env.CAPTURES || __path.join(__os.tmpdir(), 'entrevo-captures')) + '/'; __fs.mkdirSync(CAPT, { recursive: true });
const { chromium } = require('playwright'); const { execSync } = require('child_process');
const sql = (q) => execSync(`mysql --default-character-set=utf8mb4 -N entrevo -e "${q}"`).toString().trim();
const seed = (name, dates, n) => execSync(`php ${__path.resolve(__dirname, 'annuler-reporter-seed.php')} "${name}" ${dates} ${n}`).toString().trim();
const php = (code) => execSync(`php -r '$_SERVER["HTTP_HOST"]="x";require "${__path.resolve(__dirname, '../entrevo/app/bootstrap.php')}"; ${code}'`).toString().trim();
const out = (k, v) => console.log(k.padEnd(26), String(v).replace(/\s+/g, ' ').slice(0, 230));
(async () => { const br = await chromium.launch(); const errs = [];
  const ctx = await br.newContext({ viewport: { width: 1440, height: 1100 } });
  const p = await ctx.newPage(); p.on('pageerror', e => errs.push(e.message)); p.on('dialog', d => d.accept());
  const flash = async (pg = p) => (await pg.locator('.toasts, .flash').first().innerText().catch(() => '')).trim();
  await p.goto(BASE + '/connexion'); await p.fill('#email', 'orga@demo.entrevo'); await p.fill('#password', 'demo1234'); await p.click('button.btn-lg'); await p.waitForLoadState();
  const buyer = await (await br.newContext({ viewport: { width: 420, height: 900 } })).newPage(); buyer.on('pageerror', e => errs.push('acheteur: ' + e.message));
  const waiting = (cid) => sql(`SELECT CONCAT(o.ref,'|',o.token,'|',r.id) FROM event_change_orders r JOIN orders o ON o.id=r.order_id WHERE r.change_id=${cid} AND r.state='waiting' ORDER BY r.id LIMIT 1`).split('|');
  const choose = async (cid, value, extra) => { const [ref, tok] = waiting(cid); await buyer.goto(BASE + '/commande/' + ref + '/choix?t=' + tok); await buyer.check(`input[name=choice][value=${value}]`);
    if (extra) await extra(); await buyer.click('button.btn-lg'); await buyer.waitForLoadState(); return [ref, await flash(buyer)]; };

  // A. annulation de tout l'événement, choix remboursement ou avoir (+10 %), défaut remboursement
  const e1 = seed('Concert test annulation', 0, 4); const url1 = BASE + '/pro/evenements/' + e1 + '/annuler-reporter';
  await p.goto(url1); await p.check('input[name=kind][value=cancel]'); await p.waitForTimeout(150);
  await p.fill('#ch-re', 'Alerte météo'); await p.fill('#ch-ms', 'On est désolés, on revient très vite.'); await p.fill('#ch-bo', '10'); await p.check('input[name=confirm]');
  await p.screenshot({ path: CAPT + 'annuler-assistant.png', fullPage: true });
  await p.click('#assistant button.btn-danger'); await p.waitForLoadState(); out('A lancé', await flash());
  const c1 = sql(`SELECT id FROM event_changes WHERE event_id=${e1}`);
  out('A événement', sql(`SELECT CONCAT(status,' annulé=',cancelled_at IS NOT NULL) FROM events WHERE id=${e1}`));
  out('A lignes', sql(`SELECT GROUP_CONCAT(CONCAT(state,':',IFNULL(choice,'-')) ORDER BY id) FROM event_change_orders WHERE change_id=${c1}`));
  let [ref, msg] = await choose(c1, 'credit'); out('A acheteur avoir', msg);
  await buyer.screenshot({ path: CAPT + 'annuler-choix-fait.png', fullPage: true });
  out('A avoir +10 %', sql(`SELECT CONCAT(g.initial,' (payé ',o.total,') ',o.status) FROM orders o JOIN gift_cards g ON g.id=o.credit_gift_id WHERE o.ref='${ref}'`));
  [ref, msg] = await choose(c1, 'refund'); out('A acheteur remb.', msg + ' · ' + sql(`SELECT CONCAT(status,' remb=',refunded_amount,'/',total) FROM orders WHERE ref='${ref}'`));
  const [, , rowId] = waiting(c1); await p.goto(url1); await p.locator(`form:has(input[name=row_id][value="${rowId}"])`).evaluate(f => f.closest('details').open = true);
  await p.selectOption(`#ch-${rowId}`, 'credit'); await p.locator(`form:has(input[name=row_id][value="${rowId}"]) button`).click(); await p.waitForLoadState(); out('A orga choisit', await flash());
  await p.screenshot({ path: CAPT + 'annuler-suivi.png', fullPage: true });
  await p.click('button[value=close]'); await p.waitForLoadState(); out('A clore', await flash());
  out('A final', sql(`SELECT CONCAT(c.status,' · ',GROUP_CONCAT(CONCAT(IFNULL(r.choice,'-'),'/',IFNULL(r.chosen_by,'-'),'/',r.amount) ORDER BY r.id)) FROM event_changes c JOIN event_change_orders r ON r.change_id=c.id WHERE c.id=${c1}`));
  out('A billets valides', sql(`SELECT COUNT(*) FROM tickets t JOIN orders o ON o.id=t.order_id WHERE o.event_id=${e1} AND t.status='valid'`));
  const csv = await p.request.get(url1 + '/' + c1 + '.csv'); out('A export', (await csv.text()).split('\n').length - 1 + ' lignes · ' + (await csv.text()).split('\n')[0].slice(0, 80));
  const slug1 = sql(`SELECT slug FROM events WHERE id=${e1}`); await buyer.goto(BASE + '/e/' + slug1); out('A page publique', await buyer.locator('.ch-banner').innerText());
  await buyer.screenshot({ path: CAPT + 'annuler-page-publique.png' });

  // B. report d'une date (2 dates), choix garder ou rembourser, défaut garder
  const e2 = seed('Spectacle test report', 2, 4); const url2 = BASE + '/pro/evenements/' + e2 + '/annuler-reporter';
  const s1 = sql(`SELECT id FROM sessions WHERE event_id=${e2} ORDER BY starts_at LIMIT 1`); const newDate = new Date(Date.now() + 75 * 864e5).toISOString().slice(0, 10);
  await p.goto(url2); await p.check('input[name=kind][value=postpone]'); await p.selectOption('#ch-scope', s1); await p.fill('#ch-nd', newDate); await p.fill('#ch-nt', '21:00');
  await p.uncheck('input[name="options_postpone[]"][value=credit]'); await p.fill('#ch-re', 'Artiste malade ou empêché'); await p.check('input[name=confirm]');
  await p.screenshot({ path: CAPT + 'reporter-assistant.png', fullPage: true });
  await p.click('#assistant button.btn-danger'); await p.waitForLoadState(); out('B lancé', await flash());
  const c2 = sql(`SELECT id FROM event_changes WHERE event_id=${e2}`);
  out('B date', sql(`SELECT CONCAT(starts_at,' (avant ',postponed_from,')') FROM sessions WHERE id=${s1}`));
  [ref, msg] = await choose(c2, 'keep'); out('B garde', msg);
  await buyer.goto(BASE + '/commande/' + waiting(c2)[0] + '/choix?t=' + waiting(c2)[1]); await buyer.screenshot({ path: CAPT + 'reporter-choix.png', fullPage: true });
  [ref, msg] = await choose(c2, 'refund'); out('B remboursé', msg + ' · ' + sql(`SELECT status FROM orders WHERE ref='${ref}'`));
  await p.goto(url2); if (await p.locator('button[value=close]').count()) { await p.click('button[value=close]'); await p.waitForLoadState(); out('B clore', await flash()); } else out('B clore', 'tout le monde a choisi');
  out('B final', sql(`SELECT CONCAT(c.status,' · ',GROUP_CONCAT(CONCAT(IFNULL(r.choice,'-'),'/',IFNULL(r.chosen_by,'-')) ORDER BY r.id)) FROM event_changes c JOIN event_change_orders r ON r.change_id=c.id WHERE c.id=${c2}`));
  out('B billets date 1', sql(`SELECT CONCAT(SUM(status='valid'),' valides, ',SUM(status='cancelled'),' annulés') FROM tickets WHERE session_id=${s1}`));

  // C. annulation d'une date avec échange possible ; échéance dépassée → défaut avoir (tâche de fond)
  const e3 = seed('Festival test date annulée', 2, 4); const url3 = BASE + '/pro/evenements/' + e3 + '/annuler-reporter';
  const [sa, sb] = sql(`SELECT GROUP_CONCAT(id ORDER BY starts_at) FROM sessions WHERE event_id=${e3}`).split(',');
  await p.goto(url3); await p.check('input[name=kind][value=cancel]'); await p.selectOption('#ch-scope', sb); await p.selectOption('#ch-dc', 'credit'); await p.fill('#ch-re', 'Décision préfectorale'); await p.check('input[name=confirm]');
  await p.click('#assistant button.btn-danger'); await p.waitForLoadState(); out('C lancé', await flash());
  const c3 = sql(`SELECT id FROM event_changes WHERE event_id=${e3}`);
  out('C date annulée', sql(`SELECT CONCAT('active=',active,' annulée=',cancelled_at IS NOT NULL) FROM sessions WHERE id=${sb}`));
  [ref, msg] = await choose(c3, 'exchange', async () => buyer.check(`input[name=session_id][value="${sa}"]`)); out('C échange', msg + ' · ' + sql(`SELECT GROUP_CONCAT(DISTINCT session_id) FROM tickets WHERE order_id=(SELECT id FROM orders WHERE ref='${ref}') AND status='valid'`) + ' (attendu ' + sa + ')');
  sql(`UPDATE event_changes SET deadline = NOW() - INTERVAL 1 MINUTE WHERE id=${c3}`);
  out('C tâche de fond', php(`echo EventChange::process(40);`) + ' opération(s)');
  out('C final', sql(`SELECT CONCAT(c.status,' · ',GROUP_CONCAT(CONCAT(IFNULL(r.choice,'-'),'/',IFNULL(r.chosen_by,'-')) ORDER BY r.id)) FROM event_changes c JOIN event_change_orders r ON r.change_id=c.id WHERE c.id=${c3}`));
  out('C billets date 1 intacts', sql(`SELECT COUNT(*) FROM tickets WHERE session_id=${sa} AND status='valid'`));

  // garde-fous
  await p.goto(url3); await p.check('input[name=kind][value=postpone]'); await p.fill('#ch-re', 'x'); await p.check('input[name=confirm]'); await p.click('#assistant button.btn-danger'); await p.waitForLoadState(); out('Garde-fou (date)', await flash());
  // mobile
  const m = await (await br.newContext({ viewport: { width: 390, height: 844 }, storageState: await ctx.storageState() })).newPage();
  for (const u of [url1, url2 + '?suivi=' + c2]) { await m.goto(u); out('Mobile débordement', u.split('/').slice(-2).join('/') + ' ' + await m.evaluate(() => document.documentElement.scrollWidth - innerWidth)); }
  await m.screenshot({ path: CAPT + 'annuler-mobile.png', fullPage: true });
  out('JS', JSON.stringify(errs)); if (!process.env.GARDER) execSync(`php ${__path.resolve(__dirname, 'nettoyer-tests.php')}`); // GARDER=1 pour inspecter les données de test
  await br.close();
})();
