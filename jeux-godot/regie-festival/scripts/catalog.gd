## Catalogue des installations : coûts, emprises, capacités.
## taille = emprise au sol (x, z) en mètres, centre = décalage du centre de l'emprise par rapport à l'origine du modèle.
class_name Catalog
extends RefCounted

const CATS := ["Accès", "Scènes", "Bars & restauration", "Sanitaires", "Sécurité & secours", "Technique", "Confort"]

const ITEMS := {
	"entryS": {"nom": "Petite entrée (4 couloirs)", "cat": "Accès", "cout": 8000, "w": 10.0, "lanes": 4, "entry": true, "taille": Vector2(18, 12), "centre": Vector2(0, -6),
		"kva": 4, "staff": 0, "desc": "Sur la clôture sud. Pré-filtrage, palpation puis scan du billet. Jusqu'à 4 couloirs."},
	"entry": {"nom": "Entrée moyenne (8 couloirs)", "cat": "Accès", "cout": 14000, "w": 18.0, "lanes": 8, "entry": true, "taille": Vector2(26, 12), "centre": Vector2(0, -6),
		"kva": 6, "staff": 0, "desc": "Sur la clôture sud. Pré-filtrage, palpation puis scan. Jusqu'à 8 couloirs."},
	"entryL": {"nom": "Grande entrée (14 couloirs)", "cat": "Accès", "cout": 24000, "w": 30.0, "lanes": 14, "entry": true, "taille": Vector2(38, 12), "centre": Vector2(0, -6),
		"kva": 10, "staff": 0, "desc": "Sur la clôture sud. Pré-filtrage, palpation puis scan. Jusqu'à 14 couloirs."},
	"busHub": {"nom": "Gare routière navettes", "cat": "Accès", "cout": 18000, "taille": Vector2(90, 18), "centre": Vector2(0, 0), "out": true, "hub": true, "unique": true,
		"kva": 3, "staff": 0, "desc": "De l'autre côté de la route, contre la chaussée. Quais de dépose et de reprise séparés, files en barrières par ligne, sas d'embarquement."},
	"parking": {"nom": "Parking public (380 places)", "cat": "Accès", "cout": 6000, "taille": Vector2(60, 40), "centre": Vector2(0, 0), "out": true, "places": 380, "ptype": "public",
		"kva": 0, "staff": 0, "desc": "Champ fauché, balisé, éclairé. Entre les routes d'accès, côté sud de la départementale. ~2,4 personnes par voiture."},
	"parking_pmr": {"nom": "Parking PMR (60 places)", "cat": "Accès", "cout": 2500, "taille": Vector2(30, 22), "centre": Vector2(0, 0), "out": true, "places": 60, "ptype": "pmr",
		"kva": 0, "staff": 0, "desc": "Places élargies au plus près des entrées. Obligatoire pour l'accessibilité."},
	"scene_grande": {"nom": "Grande scène", "cat": "Scènes", "cout": 120000, "taille": Vector2(46, 20), "centre": Vector2(0, -6.5),
		"fosse": [22.0, 46.0], "attrait": 3.0, "kva": 250, "staff": 14,
		"desc": "Scène 22 m, écrans géants, line arrays, barrière anti-écrasement. Laissez 45 m de libre devant pour le public."},
	"scene_moyenne": {"nom": "Scène moyenne", "cat": "Scènes", "cout": 45000, "taille": Vector2(21, 15), "centre": Vector2(0, -4.5),
		"fosse": [14.0, 28.0], "attrait": 1.6, "kva": 120, "staff": 7,
		"desc": "Scène 14 m. Prévoir ~28 m de libre devant."},
	"scene_dj": {"nom": "Scène DJ", "cat": "Scènes", "cout": 18000, "taille": Vector2(16, 12), "centre": Vector2(0, -3.5),
		"fosse": [9.0, 18.0], "attrait": 0.8, "kva": 60, "staff": 4,
		"desc": "Petite scène électro. ~18 m de libre devant."},
	"bar": {"nom": "Bar conteneur", "cat": "Bars & restauration", "cout": 6000, "taille": Vector2(7, 4.5), "centre": Vector2(0, 0.6),
		"service": "boire", "debit": 700, "marge": 3.5, "kva": 15, "staff": 10, "desc": "Bières, softs. 10 serveurs, ~700 boissons/h, marge 3,50 €."},
	"truck_burgers": {"nom": "Food truck Burgers", "cat": "Bars & restauration", "cout": 900, "taille": Vector2(7.6, 4.2), "centre": Vector2(0.2, 0.8),
		"service": "manger", "debit": 120, "marge": 2.8, "kva": 20, "staff": 0, "desc": "Commission 25 % sur un panier moyen de 11 €."},
	"truck_tacos": {"nom": "Food truck Tacos", "cat": "Bars & restauration", "cout": 900, "taille": Vector2(7.6, 4.2), "centre": Vector2(0.2, 0.8),
		"service": "manger", "debit": 120, "marge": 2.5, "kva": 20, "staff": 0, "desc": "Commission 25 %."},
	"truck_crepes": {"nom": "Food truck Crêpes", "cat": "Bars & restauration", "cout": 700, "taille": Vector2(7.6, 4.2), "centre": Vector2(0.2, 0.8),
		"service": "manger", "debit": 150, "marge": 1.6, "kva": 15, "staff": 0, "desc": "Rapide mais petit panier."},
	"truck_pizza": {"nom": "Food truck Pizza", "cat": "Bars & restauration", "cout": 900, "taille": Vector2(7.6, 4.2), "centre": Vector2(0.2, 0.8),
		"service": "manger", "debit": 100, "marge": 3.0, "kva": 25, "staff": 0, "desc": "Commission 25 %."},
	"truck_frites": {"nom": "Food truck Frites", "cat": "Bars & restauration", "cout": 700, "taille": Vector2(7.6, 4.2), "centre": Vector2(0.2, 0.8),
		"service": "manger", "debit": 180, "marge": 1.4, "kva": 25, "staff": 0, "desc": "Très gros débit."},
	"truck_veggie": {"nom": "Food truck Veggie", "cat": "Bars & restauration", "cout": 800, "taille": Vector2(7.6, 4.2), "centre": Vector2(0.2, 0.8),
		"service": "manger", "debit": 110, "marge": 2.6, "kva": 15, "staff": 0, "desc": "Commission 25 %. Bonus satisfaction."},
	"toilettes": {"nom": "Bloc sanitaire", "cat": "Sanitaires", "cout": 5000, "taille": Vector2(15, 3.5), "centre": Vector2(0, 0.4),
		"service": "toilettes", "debit": 450, "kva": 1, "staff": 2, "desc": "10 cabines + urinoirs, ~450 passages/h. Compter 1 bloc pour 1 500 personnes."},
	"eau": {"nom": "Point d'eau potable", "cat": "Sanitaires", "cout": 1200, "taille": Vector2(4, 2.5), "centre": Vector2(0, 0.2),
		"service": "eau", "debit": 900, "kva": 0, "staff": 0, "desc": "Gratuit pour le public. Réduit les malaises par forte chaleur."},
	"secours": {"nom": "Poste de secours", "cat": "Sécurité & secours", "cout": 5000, "taille": Vector2(7, 6), "centre": Vector2(0, 0.2),
		"kva": 5, "staff": 6, "desc": "Prend en charge les malaises et blessures. 1 poste pour ~8 000 personnes."},
	"exit": {"nom": "Issue de secours (10 UP)", "cat": "Sécurité & secours", "cout": 600, "up": 10, "taille": Vector2(7, 3), "centre": Vector2(0, 0),
		"kva": 0, "staff": 0, "desc": "Portail de 6 m dans la clôture, fermé en temps normal, ouvert par les stadiers en cas d'évacuation. 10 unités de passage (~450 pers./min)."},
	"exitL": {"nom": "Grande issue de secours (20 UP)", "cat": "Sécurité & secours", "cout": 1100, "up": 20, "taille": Vector2(13, 3), "centre": Vector2(0, 0),
		"kva": 0, "staff": 0, "desc": "Portail de 12 m dans la clôture. 20 unités de passage (~900 pers./min). Règle : 1 UP pour 100 personnes, entrées comprises."},
	"assembly": {"nom": "Point de rassemblement", "cat": "Sécurité & secours", "cout": 300, "taille": Vector2(16, 10), "centre": Vector2(0, 0), "outside": true,
		"kva": 0, "staff": 0, "desc": "Hors de l'enceinte (parvis ou parkings). Accueille ~3 000 personnes évacuées pour le comptage."},
	"securite": {"nom": "PC sécurité", "cat": "Sécurité & secours", "cout": 4000, "taille": Vector2(7, 6), "centre": Vector2(0, 0.2),
		"agents": 25, "kva": 5, "staff": 25, "desc": "+25 agents de sécurité : fouilles plus rapides, moins de bagarres."},
	"groupe": {"nom": "Groupe électrogène 400 kVA", "cat": "Technique", "cout": 2500, "taille": Vector2(6, 4.2), "centre": Vector2(0.15, 0),
		"prod": 400, "kva": 0, "staff": 0, "desc": "Alimente scènes, bars et food trucks. Sans assez de puissance : coupures."},
	"lampadaire": {"nom": "Lampadaire", "cat": "Technique", "cout": 400, "taille": Vector2(1.2, 1.2), "centre": Vector2(0, 0),
		"lumiere": 16.0, "kva": 1, "staff": 0, "desc": "Éclaire les allées la nuit (sécurité et confort)."},
	"tables": {"nom": "Tables de pique-nique", "cat": "Confort", "cout": 900, "taille": Vector2(10, 6.5), "centre": Vector2(0.4, 0),
		"confort": 40, "kva": 0, "staff": 0, "desc": "40 places assises près de la restauration."},
	"chill": {"nom": "Espace chill", "cat": "Confort", "cout": 1500, "taille": Vector2(12, 6), "centre": Vector2(0, -0.6),
		"confort": 30, "kva": 0, "staff": 0, "desc": "Banquettes et plantes : lieu de repos."},
}

const PROG := [
	{"nom": "Découverte", "mult": 0.6, "cout": {"scene_grande": 8000, "scene_moyenne": 3000, "scene_dj": 1200}},
	{"nom": "Confirmé", "mult": 1.0, "cout": {"scene_grande": 30000, "scene_moyenne": 12000, "scene_dj": 4000}},
	{"nom": "Tête d'affiche", "mult": 1.8, "cout": {"scene_grande": 110000, "scene_moyenne": 40000, "scene_dj": 15000}},
]

## Personnel (repris de l'ancien jeu) : coût horaire, bornes, description.
const ROLES := [
	{"k": "scanners", "n": "Contrôle billets", "d": "Un scanneur par portique ouvert (~14 billets/min, 19 en RFID).", "cost": 19, "max": 144},
	{"k": "secuIn", "n": "Sécurité · entrées", "d": "Palpation : un agent par portique ouvert (~4,6 pers./min).", "cost": 32, "max": 180},
	{"k": "stewards", "n": "Stadiers", "d": "Orientent le public dans les allées et les files, tiennent les fosses filtrées et ouvrent les issues de secours en cas d'évacuation.", "cost": 19, "max": 180},
	{"k": "boxOffice", "n": "Billetterie sur place", "d": "Caissiers aux entrées : un peu plus d'une vente par minute chacun.", "cost": 18, "max": 90},
	{"k": "crossAg", "n": "Signaleurs de traversée", "d": "Aux passages piétons : arrêtent les voitures pour faire traverser la foule (deux par passage).", "cost": 19, "max": 60},
	{"k": "polTraffic", "n": "Police · circulation", "d": "Aux passages piétons (deux par passage) : moins de bouchons.", "cost": 55, "max": 40},
	{"k": "polRoad", "n": "Police · fermetures de route", "d": "Deux policiers par barrage : sans eux, un barrage ne tient pas.", "cost": 55, "max": 40},
	{"k": "traffic", "n": "Agents de parking", "d": "Guident les voitures dans les parkings : chaque parking absorbe 5 voitures/min, +2,5 par agent (18 max).", "cost": 19, "max": 120},
	{"k": "shuttleAg", "n": "Agents navettes", "d": "Aux quais de la gare routière : descente plus rapide, files et sas d'embarquement tenus (sinon bousculades).", "cost": 19, "max": 60},
	{"k": "secuStage", "n": "Sécurité · scènes", "d": "Devant les scènes, contre la pression de la foule.", "cost": 32, "max": 240},
	{"k": "secuPatrol", "n": "Sécurité · patrouilles", "d": "En binômes : bagarres, intrusions, colis.", "cost": 32, "max": 72},
	{"k": "medics", "n": "Secouristes", "d": "En binômes depuis le poste de secours.", "cost": 25, "max": 48},
]
const STAFF_DEF := {"scanners": 12, "secuIn": 12, "stewards": 10, "boxOffice": 4, "crossAg": 8, "polTraffic": 0, "traffic": 8, "shuttleAg": 6, "polRoad": 0, "secuStage": 20, "secuPatrol": 8, "medics": 8}
const SEARCH := {
	"light": {"n": "Légère", "speed": 1.15, "catch": 0.35, "cost": 0},
	"std": {"n": "Standard", "speed": 1.0, "catch": 0.6, "cost": 0},
	"strong": {"n": "Renforcée", "speed": 0.72, "catch": 0.85, "cost": 0},
	"dogs": {"n": "Renforcée + chiens", "speed": 0.68, "catch": 0.95, "cost": 1800},
}
const ROAD_MODES := {
	"open": "Ouverte (double sens)",
	"lane": "Une voie fermée (alternée)",
	"oneway": "Sens unique",
	"filter": "Barrages filtrants (fermée)",
}
const BUS := {
	"mini": {"n": "Minibus", "cap": 22, "costH": 55, "len": 7.0, "dwell": 1.0, "col": Color("E9E4D6")},
	"std": {"n": "Bus urbain", "cap": 90, "costH": 95, "len": 12.0, "dwell": 1.2, "col": Color("2E6FD8")},
	"artic": {"n": "Bus articulé", "cap": 140, "costH": 140, "len": 18.0, "dwell": 1.5, "col": Color("D8342E")},
	"dbl": {"n": "Autocar (places assises)", "cap": 59, "costH": 120, "len": 13.0, "dwell": 2.5, "col": Color("1F9D6A")},
}
const LINES := {
	"gare": {"n": "Gare SNCF", "trip": 18.0, "side": -1, "w": 0.55, "col": Color("2E6FD8"), "d": "Les visiteurs venus en train."},
	"centre": {"n": "Centre-ville", "trip": 14.0, "side": 1, "w": 0.45, "col": Color("E0A020"), "d": "Hôtels, bars et quartiers du centre."},
	"relais": {"n": "Parking relais", "trip": 9.0, "side": -1, "w": 0.0, "relay": true, "col": Color("1F9D6A"), "d": "Parking moins cher à l'extérieur (3 €), relié par navette : soulage la route et les parkings."},
}
const LINEK := ["gare", "centre", "relais"]
const CROSS_MODES := {"ped": "Priorité piétons", "bal": "Équilibré", "car": "Priorité voitures"}

static func is_out(id: String) -> bool:
	return ITEMS.has(id) and ITEMS[id].get("out", false)

static func is_exit(id: String) -> bool:
	return ITEMS.get(id, {}).has("up")

static func is_entry(id: String) -> bool:
	return ITEMS.has(id) and ITEMS[id].get("entry", false)

static func item(id: String) -> Dictionary:
	return ITEMS[id]

static func ids_in(cat: String) -> Array:
	var out := []
	for k in ITEMS:
		if ITEMS[k]["cat"] == cat:
			out.append(k)
	return out

static func is_stage(id: String) -> bool:
	return id.begins_with("scene_")

static func euros(v: float) -> String:
	var n := int(round(absf(v)))
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out + " €"
