<?php
declare(strict_types=1);

/**
 * 4.6 : messages aux participants, envoyés par une file (par lots, sans dépasser le temps d'exécution de l'hébergement).
 *  - public : détenteurs de billets (tous, arrivés, pas encore arrivés), liste d'attente ; filtres par tarif et par date ;
 *  - variables personnalisées ({prenom}, {nom}, {evenement}, {date}, {lieu}, {lien_billets}) et bouton vers les billets ;
 *  - envoi immédiat ou programmé, suivi destinataire par destinataire, annulation, nouvel essai des échecs, réutilisation.
 */
final class Broadcast
{
    public const AUDIENCES = ['all' => 'Tous les détenteurs de billets', 'out' => 'Ceux pas encore arrivés', 'in' => 'Ceux déjà entrés', 'waitlist' => 'Les inscrits de la liste d\'attente'];
    public const VARS = ['{prenom}' => 'Prénom', '{nom}' => 'Nom', '{evenement}' => 'Nom de l\'événement', '{date}' => 'Date', '{lieu}' => 'Lieu', '{lien_billets}' => 'Lien vers ses billets'];
    public const STATUS = ['scheduled' => 'Programmé', 'queued' => 'En file', 'sending' => 'En cours', 'sent' => 'Envoyé', 'cancelled' => 'Annulé'];
    public const TEMPLATES = [
        'infos' => ['Infos pratiques', 'Infos pratiques pour {evenement}', "Salut {prenom} !\n\nOn a hâte de te voir le {date}.\n\nOuverture des portes : …\nAccès : {lieu}, …\nÀ prévoir : ton billet sur ton téléphone (ou imprimé), une pièce d'identité.\n\nTes billets sont ici : {lien_billets}\n\nÀ très vite !"],
        'veille' => ['Rappel la veille', 'C\'est demain : {evenement}', "Salut {prenom},\n\nPetit rappel : c'est demain, le {date}, à {lieu}.\n\nPense à ton billet : {lien_billets}\n\nBonne soirée !"],
        'horaire' => ['Changement d\'horaire', 'Changement d\'horaire : {evenement}', "Salut {prenom},\n\nAttention, l'horaire change : …\n\nTon billet reste valable, rien à faire de ton côté.\n\nMerci de ta compréhension !"],
        'merci' => ['Merci après l\'événement', 'Merci d\'être venu à {evenement} !', "Salut {prenom},\n\nMerci d'avoir été là ! On espère que tu as passé un super moment.\n\nDis-nous ce que tu en as pensé en répondant à ce message.\n\nÀ la prochaine !"],
    ];

    /** Destinataires uniques : e-mail => [prénom, nom, commande]. */
    public static function recipients(array $ev, array $f): array
    {
        $who = (string)($f['who'] ?? 'all');
        $out = [];
        if ($who === 'waitlist') {
            $sql = "SELECT email, first_name, last_name FROM waitlist WHERE event_id = ? AND status IN ('waiting','offered','expired')";
            $p = [$ev['id']];
            if (!empty($f['session'])) { $sql .= ' AND session_id = ?'; $p[] = (int)$f['session']; }
            foreach (all($sql . ' ORDER BY id', $p) as $r) if (is_email((string)$r['email'])) $out[strtolower($r['email'])] ??= ['first' => $r['first_name'], 'last' => $r['last_name'], 'order' => null];
            return $out;
        }
        $sql = "SELECT o.id, o.email, o.first_name, o.last_name FROM tickets t JOIN orders o ON o.id = t.order_id WHERE t.event_id = ? AND t.status = 'valid' AND t.type IN ('ticket','invitation') AND o.email <> ''";
        $p = [$ev['id']];
        if (!empty($f['rate'])) { $sql .= ' AND t.rate_id = ?'; $p[] = (int)$f['rate']; }
        if (!empty($f['session'])) { $sql .= ' AND t.session_id = ?'; $p[] = (int)$f['session']; }
        if ($who === 'in') $sql .= ' AND t.entries > 0';
        if ($who === 'out') $sql .= ' AND t.entries = 0';
        foreach (all($sql . ' ORDER BY o.id', $p) as $r) if (is_email((string)$r['email'])) $out[strtolower($r['email'])] ??= ['first' => $r['first_name'], 'last' => $r['last_name'], 'order' => (int)$r['id']];
        return $out;
    }

    public static function filters(array $in): array
    {
        $who = (string)($in['who'] ?? 'all');
        return ['who' => isset(self::AUDIENCES[$who]) ? $who : 'all', 'rate' => (int)($in['rate'] ?? 0), 'session' => (int)($in['session'] ?? 0)];
    }

    /** Crée le message ; l'envoie tout de suite (premier lot) ou le programme. @return array la ligne messages */
    public static function queue(array $ev, string $subject, string $body, array $f, ?string $at = null, string $source = 'pro'): array
    {
        $subject = mb_substr(trim($subject), 0, 190); $body = trim($body);
        if ($subject === '' || $body === '') throw new RuntimeException('Objet et message obligatoires.');
        $f = self::filters($f);
        $ts = $at ? strtotime($at) : 0;
        if ($at && !$ts) throw new RuntimeException('Date d\'envoi invalide.');
        if ($ts && $ts < time() - 60) throw new RuntimeException('La date d\'envoi programmé est passée.');
        $n = count(self::recipients($ev, $f));
        if (!$ts && !$n) throw new RuntimeException('Personne ne correspond à ces critères.');
        $id = insert('messages', ['event_id' => $ev['id'], 'subject' => $subject, 'body' => $body, 'filters' => json_encode($f), 'recipients' => $n, 'sent' => 0, 'failed' => 0,
            'user_id' => user()['id'] ?? null, 'created_at' => now(), 'status' => $ts > time() + 60 ? 'scheduled' : 'queued', 'scheduled_at' => $ts ? date('Y-m-d H:i:s', $ts) : null, 'source' => $source]);
        $m = one('SELECT * FROM messages WHERE id = ?', [$id]);
        Audit::log('message.queued', ($m['status'] === 'scheduled' ? 'Programmé le ' . fr_date((string)$m['scheduled_at']) : 'Envoi') . ' · ' . $n . ' destinataire(s) · ' . mb_substr($subject, 0, 120), (int)$ev['id']);
        if ($m['status'] === 'queued') { self::start($m); self::process(40, $id); }
        return one('SELECT * FROM messages WHERE id = ?', [$id]);
    }

    /** Fige la liste des destinataires au moment de l'envoi (les nouveaux acheteurs d'un message programmé sont inclus). */
    private static function start(array $m): void
    {
        $ev = one('SELECT * FROM events WHERE id = ?', [$m['event_id']]);
        $f = json_decode((string)$m['filters'], true) ?: [];
        foreach (self::recipients($ev, $f) as $mail => $r)
            q('INSERT IGNORE INTO message_recipients (message_id, email, first_name, last_name, order_id) VALUES (?, ?, ?, ?, ?)', [$m['id'], $mail, $r['first'], $r['last'], $r['order']]);
        $n = (int)val('SELECT COUNT(*) FROM message_recipients WHERE message_id = ?', [$m['id']]);
        update('messages', ['status' => $n ? 'sending' : 'sent', 'recipients' => $n, 'started_at' => now(), 'finished_at' => $n ? null : now()], 'id = ?', [$m['id']]);
    }

    /** Lot d'envoi : démarre les messages programmés arrivés à échéance, envoie, clôt. */
    public static function process(int $limit = 80, ?int $only = null): int
    {
        $w = $only ? ' AND id = ' . (int)$only : '';
        foreach (all("SELECT * FROM messages WHERE ((status = 'scheduled' AND scheduled_at <= NOW()) OR status = 'queued')$w LIMIT 20") as $m) self::start($m);
        $n = 0;
        foreach (all("SELECT * FROM messages WHERE status = 'sending'$w ORDER BY id") as $m) {
            $ev = one('SELECT * FROM events WHERE id = ?', [$m['event_id']]);
            foreach (all("SELECT * FROM message_recipients WHERE message_id = ? AND state = 'todo' ORDER BY id LIMIT " . max(1, $limit - $n), [$m['id']]) as $r) {
                if (!q("UPDATE message_recipients SET state = 'busy' WHERE id = ? AND state = 'todo'", [$r['id']])->rowCount()) continue;
                $o = $r['order_id'] ? one('SELECT * FROM orders WHERE id = ?', [$r['order_id']]) : null;
                try {
                    Mailer::send((string)$r['email'], self::fill((string)$m['subject'], $ev, $r, $o, false), self::render($ev, (string)$m['body'], $r, $o));
                    update('message_recipients', ['state' => 'sent', 'sent_at' => now(), 'error' => null], 'id = ?', [$r['id']]);
                } catch (Throwable $e) {
                    update('message_recipients', ['state' => 'failed', 'error' => mb_substr($e->getMessage(), 0, 255)], 'id = ?', [$r['id']]);
                    log_line('emails', 'Message ' . $m['id'] . ' : ' . $e->getMessage());
                }
                $n++;
            }
            self::recount((int)$m['id']);
            if ($n >= $limit) break;
        }
        return $n;
    }

    private static function recount(int $id): void
    {
        $c = one("SELECT SUM(state = 'sent') s, SUM(state = 'failed') f, SUM(state IN ('todo','busy')) t FROM message_recipients WHERE message_id = ?", [$id]);
        $up = ['sent' => (int)$c['s'], 'failed' => (int)$c['f']];
        if (!(int)$c['t'] && val('SELECT status FROM messages WHERE id = ?', [$id]) === 'sending') { $up['status'] = 'sent'; $up['finished_at'] = now(); }
        update('messages', $up, 'id = ?', [$id]);
    }

    public static function cancel(array $m): void
    {
        if (!in_array($m['status'], ['scheduled', 'queued', 'sending'], true)) throw new RuntimeException('Ce message est déjà parti.');
        q("UPDATE message_recipients SET state = 'skipped' WHERE message_id = ? AND state = 'todo'", [$m['id']]);
        update('messages', ['status' => 'cancelled', 'finished_at' => now()], 'id = ?', [$m['id']]);
        self::recount((int)$m['id']);
        Audit::log('message.cancelled', mb_substr((string)$m['subject'], 0, 120), (int)$m['event_id']);
    }

    public static function sendNow(array $m): void
    {
        if ($m['status'] !== 'scheduled') throw new RuntimeException('Ce message n\'est pas programmé.');
        update('messages', ['scheduled_at' => now(), 'status' => 'queued'], 'id = ?', [$m['id']]);
        self::process(40, (int)$m['id']);
    }

    public static function retryFailed(array $m): int
    {
        $n = q("UPDATE message_recipients SET state = 'todo', error = NULL WHERE message_id = ? AND state = 'failed'", [$m['id']])->rowCount();
        if ($n) { update('messages', ['status' => 'sending', 'finished_at' => null], 'id = ?', [$m['id']]); self::process(40, (int)$m['id']); }
        return $n;
    }

    /** Remplace les variables. $html : échappe les valeurs (corps) ou non (objet). */
    public static function fill(string $text, array $ev, array $r, ?array $o, bool $html = true): string
    {
        $session = $o && $o['session_id'] ? one('SELECT * FROM sessions WHERE id = ?', [$o['session_id']]) : null;
        $link = $o ? abs_url('/commande/' . $o['ref'], ['t' => $o['token']]) : abs_url('/e/' . $ev['slug']);
        $map = ['{prenom}' => (string)($r['first_name'] ?? ''), '{nom}' => (string)($r['last_name'] ?? ''), '{evenement}' => (string)$ev['name'],
            '{date}' => fr_date((string)($session['starts_at'] ?? $ev['starts_at'])), '{lieu}' => trim((string)$ev['venue'] . ((string)$ev['city'] !== '' ? ', ' . $ev['city'] : ''), ', '), '{lien_billets}' => $link];
        if (!$html) return strtr($text, $map);
        $out = e($text);
        foreach ($map as $k => $v) $out = str_replace(e($k), $k === '{lien_billets}' ? '<a href="' . e($v) . '">' . e($v) . '</a>' : e($v), $out);
        return $out;
    }

    public static function render(array $ev, string $body, array $r, ?array $o): string
    {
        $btn = $o ? '<p style="margin:22px 0"><a href="' . e(abs_url('/commande/' . $o['ref'], ['t' => $o['token']])) . '" style="display:inline-block;background:#0071e3;color:#fff;padding:12px 22px;border-radius:999px;text-decoration:none;font-weight:600">Voir mes billets</a></p>' : '';
        $why = $o ? 'Tu le reçois car tu as un billet pour cet événement.' : 'Tu le reçois car tu es inscrit sur la liste d\'attente.';
        return '<div style="white-space:pre-line;line-height:1.5">' . self::fill($body, $ev, $r, $o) . '</div>' . $btn
            . '<p style="color:#6e6e73;font-size:13px;margin-top:22px">Message de l\'organisateur de « ' . e($ev['name']) . ' ». ' . $why . '</p>';
    }
}
