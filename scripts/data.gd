extends RefCounted
## Données du jeu : ouvrages, ennemis, vagues, fiches pédagogiques.

const CREDITS_DEPART := 110
const CREDITS_PAR_VAGUE := 45
const FUITES_MAX := 6

const OUVRAGES := {
	"mg": {
		"nom": "Casemate mitrailleuse", "court": "Mitrailleuse", "cout": 20,
		"portee": 150.0, "min": 12.0, "arc": 120.0, "hp": 260.0,
		"cadence": 0.15, "dmg_inf": 2.2, "dmg_char": 0.08,
		"desc": "Jumelage de mitrailleuses. Redoutable contre l'infanterie, impuissante contre les chars. Ne voit pas le pied de ses propres murs : elle a besoin d'une voisine qui la couvre.",
	},
	"ac": {
		"nom": "Casemate antichar", "court": "Antichar 47", "cout": 28,
		"portee": 190.0, "min": 12.0, "arc": 90.0, "hp": 300.0,
		"cadence": 2.2, "dmg_inf": 10.0, "dmg_char": 95.0,
		"desc": "Canon de 47 mm. Perce les blindés. Champ de tir étroit : orientez-le vers les axes praticables aux chars (route, col, pont).",
	},
	"art": {
		"nom": "Tourelle de 75", "court": "Tourelle 75", "cout": 40,
		"portee": 330.0, "min": 45.0, "arc": 360.0, "hp": 380.0,
		"cadence": 3.6, "dmg": 70.0, "aoe": 9.0,
		"desc": "Tourelle à éclipse, tir indirect. Elle frappe tout ce que voit un observatoire, même derrière une crête ou au fond d'un ravin.",
	},
	"obs": {
		"nom": "Cloche d'observation", "court": "Observatoire", "cout": 14,
		"portee": 340.0, "min": 0.0, "arc": 360.0, "hp": 160.0,
		"desc": "Guetteur sous cloche blindée. Ne tire pas, mais guide le tir de la tourelle de 75 sur tout ce qu'il voit.",
	},
	"dca": {
		"nom": "Canon antiaérien de 25 mm", "court": "DCA 25 mm", "cout": 24,
		"portee": 230.0, "min": 0.0, "arc": 360.0, "hp": 200.0,
		"cadence": 0.45, "dmg_air": 14.0,
		"desc": "Canon automatique Hotchkiss. Ne tire que sur les avions : il abat les Stukas ou les force à larguer trop tôt. Placez-le près des ouvrages à protéger.",
	},
	"depot": {
		"nom": "Dépôt de munitions", "court": "Dépôt", "cout": 15,
		"portee": 120.0, "hp": 200.0,
		"desc": "Ravitaille en munitions les ouvrages à moins de 120 m, pendant et entre les vagues.",
	},
	"centrale": {
		"nom": "Usine électrique", "court": "Usine élec.", "cout": 20,
		"portee": 170.0, "hp": 220.0,
		"desc": "Alimente en courant les tourelles, observatoires et DCA à moins de 170 m. Sans elle, ils restent muets.",
	},
	"caserne": {
		"nom": "Casernement", "court": "Caserne", "cout": 12,
		"portee": 170.0, "hp": 200.0,
		"desc": "Loge et nourrit la garnison des ouvrages à moins de 170 m. Une garnison épuisée tire deux fois moins vite.",
	},
	"mines": {
		"nom": "Champ de mines", "court": "Mines", "cout": 8,
		"rayon": 10.0, "hp": 0.0, "charges": 3,
		"desc": "Trois explosions pour les premiers ennemis qui passent. Idéal à la sortie d'un pont ou d'un gué.",
	},
	"barb": {
		"nom": "Réseau de barbelés", "court": "Barbelés", "cout": 6,
		"rayon": 10.0, "hp": 0.0,
		"desc": "Ralentit fortement l'infanterie, qui doit couper les fils. Ne sert à rien s'il n'est pas battu par le feu.",
	},
	"rails": {
		"nom": "Obstacle antichar", "court": "Rails antichar", "cout": 10,
		"rayon": 10.0, "hp": 0.0,
		"desc": "Rails plantés dans le sol. Les chars s'arrêtent le temps que le génie ouvre une brèche : une cible immobile pour vos canons.",
	},
}

const ORDRE_OUVRAGES := ["mg", "ac", "art", "obs", "dca", "depot", "centrale", "caserne", "mines", "barb", "rails"]

const ENNEMIS := {
	"inf": {"nom": "Section d'infanterie", "hp": 100.0, "vitesse": 3.3, "portee": 70.0,
		"dmg": 3.0, "prime": 1},
	"char": {"nom": "Char", "hp": 380.0, "vitesse": 4.6, "portee": 150.0,
		"dmg": 8.0, "prime": 4},
	"assaut": {"nom": "Groupe d'assaut", "hp": 85.0, "vitesse": 4.0, "portee": 40.0,
		"dmg": 3.0, "prime": 3},
	"genie": {"nom": "Pontonniers du génie", "hp": 70.0, "vitesse": 3.2, "portee": 50.0,
		"dmg": 1.0, "prime": 3},
	"avion": {"nom": "Stuka", "hp": 90.0, "vitesse": 42.0, "portee": 0.0,
		"dmg": 0.0, "prime": 5},
}

const ITINERAIRES := {
	"route": "la route du col",
	"chemin": "le chemin forestier",
	"thalweg": "le thalweg (ravin)",
}

## Chaque groupe : [type, itinéraire, nombre, délai de départ (s)]
const VAGUES := [
	{"nom": "Patrouille de reconnaissance",
		"brief": "Une patrouille ennemie remonte la route vers le col. Rien de plus pour l'instant.",
		"groupes": [["inf", "route", 3, 0.0]]},
	{"nom": "Infiltration",
		"brief": "L'ennemi a compris que la route est tenue. Il cherche à s'infiltrer à couvert : forêt et ravin.",
		"groupes": [["inf", "chemin", 3, 0.0], ["inf", "thalweg", 3, 6.0]]},
	{"nom": "Percée blindée",
		"brief": "Des chars appuient l'infanterie sur la route. Il faudra des canons antichars.",
		"groupes": [["char", "route", 2, 0.0], ["inf", "route", 2, 4.0], ["inf", "thalweg", 3, 10.0]]},
	{"nom": "Assaut général",
		"brief": "Tout le régiment attaque sur les trois axes à la fois. Tenez !",
		"groupes": [["char", "route", 3, 0.0], ["char", "chemin", 1, 12.0], ["inf", "chemin", 3, 4.0],
			["inf", "thalweg", 4, 8.0], ["inf", "route", 3, 16.0]]},
]

const FICHES := {
	"commandant": {"titre": "Votre mission",
		"texte": "Mai 1940. Vous commandez un secteur de la ligne Maginot. Avant de couler le béton, parcourez le terrain : un bon chef défend d'abord avec le relief, la forêt et l'eau. Approchez des fanions pour reconnaître les points clés."},
	"crete": {"titre": "Tenir la crête",
		"texte": "Depuis la crête, la vue porte loin vers le nord et les tirs plongent sur l'assaillant à découvert. Mais une arme posée trop en arrière de la crête ne voit pas la pente en contrebas : placez-la sur le rebord, face à la pente."},
	"col": {"titre": "Le col, point de passage obligé",
		"texte": "La route franchit la crête par ce col. Les véhicules et les chars y passeront forcément : c'est là qu'un canon antichar et un obstacle sont les plus rentables."},
	"thalweg": {"titre": "Le thalweg, angle mort",
		"texte": "Ce ravin remonte jusqu'à vos lignes. Depuis la crête, vos armes ne voient pas son fond : c'est un angle mort, où l'ennemi progresse à l'abri. Il faut le prendre de flanc, depuis ses bords, ou le faire battre par l'artillerie guidée par un observatoire."},
	"foret": {"titre": "La forêt, un couvert à double tranchant",
		"texte": "Les arbres arrêtent la vue : l'ennemi s'y infiltre sans être vu. Vos armes ne peuvent pas tirer à travers. Battez plutôt la lisière, à la sortie du bois, où il doit se découvrir."},
	"riviere": {"titre": "La rivière et le pont",
		"texte": "La rivière est un obstacle naturel : l'infanterie la passe à gué en ralentissant, les chars doivent prendre le pont. Un obstacle antichar à la sortie du pont coûte peu et immobilise les blindés."},
	"butte": {"titre": "La butte, poste d'observation",
		"texte": "Ce point haut domine tout le secteur, y compris le fond du thalweg et l'entrée de la forêt. Un observatoire placé ici permet à la tourelle de 75 de frapper ce qu'aucune casemate ne voit."},
	"village": {"titre": "Le village, ce que vous défendez",
		"texte": "Si l'ennemi atteint le village, le secteur est percé. Chaque groupe qui y parvient est une percée : trop de percées et le secteur tombe."},
	"jumelles": {"titre": "Observer avant d'agir",
		"texte": "Le bouton Jumelles vous place à hauteur d'homme, avec un fort grossissement. Regardez depuis l'endroit où vous voulez bâtir : ce que vous voyez, l'ouvrage le verra."},
	"champs": {"titre": "Lire les champs de tir",
		"texte": "Pendant le placement, le sol se colore : vert = vu par un ouvrage, or = vu par deux ouvrages ou plus (tirs croisés), rouge = dans la portée mais caché par le relief ou les arbres (angle mort). Faites disparaître le rouge sur les itinéraires ennemis."},
	"tirs_croises": {"titre": "Les tirs croisés",
		"texte": "Deux armes qui tirent sur la même zone depuis deux directions différentes ne laissent aucun abri : ce qui est caché à l'une est vu par l'autre. C'est le principe de la ligne Maginot : des casemates qui se flanquent mutuellement. Sous le feu, le fantassin se jette derrière un arbre, une haie ou un repli du terrain : cet abri le protège du tireur qui le vise, pas de celui qui le prend de flanc."},
	"appui": {"titre": "L'appui mutuel",
		"texte": "Une casemate ne peut pas tirer au pied de ses murs (moins de 12 m). Si l'ennemi l'atteint, il la détruit à la grenade et à l'explosif. Placez les ouvrages pour que chacun batte les abords de son voisin."},
	"camouflage": {"titre": "Le camouflage",
		"texte": "Un ouvrage camouflé (filets, terre, végétation) n'est repéré qu'à courte distance. L'ennemi tire alors moins tôt et moins juste : votre béton tient plus longtemps."},
	"observation": {"titre": "L'observation guide le feu",
		"texte": "La tourelle de 75 tire par-dessus le relief, mais seulement sur ce que quelqu'un voit. Sans observatoire bien placé, elle reste muette dès que l'ennemi est derrière une crête."},
	"obstacles": {"titre": "Les obstacles sous le feu",
		"texte": "Barbelés et rails ne tuent personne : ils retiennent l'ennemi. Un obstacle utile est toujours placé là où une arme le bat. Sinon le génie ennemi l'ouvre tranquillement."},
}

const FICHES_NIVEAUX := {
	"plaine": {"titre": "La plaine découverte",
		"texte": "Pas de relief pour cacher l'ennemi, mais pas de relief non plus pour vous protéger. L'infanterie progresse par bonds, de trou d'obus en trou d'obus. Une seule arme la cloue au sol ; deux armes qui se croisent la détruisent."},
	"bois_vues_courtes": {"titre": "Les vues courtes du bois",
		"texte": "En forêt, l'ennemi surgit à quelques dizaines de mètres. Une casemate isolée sera débordée. Disposez-les par paires, chacune voyant les abords de l'autre."},
	"colline_ennemie": {"titre": "La colline des observateurs",
		"texte": "Au nord, la colline domine votre plateau. Les observateurs ennemis y règlent le tir de leur artillerie. Tout ouvrage visible depuis cette colline et non camouflé sera bombardé."},
	"munitions": {"titre": "Les munitions",
		"texte": "Une casemate ne vit que de ce qu'on lui apporte. Placez un dépôt de munitions à moins de 120 m de vos armes : il les ravitaille pendant le combat. Sans lui, elles s'épuisent vague après vague."},
	"front_large": {"titre": "Un front trop large",
		"texte": "Vos ouvrages sont dispersés sur toute la largeur de la vallée. Pensez à la distance qui les sépare du ravitaillement : un dépôt bien placé en dessert plusieurs."},
	"energie": {"titre": "L'énergie",
		"texte": "Les tourelles à éclipse, les observatoires et la DCA fonctionnent à l'électricité. Une usine électrique alimente tout ce qui se trouve à moins de 170 m. Si elle est détruite, tout s'arrête."},
	"vivres": {"titre": "Les vivres et le casernement",
		"texte": "Les équipages vivent dans l'ouvrage pendant des semaines. Sans casernement ni cuisine à proximité, la garnison s'épuise : à partir de la 3e vague, elle tire deux fois moins vite."},
	"brume": {"titre": "La brume",
		"texte": "Dans la brume, une casemate ne voit qu'à 75 m. Au-delà, il faut un observatoire : il voit loin et guide le tir de toutes vos armes sur ce qu'il repère."},
	"genie": {"titre": "Le génie",
		"texte": "Le génie construit et détruit. Faites sauter les ponts avant l'assaut (bouton en bas de l'écran) et minez la sortie des gués. L'ennemi enverra ses pontonniers : tant qu'ils sont vivants, ils reconstruisent."},
	"mines": {"titre": "Les champs de mines",
		"texte": "Un champ de mines frappe les premiers ennemis qui passent, puis s'épuise. Placé à la sortie d'un gué ou d'un pont, il frappe au moment où l'ennemi est le plus lent."},
	"contre_attaque": {"titre": "La contre-attaque",
		"texte": "Une défense purement statique finit toujours par être percée. Gardez une réserve mobile : une fois par vague, le bouton Contre-attaque envoie vos chars B1 bis là où vous touchez le sol."},
	"trouee": {"titre": "La trouée",
		"texte": "Ici le terrain n'offre ni rivière ni crête solide. Vos ouvrages ralentiront l'ennemi, mais c'est la contre-attaque qui le rejettera."},
	"dca": {"titre": "L'aviation et la DCA",
		"texte": "En 1940, les bombardiers en piqué ont brisé bien des défenses. La DCA les abat ou les force à larguer trop tôt. Un canon de 25 mm couvre 230 m autour de lui."},
	"synthese": {"titre": "La synthèse",
		"texte": "Lisez le terrain, croisez vos feux, faites-vous couvrir mutuellement, camouflez, ravitaillez, observez, minez, gardez une réserve et protégez le ciel. Chaque erreur se paiera."},
	"feu_croise_regle": {"titre": "Règle de ce secteur : tirs croisés",
		"texte": "Un ennemi pris sous le feu d'une seule direction se jette dans un trou d'obus : il est cloué au sol, ralentit, mais garde un tiers de ses forces. Plusieurs armes alignées côte à côte ne changent rien. Pris par deux feux qui se croisent à au moins 50°, il n'a plus d'abri et tombe. Sur la carte, seul le sol doré marque de vrais tirs croisés."},
}

## Points de reconnaissance : clé de fiche, position (x, z)
const POIS := [
	["crete", Vector2(-55, 30)],
	["col", Vector2(10, 18)],
	["thalweg", Vector2(92, 20)],
	["foret", Vector2(-95, -40)],
	["riviere", Vector2(26, -48)],
	["butte", Vector2(-150, 95)],
	["village", Vector2(22, 132)],
]


static func fiche(key: String) -> Dictionary:
	if FICHES.has(key):
		return FICHES[key]
	return FICHES_NIVEAUX.get(key, {"titre": key, "texte": ""})
