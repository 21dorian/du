<?php
declare(strict_types=1);

/* 4.5 : annuler ou reporter un événement (ou une date) — assistant organisateur, suivi, export ; page de choix de l'acheteur. */

require_once APP . '/controllers/pro.php';
require_once APP . '/controllers/public.php';

function event_change_page(string $id): string
{
    $org = require_org();
    $ev = org_event((int)$id);
    $base = '/pro/evenements/' . $ev['id'] . '/annuler-reporter';
    $running = EventChange::running((int)$ev['id']);
    if (is_post()) {
        $a = (string)input('action');
        try {
            if ($a === 'start') {
                if (!input('confirm')) back(['error' => 'Coche la case de confirmation : cette action prévient tous les acheteurs.']);
                $c = EventChange::start($ev, [
                    'kind' => input('kind'), 'session_id' => (int)input('session_id'), 'policy' => input('policy_' . input('kind')),
                    'options' => (array)input('options_' . input('kind'), []), 'default_choice' => input('default_' . input('kind')),
                    'bonus_pct' => (int)input('bonus_pct'), 'refund_fees' => (bool)checked('refund_fees'), 'deadline' => input('deadline'),
                    'new_starts_at' => trim(input('new_date') . ' ' . (input('new_time') ?: '20:00')), 'new_venue' => input('new_venue'),
                    'reason' => input('reason'), 'message' => input('message'),
                ]);
                $s = EventChange::stats($c);
                redirect($base, ['success' => EventChange::label($c, one('SELECT * FROM events WHERE id = ?', [$ev['id']])) . ' : ' . $s['total'] . ' commande(s) concernée(s), ' . $s['done'] . ' déjà traitée(s)'
                    . ($s['waiting'] ? ', ' . $s['waiting'] . ' acheteur(s) invité(s) à choisir' : '') . ($s['todo'] ? ', la suite part en arrière-plan' : '') . '.']);
            }
            if (!$running) back();
            if ($a === 'process') { $n = EventChange::process(100, (int)$running['id']); back(['success' => $n . ' opération(s) traitée(s).']); }
            if ($a === 'remind') { $n = EventChange::remindAll($running); back(['success' => $n . ' acheteur(s) relancé(s).']); }
            if ($a === 'close') { $n = EventChange::closeNow($running); back(['success' => 'Choix par défaut appliqué à ' . $n . ' commande(s).']); }
            if ($a === 'retry') { q("UPDATE event_change_orders SET state = 'todo', tries = 0 WHERE change_id = ? AND state = 'error'", [$running['id']]); EventChange::process(50, (int)$running['id']); back(['success' => 'Nouvel essai lancé pour les commandes en erreur.']); }
            if ($a === 'apply') { // l'organisateur choisit à la place d'un acheteur (au téléphone, au guichet)
                $r = one('SELECT * FROM event_change_orders WHERE id = ? AND change_id = ?', [(int)input('row_id'), $running['id']]);
                $o = $r ? one('SELECT * FROM orders WHERE id = ?', [$r['order_id']]) : null;
                if (!$o) back();
                $res = EventChange::choose($running, $r, $o, (string)input('choice'), (int)input('target') ?: null, 'orga');
                back(['success' => $o['ref'] . ' : ' . $res]);
            }
        } catch (RuntimeException $e) { back(['error' => $e->getMessage()]); }
        back();
    }
    $sessions = Tickets::sessions((int)$ev['id']);
    $scopes = [];
    $scopes[0] = ['label' => $sessions ? 'Tout l\'événement (toutes les dates)' : 'Tout l\'événement', 'p' => EventChange::preview($ev, null)];
    foreach ($sessions as $s) $scopes[(int)$s['id']] = ['label' => fr_date($s['starts_at']) . ($s['label'] ? ' · ' . $s['label'] : ''), 'p' => EventChange::preview($ev, (int)$s['id'])];
    $rows = []; $stats = null; $filter = (string)input('etat');
    $show = $running ?: one('SELECT * FROM event_changes WHERE id = ? AND event_id = ?', [(int)input('suivi'), $ev['id']]);
    if ($show) {
        $stats = EventChange::stats($show);
        $where = in_array($filter, ['done', 'waiting', 'error', 'todo'], true) ? ' AND r.state = ' . db()->quote($filter) : '';
        $rows = all("SELECT r.*, o.ref, o.first_name, o.last_name, o.email, o.total, o.method, o.token FROM event_change_orders r JOIN orders o ON o.id = r.order_id WHERE r.change_id = ?$where ORDER BY FIELD(r.state,'error','waiting','todo','busy','done'), r.id LIMIT 500", [$show['id']]);
    }
    $history = all('SELECT * FROM event_changes WHERE event_id = ? ORDER BY id DESC LIMIT 20', [$ev['id']]);
    $others = $show && $show['session_id'] ? EventChange::otherSessions($ev, (int)$show['session_id']) : [];
    return ev_page($ev, 'change', 'Annuler ou reporter', 'event_change', compact('sessions', 'scopes', 'running', 'show', 'stats', 'rows', 'history', 'filter', 'others'));
}

function event_change_csv(string $id, string $cid): never
{
    require_org();
    $ev = org_event((int)$id);
    $c = one('SELECT * FROM event_changes WHERE id = ? AND event_id = ?', [(int)$cid, $ev['id']]);
    if (!$c) abort(404);
    $st = ['todo' => 'À traiter', 'busy' => 'En cours', 'waiting' => 'En attente du choix', 'done' => 'Traité', 'error' => 'Erreur'];
    $by = ['buyer' => 'Acheteur', 'orga' => 'Organisation', 'auto' => 'Par défaut'];
    $out = [];
    foreach (all('SELECT r.*, o.ref, o.first_name, o.last_name, o.email, o.phone, o.total, o.method FROM event_change_orders r JOIN orders o ON o.id = r.order_id WHERE r.change_id = ? ORDER BY r.id', [$c['id']]) as $r)
        $out[] = [$r['ref'], trim($r['first_name'] . ' ' . $r['last_name']), $r['email'], $r['phone'], money((int)$r['total']), $r['method'], $st[$r['state']] ?? $r['state'],
            $r['choice'] ? (EventChange::CHOICES[$r['choice']] ?? $r['choice']) : '', $by[$r['chosen_by']] ?? '', $r['amount'] ? money((int)$r['amount']) : '', $r['result'], $r['done_at']];
    csv_download('annulation-report-' . $ev['slug'] . '-' . $c['id'] . '.csv', array_merge([['Commande', 'Acheteur', 'E-mail', 'Téléphone', 'Total', 'Paiement', 'État', 'Choix', 'Choisi par', 'Montant', 'Résultat', 'Traité le']], $out));
}

/** Page acheteur : choisir entre garder, changer de date, avoir ou remboursement. */
function buyer_change_choice(string $ref): string
{
    $o = order_by_ref($ref);
    $ev = one('SELECT * FROM events WHERE id = ?', [$o['event_id']]);
    $back = '/commande/' . $o['ref'] . '/choix?t=' . $o['token'];
    $r = EventChange::pendingFor($o);
    $c = $r ? one('SELECT * FROM event_changes WHERE id = ?', [$r['change_id']]) : null;
    if (is_post()) {
        if (!$r) redirect($back);
        try {
            $res = EventChange::choose($c, $r, $o, (string)input('choice'), (int)input('session_id') ?: null, 'buyer');
            redirect($back, ['success' => 'C\'est enregistré. Un e-mail de confirmation est parti vers ' . $o['email'] . '.']);
        } catch (RuntimeException $e) { redirect($back, ['error' => $e->getMessage()]); }
    }
    $last = $r ? null : EventChange::lastFor($o);
    if (!$r && !$last) redirect('/commande/' . $o['ref'] . '?t=' . $o['token']);
    $amount = 0; $options = []; $others = [];
    if ($r) {
        $tickets = EventChange::tickets($o, $c['session_id'] ? (int)$c['session_id'] : null);
        $amount = EventChange::amountFor($o, $tickets, (bool)$c['refund_fees']);
        $options = array_filter(explode(',', (string)$c['options']));
        if (in_array('exchange', $options, true)) {
            foreach (EventChange::otherSessions($ev, (int)$c['session_id']) as $s) {
                $ok = true; $need = [];
                foreach ($tickets as $t) $need[(int)$t['rate_id']] = ($need[(int)$t['rate_id']] ?? 0) + 1;
                foreach ($need as $rid => $n) { $rate = one('SELECT * FROM rates WHERE id = ?', [$rid]); if (!$rate || Tickets::remaining($rate, $ev, $s) < $n) { $ok = false; break; } }
                $others[] = $s + ['ok' => $ok];
            }
        }
    }
    return pub('change_choice', compact('o', 'ev', 'r', 'c', 'last', 'amount', 'options', 'others'), $ev['name'] . ' · ton choix');
}
