<?php
declare(strict_types=1);

/**
 * 4.5 : annuler ou reporter un événement entier ou une seule date, en masse.
 *  - annulation : remboursement automatique (avec ou sans les frais), avoir automatique (éventuellement majoré),
 *    ou choix laissé à l'acheteur (remboursement, avoir, autre date) jusqu'à une date limite, puis choix par défaut ;
 *  - report : nouvelle date (et lieu), les billets restent valables ; information simple ou choix (garder, avoir, remboursement) ;
 *  - traitement par lots en tâche de fond (et à la demande), e-mails, relance des indécis, suivi commande par commande, export.
 */
final class EventChange
{
    public const CHOICES = ['keep' => 'Garder mes billets', 'exchange' => 'Changer de date', 'credit' => 'Avoir', 'refund' => 'Remboursement'];
    public const POLICIES = [
        'cancel' => ['refund' => 'Rembourser tout le monde', 'credit' => 'Émettre un avoir à tout le monde', 'choice' => 'Laisser chaque acheteur choisir'],
        'postpone' => ['keep' => 'Informer : les billets restent valables', 'choice' => 'Laisser chaque acheteur choisir'],
    ];

    public static function running(int $eventId): ?array
    {
        return one("SELECT * FROM event_changes WHERE event_id = ? AND status = 'running' ORDER BY id DESC LIMIT 1", [$eventId]);
    }

    /** Commandes concernées : payées (et en attente pour une annulation) ayant au moins un billet valable sur le périmètre. */
    public static function affected(array $ev, ?int $sessionId, bool $withPending = true): array
    {
        $st = $withPending ? "('paid','pending')" : "('paid')";
        if ($sessionId) {
            return all("SELECT o.* FROM orders o WHERE o.event_id = ? AND o.status IN $st AND (EXISTS (SELECT 1 FROM tickets t WHERE t.order_id = o.id AND t.status = 'valid' AND t.session_id = ?)
                OR (o.status = 'pending' AND o.session_id = ?)) ORDER BY o.id", [$ev['id'], $sessionId, $sessionId]);
        }
        return all("SELECT o.* FROM orders o WHERE o.event_id = ? AND o.status IN $st AND (o.status = 'pending' OR EXISTS (SELECT 1 FROM tickets t WHERE t.order_id = o.id AND t.status = 'valid')) ORDER BY o.id", [$ev['id']]);
    }

    /** Billets valables de la commande sur le périmètre du changement. */
    public static function tickets(array $o, ?int $sessionId): array
    {
        return all("SELECT * FROM tickets WHERE order_id = ? AND status = 'valid'" . ($sessionId ? ' AND session_id = ' . (int)$sessionId : '') . ' ORDER BY id', [$o['id']]);
    }

    /** Montant remboursable pour ces billets (même calcul qu'OrderOps::cancel). */
    public static function amountFor(array $o, array $tickets, bool $fees = true): int
    {
        if (!$tickets || (int)$o['total'] === 0) return 0;
        $valid = (int)val("SELECT COUNT(*) FROM tickets WHERE order_id = ? AND status = 'valid'", [$o['id']]);
        $left = max(0, (int)$o['total'] - (int)$o['refunded_amount']);
        if (count($tickets) >= $valid) return $fees ? $left : max(0, $left - (int)$o['fees']);
        $v = array_sum(array_map(fn($t) => (int)$t['price'], $tickets));
        return min($left, $v + ($fees ? (int)round((int)$o['fees'] * count($tickets) / max(1, $valid)) : 0));
    }

    public static function preview(array $ev, ?int $sessionId): array
    {
        $r = ['orders' => 0, 'pending' => 0, 'tickets' => 0, 'amount' => 0, 'fees' => 0, 'online' => 0, 'free' => 0];
        foreach (self::affected($ev, $sessionId) as $o) {
            if ($o['status'] === 'pending') { $r['pending']++; continue; }
            $t = self::tickets($o, $sessionId);
            if (!$t) continue;
            $r['orders']++; $r['tickets'] += count($t);
            $a = self::amountFor($o, $t); $r['amount'] += $a; $r['fees'] += $a - self::amountFor($o, $t, false);
            if ($a === 0) $r['free']++; elseif ($o['method'] === 'online') $r['online']++;
        }
        return $r;
    }

    /** Autres dates possibles pour un échange (actives, à venir). */
    public static function otherSessions(array $ev, ?int $exceptId): array
    {
        return array_values(array_filter(Tickets::sessions((int)$ev['id']), fn($s) => (int)$s['id'] !== (int)$exceptId && empty($s['cancelled_at']) && strtotime((string)$s['starts_at']) > time() + 3600));
    }

    /** Lance une annulation ou un report. @return array la ligne event_changes */
    public static function start(array $ev, array $d): array
    {
        $kind = (string)($d['kind'] ?? '');
        if (!isset(self::POLICIES[$kind])) throw new RuntimeException('Choisis : annuler ou reporter.');
        if (self::running((int)$ev['id'])) throw new RuntimeException('Une annulation ou un report est déjà en cours sur cet événement : attends qu\'il soit terminé.');
        $sid = (int)($d['session_id'] ?? 0) ?: null;
        $session = $sid ? one('SELECT * FROM sessions WHERE id = ? AND event_id = ?', [$sid, $ev['id']]) : null;
        if ($sid && !$session) throw new RuntimeException('Date introuvable.');
        if (!$sid && Tickets::hasSessions((int)$ev['id']) && $kind === 'postpone') throw new RuntimeException('Cet événement a plusieurs dates : choisis celle à reporter.');
        $policy = (string)($d['policy'] ?? '');
        if (!isset(self::POLICIES[$kind][$policy])) throw new RuntimeException('Choisis ce qui arrive aux billets.');
        $reason = mb_substr(trim((string)($d['reason'] ?? '')), 0, 190);
        if ($reason === '') throw new RuntimeException('Indique la raison (elle figure dans l\'e-mail aux acheteurs).');
        $old = (string)($session['starts_at'] ?? $ev['starts_at']);
        $new = null;
        if ($kind === 'postpone') {
            $ts = strtotime((string)($d['new_starts_at'] ?? ''));
            if (!$ts || $ts < time()) throw new RuntimeException('Indique la nouvelle date (dans le futur).');
            $new = date('Y-m-d H:i:s', $ts);
            if ($new === date('Y-m-d H:i:s', strtotime($old))) throw new RuntimeException('La nouvelle date est la même que l\'actuelle.');
        }
        $options = [];
        $default = $kind === 'postpone' ? 'keep' : $policy;
        $deadline = null;
        if ($policy === 'choice') {
            $allowed = $kind === 'postpone' ? ['keep', 'credit', 'refund'] : ['refund', 'credit', 'exchange'];
            if ($kind === 'cancel' && (!$sid || !self::otherSessions($ev, $sid))) $allowed = ['refund', 'credit'];
            $options = array_values(array_intersect($allowed, (array)($d['options'] ?? [])));
            if ($kind === 'postpone' && !in_array('keep', $options, true)) array_unshift($options, 'keep');
            if (count($options) < 2) throw new RuntimeException('Propose au moins deux possibilités à l\'acheteur.');
            $default = in_array((string)($d['default_choice'] ?? ''), $options, true) ? (string)$d['default_choice'] : ($kind === 'postpone' ? 'keep' : (in_array('refund', $options, true) ? 'refund' : $options[0]));
            if ($default === 'exchange') throw new RuntimeException('Le choix par défaut ne peut pas être un changement de date : choisis remboursement ou avoir.');
            $dlIn = trim((string)($d['deadline'] ?? ''));
            $dl = strtotime(preg_match('/^\d{4}-\d{2}-\d{2}$/', $dlIn) ? $dlIn . ' 23:59' : $dlIn);
            if (!$dl) $dl = strtotime('+14 days 23:59');
            if ($dl < time() + 86400) throw new RuntimeException('Laisse au moins 24 h aux acheteurs pour choisir.');
            if ($kind === 'postpone' && $dl > strtotime($new)) $dl = strtotime($new) - 3600;
            $deadline = date('Y-m-d H:i:s', $dl);
        }
        $bonus = max(0, min(50, (int)($d['bonus_pct'] ?? 0)));
        $fees = !empty($d['refund_fees']) ? 1 : 0;
        db()->beginTransaction();
        try {
            $cid = insert('event_changes', ['event_id' => $ev['id'], 'session_id' => $sid, 'kind' => $kind, 'old_starts_at' => $old, 'new_starts_at' => $new,
                'new_venue' => mb_substr(trim((string)($d['new_venue'] ?? '')), 0, 190) ?: null, 'policy' => $policy, 'options' => implode(',', $options), 'default_choice' => $default,
                'bonus_pct' => $bonus, 'refund_fees' => $fees, 'deadline' => $deadline, 'reason' => $reason, 'message' => trim((string)($d['message'] ?? '')) ?: null,
                'status' => 'running', 'user_id' => user()['id'] ?? null, 'created_at' => now()]);
            $c = one('SELECT * FROM event_changes WHERE id = ?', [$cid]);
            self::applyToEvent($ev, $session, $c);
            foreach (self::affected($ev, $sid, $kind === 'cancel') as $o) insert('event_change_orders', ['change_id' => $cid, 'order_id' => $o['id'], 'state' => 'todo']);
            db()->commit();
        } catch (Throwable $e) { if (db()->inTransaction()) db()->rollBack(); throw $e; }
        $n = (int)val('SELECT COUNT(*) FROM event_change_orders WHERE change_id = ?', [$cid]);
        Audit::log($kind === 'cancel' ? 'event.cancelled' : 'event.postponed', self::label($c, $ev) . ' · ' . self::POLICIES[$kind][$policy] . ' · ' . $n . ' commande(s) · ' . $reason, (int)$ev['id']);
        if (!$n) self::finish($c);
        else self::process(30, $cid);
        return one('SELECT * FROM event_changes WHERE id = ?', [$cid]);
    }

    private static function applyToEvent(array $ev, ?array $session, array $c): void
    {
        if ($c['kind'] === 'cancel') {
            if ($session) update('sessions', ['active' => 0, 'cancelled_at' => now()], 'id = ?', [$session['id']]);
            else update('events', ['status' => 'closed', 'cancelled_at' => now(), 'change_note' => $c['reason']], 'id = ?', [$ev['id']]);
            q("UPDATE resales x JOIN tickets t ON t.id = x.ticket_id SET x.status = 'cancelled' WHERE x.event_id = ? AND x.status = 'listed'" . ($session ? ' AND t.session_id = ' . (int)$session['id'] : ''), [$ev['id']]);
            return;
        }
        $row = $session ?: $ev;
        $delta = strtotime((string)$c['new_starts_at']) - strtotime((string)$row['starts_at']);
        $up = ['starts_at' => $c['new_starts_at'], 'postponed_from' => ($row['postponed_from'] ?? null) ?: $row['starts_at']];
        if (!empty($row['ends_at'])) $up['ends_at'] = date('Y-m-d H:i:s', strtotime((string)$row['ends_at']) + $delta);
        if ($session) { update('sessions', $up, 'id = ?', [$session['id']]); if ($c['new_venue']) update('events', ['venue' => $c['new_venue']], 'id = ?', [$ev['id']]); return; }
        if ($c['new_venue']) $up['venue'] = $c['new_venue'];
        $up['change_note'] = $c['reason'];
        update('events', $up, 'id = ?', [$ev['id']]);
    }

    public static function label(array $c, array $ev): string
    {
        $what = $c['session_id'] ? 'Date du ' . fr_date((string)$c['old_starts_at']) : 'Événement';
        return $c['kind'] === 'cancel' ? $what . ' annulé' . ($c['session_id'] ? 'e' : '') : $what . ' reporté' . ($c['session_id'] ? 'e' : '') . ' au ' . fr_date((string)$c['new_starts_at']);
    }

    /** Traite un lot : envois, applications automatiques, choix par défaut à l'échéance, relances, clôture. */
    public static function process(int $limit = 40, ?int $changeId = null): int
    {
        $n = 0;
        $only = $changeId ? ' AND c.id = ' . (int)$changeId : '';
        $rows = all("SELECT r.*, r.id AS row_id FROM event_change_orders r JOIN event_changes c ON c.id = r.change_id WHERE c.status = 'running'$only
            AND (r.state = 'todo' OR (r.state = 'error' AND r.tries < 3)) ORDER BY r.id LIMIT " . max(1, $limit));
        $cache = [];
        foreach ($rows as $r) {
            $c = $cache[$r['change_id']] ??= one('SELECT * FROM event_changes WHERE id = ?', [$r['change_id']]);
            try { self::handle($c, $r); } catch (Throwable $e) { log_line('reports', 'Commande ' . $r['order_id'] . ' : ' . $e->getMessage()); }
            $n++;
        }
        // échéance : choix par défaut pour les indécis
        foreach (all("SELECT r.* FROM event_change_orders r JOIN event_changes c ON c.id = r.change_id WHERE c.status = 'running'$only AND r.state = 'waiting' AND c.deadline < NOW() LIMIT " . max(1, $limit)) as $r) {
            $c = $cache[$r['change_id']] ??= one('SELECT * FROM event_changes WHERE id = ?', [$r['change_id']]);
            $o = one('SELECT * FROM orders WHERE id = ?', [$r['order_id']]);
            try { self::choose($c, $r, $o, (string)$c['default_choice'], null, 'auto'); } catch (Throwable $e) { log_line('reports', 'Choix par défaut ' . $r['order_id'] . ' : ' . $e->getMessage()); }
            $n++;
        }
        // relance unique 3 jours avant l'échéance
        foreach (all("SELECT r.* FROM event_change_orders r JOIN event_changes c ON c.id = r.change_id WHERE c.status = 'running'$only AND r.state = 'waiting' AND r.reminded_at IS NULL
            AND c.deadline BETWEEN NOW() AND NOW() + INTERVAL 3 DAY AND r.mailed_at < NOW() - INTERVAL 1 DAY LIMIT 50") as $r) {
            self::remind($cache[$r['change_id']] ??= one('SELECT * FROM event_changes WHERE id = ?', [$r['change_id']]), $r);
            $n++;
        }
        self::finishIfDone($changeId);
        return $n;
    }

    /** Clôt les changements dont toutes les commandes sont traitées. */
    private static function finishIfDone(?int $changeId = null): void
    {
        $only = $changeId ? ' AND c.id = ' . (int)$changeId : '';
        foreach (all("SELECT * FROM event_changes c WHERE c.status = 'running'$only AND NOT EXISTS (SELECT 1 FROM event_change_orders r WHERE r.change_id = c.id AND (r.state IN ('todo','waiting','busy') OR (r.state = 'error' AND r.tries < 3)))") as $c) self::finish($c);
    }

    private static function finish(array $c): void
    {
        update('event_changes', ['status' => 'done', 'finished_at' => now()], 'id = ?', [$c['id']]);
        $ev = one('SELECT * FROM events WHERE id = ?', [$c['event_id']]);
        $s = self::stats($c);
        if ($ev && class_exists('AppPush')) AppPush::alert((int)$ev['organizer_id'], 'refund', self::label($c, $ev) . ' : terminé', $s['done'] . ' commande(s) traitée(s)' . ($s['errors'] ? ', ' . $s['errors'] . ' en erreur' : '') . '.', '/pro/evenements/' . $ev['id'] . '/annuler-reporter', (int)$ev['id'], 'change-' . $c['id']);
    }

    private static function handle(array $c, array $r): void
    {
        $o = one('SELECT * FROM orders WHERE id = ?', [$r['order_id']]);
        $done = fn(string $res, ?string $choice = null) => update('event_change_orders', ['state' => 'done', 'result' => mb_substr($res, 0, 255), 'choice' => $choice, 'chosen_by' => $choice ? 'orga' : null, 'done_at' => now()], 'id = ?', [$r['id']]);
        if (!$o || !in_array($o['status'], ['paid', 'pending'], true)) { $done('Commande déjà annulée ou remboursée.'); return; }
        $ev = one('SELECT * FROM events WHERE id = ?', [$o['event_id']]);
        if ($o['status'] === 'pending') {
            if ($c['kind'] === 'cancel') { OrderOps::cancel($o, ['reason' => 'Événement annulé ou reporté', 'note' => $c['reason']]); $done('Commande non payée annulée, places libérées.'); }
            else $done('Commande non payée : rien à faire.');
            return;
        }
        $tickets = self::tickets($o, $c['session_id'] ? (int)$c['session_id'] : null);
        if (!$tickets) { $done('Plus aucun billet concerné.'); return; }
        $amount = self::amountFor($o, $tickets);
        if ($c['kind'] === 'postpone' && ($c['policy'] === 'keep' || $amount === 0)) {
            self::mailAnnounce($c, $ev, $o, null, false);
            update('event_change_orders', ['mailed_at' => now()], 'id = ?', [$r['id']]);
            $done('Informé de la nouvelle date, billets conservés et renvoyés.', 'keep');
            Mailer::sendOrderSafe((int)$o['id']);
            return;
        }
        if ($c['kind'] === 'cancel' && $amount === 0) { // invitations, billets gratuits
            OrderOps::cancel($o, ['mode' => 'none', 'tickets' => array_column($tickets, 'id'), 'reason' => 'Événement annulé ou reporté', 'note' => $c['reason'], 'force' => true]);
            self::mailAnnounce($c, $ev, $o, '<p>Tes billets (gratuits ou offerts) sont annulés.</p>', false);
            $done('Billets gratuits annulés, acheteur informé.', 'none');
            return;
        }
        if ($c['policy'] === 'choice') {
            self::mailAnnounce($c, $ev, $o, null, true);
            update('event_change_orders', ['state' => 'waiting', 'mailed_at' => now(), 'amount' => $amount, 'result' => 'En attente du choix de l\'acheteur'], 'id = ?', [$r['id']]);
            return;
        }
        self::choose($c, $r, $o, (string)$c['policy'], null, 'orga');
    }

    /** Applique un choix (acheteur, organisateur ou défaut). Renvoie le texte du résultat. */
    public static function choose(array $c, array $r, array $o, string $choice, ?int $sessionId, string $by): string
    {
        $opts = array_filter(explode(',', (string)$c['options']));
        $allowed = $by === 'buyer' ? $opts : array_unique(array_merge($opts, [(string)$c['default_choice'], (string)$c['policy']]));
        if (!in_array($choice, $allowed, true)) throw new RuntimeException('Ce choix n\'est pas proposé.');
        if (!q("UPDATE event_change_orders SET state = 'busy' WHERE id = ? AND state IN ('todo','waiting','error')", [$r['id']])->rowCount()) throw new RuntimeException('Ce choix a déjà été enregistré.');
        $ev = one('SELECT * FROM events WHERE id = ?', [$o['event_id']]);
        try {
            $o = one('SELECT * FROM orders WHERE id = ?', [$o['id']]);
            if ($o['status'] !== 'paid') throw new RuntimeException('Cette commande n\'est plus active.');
            $tickets = self::tickets($o, $c['session_id'] ? (int)$c['session_id'] : null);
            $ids = array_map(fn($t) => (int)$t['id'], $tickets);
            $amount = 0; $code = null; $target = null;
            $base = ['tickets' => $ids, 'reason' => 'Événement annulé ou reporté', 'note' => $c['reason'], 'notify' => false, 'force' => true];
            switch ($choice) {
                case 'keep': $res = 'Billets conservés' . ($c['kind'] === 'postpone' ? ' pour le ' . fr_date((string)$c['new_starts_at']) : '') . '.'; break;
                case 'refund':
                    $amount = self::amountFor($o, $tickets, (bool)$c['refund_fees']);
                    $res = OrderOps::cancel($o, $base + ['mode' => $c['refund_fees'] ? 'full' : 'nofees']); break;
                case 'credit':
                    $res = OrderOps::cancel($o, $base + ['mode' => 'credit', 'bonus' => (int)$c['bonus_pct']]);
                    $g = one('SELECT g.* FROM orders o JOIN gift_cards g ON g.id = o.credit_gift_id WHERE o.id = ?', [$o['id']]);
                    if ($g) { $amount = (int)$g['initial']; $code = $g['code']; }
                    break;
                case 'exchange':
                    $target = one('SELECT * FROM sessions WHERE id = ? AND event_id = ? AND active = 1', [(int)$sessionId, $ev['id']]);
                    if (!$target || (int)$target['id'] === (int)$c['session_id']) throw new RuntimeException('Choisis une autre date.');
                    $res = OrderOps::changeSession($o, $ids, (int)$target['id'], true); break;
                default: throw new RuntimeException('Choix inconnu.');
            }
        } catch (Throwable $e) {
            update('event_change_orders', ['state' => $by === 'buyer' ? 'waiting' : 'error', 'tries' => (int)$r['tries'] + 1, 'result' => mb_substr('Erreur : ' . $e->getMessage(), 0, 255)], 'id = ?', [$r['id']]);
            throw $e;
        }
        update('event_change_orders', ['state' => 'done', 'choice' => $choice, 'chosen_by' => $by, 'amount' => $amount, 'target_session_id' => $target['id'] ?? null, 'result' => mb_substr($res, 0, 255), 'done_at' => now()], 'id = ?', [$r['id']]);
        Audit::log('event.change_choice', $o['ref'] . ' · ' . self::CHOICES[$choice] . ' (' . ['buyer' => 'acheteur', 'orga' => 'organisation', 'auto' => 'par défaut'][$by] . ')' . ($amount ? ' · ' . money($amount) : ''), (int)$ev['id'], (int)$o['id']);
        $html = match ($choice) {
            'keep' => '<p>C\'est noté : tu gardes tes billets' . ($c['kind'] === 'postpone' ? ', valables le <b>' . e(fr_date((string)$c['new_starts_at'])) . '</b>' : '') . '. Rien d\'autre à faire.</p>',
            'refund' => '<p><b>' . e(money($amount)) . '</b> ' . ($o['method'] === 'online' ? 'te sont remboursés sur ton moyen de paiement (compte quelques jours).' : 'te seront rendus par l\'organisateur.') . '</p>',
            'credit' => '<p>Tu reçois un <b>avoir de ' . e(money($amount)) . '</b>' . ((int)$c['bonus_pct'] ? ' (dont ' . (int)$c['bonus_pct'] . ' % offerts)' : '') . ', utilisable sur nos prochains événements avec le code <b style="font-family:monospace;font-size:16px">' . e((string)$code) . '</b>.</p>',
            'exchange' => '<p>Tes billets sont déplacés au <b>' . e(fr_date((string)$target['starts_at'])) . '</b> (mêmes QR codes, renvoyés par e-mail).</p>',
        };
        if ($by === 'orga') self::mailAnnounce($c, $ev, $o, $html, false);
        else self::mail($o, $ev, ($by === 'auto' ? 'Sans réponse de ta part : ' : 'Choix enregistré : ') . $ev['name'], ($by === 'auto' ? '<p>Le délai pour choisir est passé : on a appliqué la solution prévue.</p>' : '') . $html);
        if ($by !== 'auto') self::finishIfDone((int)$c['id']);
        return $res;
    }

    private static function remind(array $c, array $r): void
    {
        $o = one('SELECT * FROM orders WHERE id = ?', [$r['order_id']]);
        $ev = one('SELECT * FROM events WHERE id = ?', [$c['event_id']]);
        if ($o && $ev) self::mailAnnounce($c, $ev, $o, null, true, true);
        update('event_change_orders', ['reminded_at' => now()], 'id = ?', [$r['id']]);
    }

    /** Relance manuelle des indécis. */
    public static function remindAll(array $c): int
    {
        $n = 0;
        foreach (all("SELECT * FROM event_change_orders WHERE change_id = ? AND state = 'waiting'", [$c['id']]) as $r) { self::remind($c, $r); $n++; }
        return $n;
    }

    /** Applique tout de suite le choix par défaut à tous les indécis. */
    public static function closeNow(array $c): int
    {
        $n = 0;
        foreach (all("SELECT * FROM event_change_orders WHERE change_id = ? AND state = 'waiting'", [$c['id']]) as $r) {
            $o = one('SELECT * FROM orders WHERE id = ?', [$r['order_id']]);
            try { self::choose($c, $r, $o, (string)$c['default_choice'], null, 'auto'); $n++; } catch (Throwable $e) { log_line('reports', $e->getMessage()); }
        }
        self::process(1, (int)$c['id']);
        return $n;
    }

    public static function stats(array $c): array
    {
        $s = ['total' => 0, 'done' => 0, 'waiting' => 0, 'todo' => 0, 'errors' => 0, 'by' => [], 'refunded' => 0, 'credited' => 0, 'buyer' => 0];
        foreach (all('SELECT state, choice, chosen_by, COUNT(*) n, SUM(amount) a FROM event_change_orders WHERE change_id = ? GROUP BY state, choice, chosen_by', [$c['id']]) as $x) {
            $n = (int)$x['n']; $s['total'] += $n;
            if ($x['state'] === 'done') { $s['done'] += $n; if ($x['choice']) $s['by'][$x['choice']] = ($s['by'][$x['choice']] ?? 0) + $n; }
            elseif ($x['state'] === 'waiting') $s['waiting'] += $n;
            elseif ($x['state'] === 'error') $s['errors'] += $n;
            else $s['todo'] += $n;
            if ($x['choice'] === 'refund') $s['refunded'] += (int)$x['a'];
            if ($x['choice'] === 'credit') $s['credited'] += (int)$x['a'];
            if ($x['chosen_by'] === 'buyer') $s['buyer'] += $n;
        }
        return $s;
    }

    /** Ligne en attente de choix pour une commande (page acheteur). */
    public static function pendingFor(array $o): ?array
    {
        return one("SELECT r.*, c.kind, c.session_id, c.old_starts_at, c.new_starts_at, c.new_venue, c.options, c.default_choice, c.bonus_pct, c.refund_fees, c.deadline, c.reason, c.message, c.policy, c.event_id
            FROM event_change_orders r JOIN event_changes c ON c.id = r.change_id WHERE r.order_id = ? AND c.status = 'running' AND r.state IN ('waiting','error') ORDER BY r.id DESC LIMIT 1", [$o['id']]);
    }

    public static function lastFor(array $o): ?array
    {
        return one('SELECT r.*, c.kind, c.session_id, c.old_starts_at, c.new_starts_at FROM event_change_orders r JOIN event_changes c ON c.id = r.change_id WHERE r.order_id = ? ORDER BY r.id DESC LIMIT 1', [$o['id']]);
    }

    private static function mailAnnounce(array $c, array $ev, array $o, ?string $outcome, bool $choice, bool $reminder = false): void
    {
        $when = $c['session_id'] ? ' du ' . fr_date((string)$c['old_starts_at']) : '';
        if ($c['kind'] === 'cancel') {
            $subject = ($reminder ? 'Rappel : ' : '') . 'Annulation de ' . $ev['name'] . ($c['session_id'] ? ' (' . fr_date((string)$c['old_starts_at'], false) . ')' : '');
            $head = '<p>Mauvaise nouvelle : <b>' . e($ev['name']) . '</b>' . e($when) . ' est <b>annulé' . ($c['session_id'] ? 'e' : '') . '</b>.</p>';
        } else {
            $subject = ($reminder ? 'Rappel : ' : '') . $ev['name'] . ' est reporté au ' . fr_date((string)$c['new_starts_at'], false);
            $head = '<p><b>' . e($ev['name']) . '</b>' . e($when) . ' est <b>reporté au ' . e(fr_date((string)$c['new_starts_at'])) . '</b>' . ($c['new_venue'] ? ', à ' . e((string)$c['new_venue']) : '') . '.</p>';
        }
        $html = $head . '<p style="color:#555">Raison : ' . e((string)$c['reason']) . '</p>';
        if (!empty($c['message'])) $html .= '<div style="border-left:3px solid #d2d2d7;padding:2px 0 2px 14px;margin:14px 0">' . nl2br(e((string)$c['message'])) . '</div>';
        if ($outcome) $html .= $outcome;
        if ($choice) {
            $amount = self::amountFor($o, self::tickets($o, $c['session_id'] ? (int)$c['session_id'] : null), (bool)$c['refund_fees']);
            $list = [];
            foreach (array_filter(explode(',', (string)$c['options'])) as $k) $list[] = '<li>' . e(self::choiceText($c, $k, $amount)) . '</li>';
            $link = abs_url('/commande/' . $o['ref'] . '/choix', ['t' => $o['token']]);
            $html .= '<p>Tu peux choisir :</p><ul>' . implode('', $list) . '</ul>'
                . '<p><a href="' . e($link) . '" style="display:inline-block;background:#5B3DF5;color:#fff;padding:12px 22px;border-radius:999px;text-decoration:none;font-weight:600">Faire mon choix</a></p>'
                . '<p style="color:#555">Tu as jusqu\'au <b>' . e(fr_date((string)$c['deadline'])) . '</b>. Sans réponse, on appliquera : ' . e(mb_strtolower(self::choiceText($c, (string)$c['default_choice'], $amount))) . '.</p>';
        } elseif ($c['kind'] === 'postpone' && !$outcome) {
            $html .= '<p>Tes billets restent valables pour la nouvelle date, avec les mêmes QR codes : tu n\'as rien à faire. On te les renvoie à jour.</p>';
        }
        self::mail($o, $ev, $subject, $html);
    }

    public static function choiceText(array $c, string $k, int $amount): string
    {
        $credit = $amount + (int)round($amount * (int)$c['bonus_pct'] / 100);
        return match ($k) {
            'keep' => 'Garder mes billets pour le ' . fr_date((string)$c['new_starts_at']),
            'exchange' => 'Venir à une autre date',
            'credit' => 'Un avoir de ' . money($credit) . ((int)$c['bonus_pct'] ? ' (+' . (int)$c['bonus_pct'] . ' % offerts)' : '') . ' sur les prochains événements',
            'refund' => 'Le remboursement de ' . money($amount),
            default => $k,
        };
    }

    private static function mail(array $o, array $ev, string $subject, string $html): void
    {
        if (!is_email((string)$o['email'])) return;
        $org = one('SELECT * FROM organizers WHERE id = ?', [$o['organizer_id']]);
        try { Mailer::send((string)$o['email'], $subject, '<p>Bonjour ' . e((string)$o['first_name']) . ',</p>' . $html . '<p style="color:#86868b">Commande ' . e($o['ref']) . ' · ' . e($org['name'] ?? '') . (!empty($org['email']) ? ' · ' . e($org['email']) : '') . '</p>', [], $org['email'] ?? null); }
        catch (Throwable $e) { log_line('emails', 'Report/annulation ' . $o['ref'] . ' : ' . $e->getMessage()); }
    }
}
