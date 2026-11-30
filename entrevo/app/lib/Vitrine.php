<?php
declare(strict_types=1);

/**
 * 4.7 : contenu du site vitrine (page d'accueil, fonctionnalités, solutions, tarifs).
 * Tout ce qui est annoncé ici existe dans le logiciel ; les captures viennent de la démo (entrevo-outils/captures-vitrine.js).
 */
final class Vitrine
{
    public static function img(string $name): string { return asset('img/vitrine/' . $name . (is_file(ROOT . '/assets/img/vitrine/' . $name . '.webp') ? '.webp' : '.jpg')); }

    /** Capture dans un cadre de navigateur. */
    public static function shot(string $name, string $alt, bool $eager = false): string
    {
        return '<figure class="vt-shot"><div class="vt-shot-bar" aria-hidden="true"><i></i><i></i><i></i></div><img src="' . e(self::img($name)) . '" alt="' . e($alt) . '" width="1280" height="800"' . ($eager ? ' fetchpriority="high"' : ' loading="lazy"') . ' decoding="async"></figure>';
    }

    /** Capture mobile dans un cadre de téléphone. */
    public static function phone(string $name, string $alt, string $cls = ''): string
    {
        return '<figure class="vt-phone ' . e($cls) . '"><img src="' . e(self::img($name)) . '" alt="' . e($alt) . '" width="600" height="1298" loading="lazy" decoding="async"></figure>';
    }

    /** Les six grands domaines du produit. */
    public static function areas(): array
    {
        return [
            'billetterie' => ['icon' => 'ticket', 'name' => 'Billetterie en ligne', 'short' => 'Vends en ligne, sur ton site et au guichet.', 'img' => 'page-evenement',
                'lead' => 'Une billetterie complète, de la page d\'événement au remboursement : tarifs fins, parcours d\'achat rapide sur mobile, vente sur ton site et sur place, et la main sur chaque commande.',
                'cats' => ['sell'],
                'blocks' => [
                    ['Des tarifs qui suivent ta stratégie', 'tarifs', ['Tarifs par date, contingents partagés (fosse, balcon, carré or)', 'Early bird automatique, prix dynamiques selon le remplissage', 'Codes promo, tarifs réservés par lien, préventes privées', 'Visibilité planifiée, « plus que X places », badges de mise en avant', 'Grille catégories × tarifs pour les salles à placement']],
                    ['Un achat en quelques secondes, surtout sur mobile', 'achat-mobile', ['Tiroir d\'achat pensé pour le téléphone, sans compte obligatoire', 'Paiement en plusieurs fois avec Alma, Klarna ou PayPal', 'Billets PDF, Apple Wallet et Google Wallet', 'Billetterie, e-mails et billets en français ou en anglais']],
                    ['Vends partout, pas seulement sur Internet', 'guichet', ['Widget intégré à ton site, sans quitter ta page', 'Guichet plein écran avec rendu de monnaie, réservations et ticket thermique', 'Revendeurs et points de vente, billets à imprimer numérotés', 'Borne libre-service sur tablette']],
                    ['La main sur chaque commande', 'participants', ['Annulation avec remboursement total, partiel, hors frais ou avoir', 'Ajout de billets, changement de tarif ou de date', 'Fiche participant : réédition, transfert, renvoi, entrée manuelle', 'Annuler ou reporter tout un événement, avec choix laissé aux acheteurs']],
                ]],
            'jour-j' => ['icon' => 'scan', 'name' => 'Contrôle d\'accès & jour J', 'short' => 'Des entrées fluides, même sans réseau.', 'img' => 'controle',
                'lead' => 'Le jour J se joue à l\'entrée. Scan hors ligne sur n\'importe quel téléphone, bracelets NFC, jauges en direct et un vrai PC sécurité pour garder la main.',
                'cats' => ['onsite'],
                'blocks' => [
                    ['Le scan qui ne lâche pas', 'scan', ['Tous les billets de la soirée téléchargés sur chaque appareil : des dizaines de milliers, réponse instantanée sans réseau', 'Pastille de synchronisation, doublons entre appareils détectés et signalés au retour du réseau', 'Smartphones, terminaux à gâchette (PDA) et douchettes, bracelets NFC (APK Entrevo Pro)', 'Opérateurs connectés par code ou QR code, sans compte ; verrouillage par code PIN, effacement à distance']],
                    ['Tout voir en direct', 'controle', ['Jauge, débit par minute, file d\'attente et temps d\'attente estimé', 'Postes de contrôle : tarifs, dates, sens, âge ou identité, consignes et couleur', 'Recherche par nom, e-mail ou commande, liste des invités, entrée manuelle', 'Rapport de contrôle : par poste, tarif, appareil, refus, doublons, exports CSV']],
                    ['Un PC sécurité digne de ce nom', 'pc-securite', ['Écran plein écran : jauges par zone, flux, refus, téléphones connectés', 'Main courante horodatée, exportable', 'Messages urgents aux contrôleurs avec accusé de lecture', 'Vestiaire, badges nominatifs, objets trouvés']],
                ]],
            'cashless' => ['icon' => 'bag', 'name' => 'Entrevo Pay : cashless & bars', 'short' => 'Bars, restauration et recharges, sans espèces.', 'img' => 'cashless',
                'lead' => 'Un vrai système de caisse pour tes bars et ta restauration : bracelets ou cartes cashless, caisse Android, recharges en ligne, stocks et clôtures. Le tout relié à ta billetterie.',
                'cats' => [],
                'keys' => ['cashless', 'bracelets'],
                'blocks' => [
                    ['Une caisse pensée pour le rush', 'cashless', ['Appli caisse Android ou web, hors ligne', 'Cashless (bracelet NFC, carte, QR du billet), carte bancaire et espèces', 'Formules, options, consignes éco-cups, happy hours, offerts tracés', 'Additions, préparation et écran d\'appel, click & collect depuis le téléphone']],
                    ['L\'argent sous contrôle', 'cashless', ['Recharges en ligne et sur place, remboursement des soldes', 'Annulation des ventes et recharges depuis le back-office, avec motif', 'Comptage de caisse, X et Z, validation par le responsable', 'Stocks par bar, réassorts, prévisions de rupture']],
                ]],
            'marketing' => ['icon' => 'megaphone', 'name' => 'Remplir ta salle', 'short' => 'Fais revenir ton public, édition après édition.', 'img' => 'campagnes',
                'lead' => 'Ta billetterie connaît ton public : sers-t\'en. Campagnes e-mail et SMS, relances automatiques, fidélité, ambassadeurs et messages aux participants, sans outil externe.',
                'cats' => ['market'],
                'blocks' => [
                    ['Des campagnes qui vendent', 'campagnes', ['Campagnes e-mail et SMS vers tes anciens participants', 'Relance des paniers abandonnés, rappel la veille, demande d\'avis', 'Automatisations : anniversaire, « tu nous manques », parrainage', 'Synchronisation Brevo / Mailchimp, Meta et Google Analytics côté serveur']],
                    ['Parle à ceux qui viennent', 'messages', ['Messages aux participants, programmés et suivis destinataire par destinataire', 'Liste d\'attente avec offres automatiques, bourse aux billets officielle', 'Ambassadeurs et liens de suivi, visuels réseaux sociaux prêts à poster', 'Mini-site et page par blocs pour ton événement']],
                ]],
            'pilotage' => ['icon' => 'chart', 'name' => 'Pilotage & gestion', 'short' => 'Chiffres, compta et équipes au même endroit.', 'img' => 'tableau-de-bord',
                'lead' => 'Les chiffres utiles, sans tableur : ventes en direct, prévisions, bordereau SACEM et CNV, factures, budget, bénévoles et artistes.',
                'cats' => ['money', 'team', 'connect'],
                'blocks' => [
                    ['Les chiffres qui comptent', 'statistiques', ['Tableau de bord, entonnoir de conversion, sources de ventes', 'Prévision de remplissage et alertes de tendance', 'Bilan PDF, partage des chiffres en lecture seule', 'Bordereau de recettes pour la SACEM, la SACD et le CNV']],
                    ['Toute l\'organisation', 'tableau-de-bord', ['Factures, relevés de reversement, export comptable, TVA par tarif', 'Budget prévisionnel, tâches, documents et contrats', 'Bénévoles : planning, pointage, repas, documents signés', 'Rôles personnalisés, journal d\'activité, API et webhooks']],
                ]],
            'applis' => ['icon' => 'sparkles', 'name' => 'Les applis', 'short' => 'Ton événement dans la poche.', 'img' => 'appli-orga',
                'lead' => 'Une appli pour l\'organisateur, une pour les contrôleurs, une pour les bars. Installables depuis le navigateur ou en APK Android, avec notifications et NFC.',
                'cats' => [],
                'keys' => ['app-orga', 'controle', 'cashless'],
                'blocks' => [
                    ['L\'appli organisateur', 'appli-orga', ['Ventes en direct, jauge et recette du jour', 'Notifications à chaque vente, palier, événement complet ou alerte de jauge', 'Vente rapide sur place et message express aux participants', 'Ouverture et clôture des ventes en un geste']],
                    ['Scan et caisse', 'scan', ['Appli de scan hors ligne, avec lecteur NFC dans l\'APK Entrevo Pro', 'Appli caisse Entrevo Pay pour les bars et la restauration', 'Aucun matériel spécifique : les téléphones de ton équipe suffisent']],
                ]],
        ];
    }

    public static function solutions(): array
    {
        return [
            'festivals' => ['name' => 'Festivals', 'title' => 'Pour les festivals', 'img' => 'cashless',
                'lead' => 'Pass, jours, camping, cashless, bénévoles, PC sécurité : tout ce que demande un festival, dans un seul outil relié de bout en bout.',
                'pains' => [['Des entrées qui bouchonnent', 'Scan hors ligne sur les téléphones de ton équipe, bracelets NFC, file d\'attente et temps d\'attente affichés au PC.'], ['Des bars difficiles à suivre', 'Entrevo Pay : caisse, cashless, stocks et clôtures, avec le chiffre d\'affaires en direct.'], ['Des centaines de bénévoles', 'Planning, pointage, repas, hébergement et documents signés en ligne.']],
                'areas' => ['billetterie', 'jour-j', 'cashless', 'pilotage']],
            'salles' => ['name' => 'Salles & théâtres', 'title' => 'Pour les salles de spectacle et les théâtres', 'img' => 'tarifs',
                'lead' => 'Une saison entière en quelques clics : placement numéroté, abonnements, guichet, bordereaux SACEM et CNV, et des spectateurs qui reviennent.',
                'pains' => [['Une saison à programmer', 'Duplication sur 52 dates, grille catégories × tarifs, abonnements et pass saison.'], ['Un guichet qui doit suivre', 'Guichet plein écran, réservations à régler, billets thermiques Boca.'], ['Des déclarations à faire', 'Bordereau de recettes par tarif, TTC, HT et TVA, export comptable.']],
                'areas' => ['billetterie', 'marketing', 'pilotage', 'jour-j']],
            'associations' => ['name' => 'Associations', 'title' => 'Pour les associations, MJC et clubs', 'img' => 'evenement',
                'lead' => 'Une billetterie professionnelle sans budget : billets gratuits à 0 €, adhésions, dons, buvette et bénévoles, sans abonnement obligatoire.',
                'pains' => [['Peu de moyens', 'Billets gratuits à 0 €, pas d\'abonnement obligatoire, frais payables par l\'acheteur.'], ['Une petite équipe', 'Appli organisateur, tâches partagées, rôles et droits par personne.'], ['Des comptes à rendre', 'Bilans et dossiers de subvention, factures et export comptable.']],
                'areas' => ['billetterie', 'marketing', 'applis', 'pilotage']],
            'salons' => ['name' => 'Salons, sport & conférences', 'title' => 'Pour les salons, le sport et les conférences', 'img' => 'participants',
                'lead' => 'Inscriptions avec formulaires, badges nominatifs, accréditations, plusieurs jours ou plusieurs salles : chaque participant est au bon endroit.',
                'pains' => [['Des inscriptions détaillées', 'Formulaires avancés et conditionnels, pièces jointes, réponses exportables.'], ['Des accès différenciés', 'Accréditations par zone, badges imprimés à l\'arrivée, contrôle d\'identité.'], ['Des exposants et partenaires', 'Invitations en masse, codes partenaires, devis et facturation de groupes.']],
                'areas' => ['billetterie', 'jour-j', 'pilotage', 'marketing']],
        ];
    }

    /** Étapes de la page d'accueil (onglets). */
    public static function journey(): array
    {
        return [
            ['Vendre', 'page-evenement', 'Ta page d\'événement est en ligne en cinq minutes. Tes spectateurs achètent sur mobile, sur ton site ou au guichet, et toi tu suis chaque vente en direct.'],
            ['Accueillir', 'controle', 'Les téléphones de ton équipe deviennent des scanners, même sans réseau. Au PC sécurité, tu vois les jauges, le débit et les refus en temps réel.'],
            ['Encaisser', 'cashless', 'Aux bars, Entrevo Pay gère la caisse, le cashless, les recharges et les stocks. Le chiffre d\'affaires remonte à la seconde.'],
            ['Piloter', 'statistiques', 'Ventes, recettes, prévisions, bordereaux et factures : les chiffres sont prêts quand tu en as besoin, sans tableur.'],
        ];
    }

    public static function faq(): array
    {
        $p = (string)setting('platform_name', 'Entrevo');
        return [
            ['Combien ça coûte ?', 'Les billets gratuits sont gratuits, toujours. Pour les billets payants, une commission par billet que tu peux faire payer à l\'acheteur. Selon la formule choisie, l\'abonnement mensuel réduit ou remplace la commission. Tout est détaillé sur la page Tarifs.'],
            ['Quand est-ce que je reçois l\'argent ?', 'Les paiements en ligne sont encaissés puis reversés sur ton compte bancaire par virement, avec un relevé et une facture de commission chaque mois.'],
            ['Il faut du matériel pour le contrôle ou les bars ?', 'Non : les téléphones de ton équipe suffisent, pour le scan comme pour la caisse. Douchettes, imprimantes thermiques et bracelets NFC sont compatibles si tu en as.'],
            ['Je viens d\'une autre billetterie, c\'est compliqué ?', 'Non : on t\'aide à importer tes contacts et tes billets déjà vendus (ils passent au contrôle comme les autres). Demande une migration accompagnée.'],
            ['Et si je dois annuler ou reporter ?', 'Tu annules ou reportes en quelques clics : remboursement, avoir ou choix laissé à chaque acheteur, avec les e-mails envoyés pour toi et un suivi commande par commande.'],
            ['Mes données sont-elles protégées ?', 'Les données de tes participants t\'appartiennent. ' . $p . ' respecte le RGPD : consentements, export et suppression des données, durées de conservation.'],
        ];
    }

    /** Modules disponibles d'un domaine (catalogue). */
    public static function modules(array $area): array
    {
        $all = array_filter(Features::all(), fn($f) => $f['status'] !== 'soon' && empty($f['extra']));
        return array_filter($all, fn($f, $k) => in_array($f['cat'], $area['cats'], true) || in_array($k, $area['keys'] ?? [], true), ARRAY_FILTER_USE_BOTH);
    }

    public static function liveCount(): int
    {
        return count(array_filter(Features::all(), fn($f) => $f['status'] !== 'soon' && empty($f['extra'])));
    }

    /** Formules publiques (Super-admin › Formules) ; à défaut, la commission des réglages. */
    public static function plans(): array
    {
        $plans = [];
        try { $plans = array_values(array_filter(Billing::plans(true), fn($p) => !empty($p['public']))); } catch (Throwable $e) { /* pas de formules */ }
        if (!$plans) $plans = [['id' => 0, 'name' => 'Standard', 'description' => 'Toutes les fonctions, sans abonnement.', 'monthly_price' => 0, 'fee_percent' => setting('fee_percent', 0), 'fee_fixed' => setting('fee_fixed', 0), 'modules' => null, 'is_default' => 1]];
        foreach ($plans as &$p) {
            $p['pct'] = (float)($p['fee_percent'] ?? setting('fee_percent', 0));
            $p['fixed'] = (int)($p['fee_fixed'] ?? setting('fee_fixed', 0));
            $p['mods'] = $p['modules'] ? array_values(array_filter(array_map('trim', explode(',', (string)$p['modules'])))) : [];
        }
        return $plans;
    }

    public static function pct(float $v): string { return rtrim(rtrim(number_format($v, 2, ',', ''), '0'), ','); }
}
