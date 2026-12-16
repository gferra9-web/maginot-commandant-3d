extends RefCounted
## Campagne : 11 secteurs, une notion indispensable par secteur.
## Coordonnées : l'ennemi vient du nord (z négatif), le village est au sud.

const NB_VAGUES := 10

## Règles spéciales possibles :
## feu_croise, assaut, artillerie, munitions, energie, brouillard, genie, contre_attaque, aviation
const NIVEAUX := [
	{
		"nom": "La crête", "notion": "Relief et angles morts", "fiche": "crete",
		"intro": "Un secteur vallonné : une crête, un col, une rivière, une forêt et un ravin qui remonte jusqu'à vos lignes. Apprenez à lire le relief : ce que le terrain cache, vos armes ne le voient pas.",
		"regles": [], "ouvrages": ["mg", "ac", "barb", "rails"], "credits": 100, "chars_des": 5,
		"terrain": {
			"seed": 1940, "base": 10.0, "noise": 5.0,
			"ridges": [{"z": 36.0, "h": 21.0, "w": 40.0, "col_x": 0.0, "col_w": 36.0, "col": 0.62}],
			"hills": [[-150, 95, 30, 15], [60, -175, 45, 10]],
			"river": {"z": -66.0, "a1": 13.0, "f1": 0.021, "a2": 6.0, "f2": 0.05, "w": 7.0, "deep": false},
			"ravines": [{"x": 112.0, "amp": 9.0, "f": 0.035, "z0": -100.0, "z1": 150.0, "depth": 15.0, "w": 13.0}],
			"forests": [[-125, -8, 82, 42], [172, 10, 34, 58], [-40, -178, 46, 26]],
			"village": Vector2(0, 150), "front": -60.0,
			"routes": {
				"route": [[-12, -250], [2, -180], [10, -115], [9, -40], [2, 15], [0, 60], [6, 105], [0, 148]],
				"chemin": [[-205, -250], [-172, -165], [-138, -95], [-124, -40], [-112, 10], [-84, 62], [-46, 112], [-8, 150]],
				"champ": [[172, -250], [150, -165], [122, -100], "ravin", [80, 132], [10, 152]],
			},
			"labels": {"route": "la route du col", "chemin": "le chemin forestier", "champ": "le thalweg (ravin)"},
			"ponts": ["route"],
		},
		"pois": [["crete", Vector2(-55, 30)], ["col", Vector2(10, 18)], ["thalweg", Vector2(92, 20)],
			["foret", Vector2(-95, -40)], ["riviere", Vector2(26, -48)], ["village", Vector2(22, 132)]],
		"start": Vector2(-10, 95),
	},
	{
		"nom": "La plaine de la Sarre", "notion": "Tirs croisés", "fiche": "tirs_croises",
		"intro": "Une plaine nue entre deux bois. Les fantassins ennemis s'abritent dans les trous d'obus : le feu venu d'une seule direction, même de dix casemates alignées, ne fait que les clouer au sol. Ils rampent et finissent par passer. Il faut les prendre sous deux feux qui se croisent : placez vos armes de part et d'autre de chaque axe",
		"regles": ["feu_croise"], "ouvrages": ["mg", "ac", "barb", "rails"], "credits": 120, "chars_des": 3,
		"terrain": {
			"seed": 1941, "base": 10.0, "noise": 2.5,
			"ridges": [{"z": 70.0, "h": 8.0, "w": 50.0, "col_x": 0.0, "col_w": 30.0, "col": 0.3}],
			"hills": [[-170, 120, 40, 10], [170, 120, 40, 10]],
			"river": {},
			"ravines": [],
			"forests": [[-160, -70, 55, 95], [160, -70, 55, 95], [0, -200, 60, 22]],
			"village": Vector2(0, 155), "front": -120.0,
			"routes": {
				"route": [[0, -250], [4, -150], [0, -60], [-3, 30], [0, 100], [0, 152]],
				"chemin": [[-110, -250], [-95, -150], [-80, -60], [-55, 30], [-25, 110], [-6, 152]],
				"champ": [[110, -250], [95, -150], [75, -60], [50, 30], [22, 110], [6, 152]],
			},
			"labels": {"route": "la route centrale", "chemin": "la lisière ouest", "champ": "les champs à l'est"},
			"ponts": [],
		},
		"pois": [["plaine", Vector2(0, -20)], ["tirs_croises", Vector2(-50, 40)], ["village", Vector2(20, 135)]],
		"start": Vector2(0, 110),
	},
	{
		"nom": "Les bois de Saint-Avold", "notion": "L'appui mutuel", "fiche": "appui",
		"intro": "Une région boisée aux vues courtes. Des groupes d'assaut (pionniers, lance-flammes) foncent sur vos casemates pour les faire sauter au contact. Une casemate ne voit pas le pied de ses murs : seule une voisine peut la dégager.",
		"regles": ["assaut"], "ouvrages": ["mg", "ac", "barb", "rails"], "credits": 130, "chars_des": 4,
		"terrain": {
			"seed": 1942, "base": 10.0, "noise": 6.0,
			"ridges": [{"z": 40.0, "h": 10.0, "w": 35.0, "col_x": -20.0, "col_w": 40.0, "col": 0.5}],
			"hills": [[120, 80, 35, 12]],
			"river": {},
			"ravines": [],
			"forests": [[-110, -90, 100, 60], [120, -70, 80, 75], [0, -185, 80, 35], [-150, 70, 50, 40]],
			"village": Vector2(10, 155), "front": -110.0,
			"routes": {
				"route": [[-20, -250], [-10, -150], [-20, -60], [-20, 30], [0, 100], [10, 152]],
				"chemin": [[-180, -250], [-150, -150], [-95, -60], [-70, 20], [-30, 100], [4, 152]],
				"champ": [[150, -250], [120, -150], [40, -100], [40, -20], [30, 80], [16, 152]],
			},
			"labels": {"route": "la route du col", "chemin": "le chemin des bois", "champ": "la clairière est"},
			"ponts": [],
		},
		"pois": [["appui", Vector2(-20, 20)], ["bois_vues_courtes", Vector2(-60, -30)], ["village", Vector2(30, 135)]],
		"start": Vector2(10, 115),
	},
	{
		"nom": "Le plateau de Rohrbach", "notion": "Le camouflage", "fiche": "camouflage",
		"intro": "Un plateau découvert, dominé au nord par une colline où l'ennemi a posté ses observateurs. Son artillerie frappe tout ouvrage repéré. Camouflez vos ouvrages et profitez des bois : ce qui n'est pas vu n'est pas bombardé.",
		"regles": ["artillerie", "assaut"], "ouvrages": ["mg", "ac", "barb", "rails"], "credits": 140, "chars_des": 3,
		"obs_ennemi": Vector3(0, 0, -200),
		"terrain": {
			"seed": 1943, "base": 12.0, "noise": 4.0,
			"ridges": [{"z": 20.0, "h": 12.0, "w": 60.0, "col_x": 60.0, "col_w": 30.0, "col": 0.4}],
			"hills": [[0, -205, 60, 32], [-160, 90, 35, 8]],
			"river": {},
			"ravines": [{"x": -70.0, "amp": 12.0, "f": 0.03, "z0": -160.0, "z1": 60.0, "depth": 9.0, "w": 12.0}],
			"forests": [[-140, -10, 50, 40], [130, 30, 45, 35], [30, 90, 30, 25], [-60, 100, 30, 20]],
			"village": Vector2(0, 160), "front": -100.0,
			"routes": {
				"route": [[60, -250], [80, -170], [60, -80], [60, 20], [30, 100], [4, 158]],
				"chemin": [[-180, -250], [-150, -140], [-140, -40], [-100, 50], [-40, 120], [-6, 158]],
				"champ": [[-100, -250], [-85, -170], "ravin", [-30, 110], [0, 158]],
			},
			"labels": {"route": "la route de l'est", "chemin": "le chemin forestier", "champ": "le ravin"},
			"ponts": [],
		},
		"pois": [["camouflage", Vector2(-120, 10)], ["colline_ennemie", Vector2(0, -60)], ["village", Vector2(20, 140)]],
		"start": Vector2(0, 120),
	},
	{
		"nom": "La vallée de la Blies", "notion": "Logistique : les munitions", "fiche": "munitions",
		"intro": "Une longue vallée à tenir sur un large front. Une mitrailleuse vide sa réserve en quelques rafales : sans dépôt de munitions à portée (120 m), vos ouvrages se taisent au pire moment.",
		"regles": ["munitions"], "ouvrages": ["mg", "ac", "depot", "barb", "rails"], "credits": 150, "chars_des": 3,
		"terrain": {
			"seed": 1944, "base": 10.0, "noise": 5.0,
			"ridges": [{"z": 50.0, "h": 14.0, "w": 45.0, "col_x": 100.0, "col_w": 35.0, "col": 0.55}],
			"hills": [[-180, 60, 40, 10]],
			"river": {"z": -40.0, "a1": 10.0, "f1": 0.018, "a2": 5.0, "f2": 0.04, "w": 8.0, "deep": false},
			"ravines": [],
			"forests": [[-170, -120, 50, 60], [0, -170, 60, 40], [170, -20, 40, 50]],
			"village": Vector2(0, 160), "front": -30.0,
			"routes": {
				"route": [[100, -250], [110, -150], [100, -40], [100, 50], [40, 120], [6, 158]],
				"chemin": [[-150, -250], [-140, -150], [-150, -40], [-110, 60], [-40, 130], [-6, 158]],
				"champ": [[0, -250], [20, -120], [0, -40], [-10, 60], [0, 158]],
			},
			"labels": {"route": "la route du col est", "chemin": "le chemin ouest", "champ": "les prés du centre"},
			"ponts": ["route", "chemin"],
		},
		"pois": [["munitions", Vector2(0, 80)], ["front_large", Vector2(100, 30)], ["village", Vector2(20, 140)]],
		"start": Vector2(0, 120),
	},
	{
		"nom": "Le Hochwald", "notion": "Logistique : énergie et vivres", "fiche": "energie",
		"intro": "Un grand ouvrage sur un massif boisé. Les tourelles et les observatoires sont électriques : sans usine électrique à moins de 170 m, ils restent muets. Et une garnison sans casernement ni vivres tire deux fois moins vite à partir de la 3e vague.",
		"regles": ["energie", "munitions"], "ouvrages": ["mg", "ac", "art", "obs", "depot", "centrale", "caserne", "barb", "rails"], "credits": 190, "chars_des": 3,
		"terrain": {
			"seed": 1945, "base": 10.0, "noise": 5.0,
			"ridges": [{"z": 40.0, "h": 26.0, "w": 45.0, "col_x": -90.0, "col_w": 30.0, "col": 0.55}],
			"hills": [[60, 50, 60, 12]],
			"river": {"z": -90.0, "a1": 10.0, "f1": 0.02, "a2": 4.0, "f2": 0.05, "w": 7.0, "deep": false},
			"ravines": [{"x": 150.0, "amp": 8.0, "f": 0.03, "z0": -120.0, "z1": 120.0, "depth": 12.0, "w": 12.0}],
			"forests": [[30, 60, 90, 40], [-170, -40, 50, 60], [100, -160, 70, 30]],
			"village": Vector2(-20, 160), "front": -80.0,
			"routes": {
				"route": [[-110, -250], [-100, -150], [-95, -80], [-90, 40], [-60, 120], [-24, 158]],
				"chemin": [[40, -250], [20, -150], [10, -80], [-20, 40], [-20, 158]],
				"champ": [[190, -250], [170, -150], "ravin", [100, 140], [-16, 160]],
			},
			"labels": {"route": "la route du col ouest", "chemin": "le chemin du massif", "champ": "le ravin est"},
			"ponts": ["route"],
		},
		"pois": [["energie", Vector2(0, 100)], ["vivres", Vector2(-40, 120)], ["village", Vector2(0, 140)]],
		"start": Vector2(-20, 120),
	},
	{
		"nom": "Les brumes de la Moselle", "notion": "L'observation", "fiche": "observation",
		"intro": "La brume noie la vallée : au-delà de 75 m, vos casemates tirent à l'aveugle. Seuls les observatoires, avec leurs projecteurs et leurs optiques, voient loin et guident le feu des armes et de la tourelle.",
		"regles": ["brouillard", "energie"], "ouvrages": ["mg", "ac", "art", "obs", "centrale", "caserne", "barb", "rails"], "credits": 200, "chars_des": 3,
		"terrain": {
			"seed": 1946, "base": 10.0, "noise": 5.0,
			"ridges": [{"z": 45.0, "h": 15.0, "w": 40.0, "col_x": 20.0, "col_w": 40.0, "col": 0.5}],
			"hills": [[-140, 90, 35, 20], [140, 70, 30, 14]],
			"river": {"z": -30.0, "a1": 15.0, "f1": 0.02, "a2": 6.0, "f2": 0.05, "w": 8.0, "deep": false},
			"ravines": [],
			"forests": [[-120, -110, 70, 40], [120, -120, 60, 50]],
			"village": Vector2(10, 160), "front": -20.0,
			"routes": {
				"route": [[20, -250], [30, -150], [20, -30], [20, 50], [10, 158]],
				"chemin": [[-170, -250], [-140, -150], [-80, -40], [-60, 60], [-10, 140], [4, 158]],
				"champ": [[170, -250], [150, -150], [90, -40], [80, 60], [30, 140], [16, 158]],
			},
			"labels": {"route": "la route de la vallée", "chemin": "le chemin ouest", "champ": "les prairies est"},
			"ponts": ["route"],
		},
		"pois": [["observation", Vector2(-140, 90)], ["brume", Vector2(20, 0)], ["village", Vector2(30, 140)]],
		"start": Vector2(10, 120),
	},
	{
		"nom": "Le Rhin", "notion": "Le génie", "fiche": "genie",
		"intro": "Le Rhin barre le front. Les chars ne peuvent passer que sur les ponts. Faites-les sauter et minez les berges : l'ennemi devra amener ses pontonniers du génie pour reconstruire. Abattez-les avant qu'ils n'aient fini.",
		"regles": ["genie"], "ouvrages": ["mg", "ac", "art", "obs", "mines", "barb", "rails"], "credits": 190, "chars_des": 2,
		"terrain": {
			"seed": 1947, "base": 11.0, "noise": 3.5,
			"ridges": [{"z": 60.0, "h": 10.0, "w": 40.0, "col_x": 0.0, "col_w": 40.0, "col": 0.3}],
			"hills": [[-170, 110, 40, 10]],
			"river": {"z": -50.0, "a1": 8.0, "f1": 0.015, "a2": 3.0, "f2": 0.04, "w": 16.0, "deep": true},
			"ravines": [],
			"forests": [[-150, -150, 70, 40], [150, -160, 70, 40], [-130, 60, 40, 30], [140, 50, 35, 30]],
			"village": Vector2(0, 160), "front": -25.0,
			"routes": {
				"route": [[-80, -250], [-70, -150], [-60, -50], [-50, 50], [-10, 158]],
				"chemin": [[90, -250], [80, -150], [70, -50], [50, 50], [10, 158]],
				"champ": [[0, -250], [5, -150], [0, -50], [0, 60], [0, 158]],
			},
			"labels": {"route": "le pont ouest", "chemin": "le pont est", "champ": "le gué du centre"},
			"ponts": ["route", "chemin"],
		},
		"pois": [["genie", Vector2(-60, -15)], ["mines", Vector2(0, -10)], ["village", Vector2(20, 140)]],
		"start": Vector2(0, 120),
	},
	{
		"nom": "La trouée", "notion": "La contre-attaque", "fiche": "contre_attaque",
		"intro": "Un front trop large pour être tenu partout. L'ennemi percera quelque part : gardez une réserve. Une fois par vague, lancez la contre-attaque de vos chars B1 bis sur l'ennemi qui s'est infiltré.",
		"regles": ["contre_attaque", "assaut"], "ouvrages": ["mg", "ac", "art", "obs", "mines", "barb", "rails"], "credits": 170, "chars_des": 2,
		"terrain": {
			"seed": 1948, "base": 10.0, "noise": 4.0,
			"ridges": [{"z": 30.0, "h": 9.0, "w": 50.0, "col_x": -60.0, "col_w": 60.0, "col": 0.6}],
			"hills": [[100, 100, 50, 10]],
			"river": {},
			"ravines": [{"x": 60.0, "amp": 15.0, "f": 0.025, "z0": -150.0, "z1": 120.0, "depth": 8.0, "w": 14.0}],
			"forests": [[-170, -60, 45, 70], [170, -120, 45, 60], [-20, -150, 40, 25]],
			"village": Vector2(0, 165), "front": -100.0,
			"routes": {
				"route": [[-60, -250], [-70, -150], [-60, -40], [-60, 40], [-20, 120], [-4, 162]],
				"chemin": [[-200, -250], [-170, -150], [-120, -30], [-80, 80], [-10, 160]],
				"champ": [[80, -250], [70, -170], "ravin", [30, 140], [4, 164]],
			},
			"labels": {"route": "la grand-route", "chemin": "le chemin ouest", "champ": "le vallon est"},
			"ponts": [],
		},
		"pois": [["contre_attaque", Vector2(0, 110)], ["trouee", Vector2(-60, 0)], ["village", Vector2(20, 145)]],
		"start": Vector2(0, 125),
	},
	{
		"nom": "Le ciel de Longwy", "notion": "Aviation et DCA", "fiche": "dca",
		"intro": "Les Stukas plongent sur vos ouvrages et les écrasent sous leurs bombes. Seule la DCA les abat ou les force à larguer trop tôt. Placez vos canons de 25 mm pour couvrir vos casemates.",
		"regles": ["aviation", "contre_attaque"], "ouvrages": ["mg", "ac", "art", "obs", "dca", "barb", "rails", "mines"], "credits": 200, "chars_des": 2,
		"terrain": {
			"seed": 1949, "base": 10.0, "noise": 5.0,
			"ridges": [{"z": 30.0, "h": 18.0, "w": 40.0, "col_x": 40.0, "col_w": 35.0, "col": 0.6}],
			"hills": [[-150, 90, 35, 14]],
			"river": {"z": -80.0, "a1": 12.0, "f1": 0.02, "a2": 5.0, "f2": 0.05, "w": 7.0, "deep": false},
			"ravines": [],
			"forests": [[-140, -30, 60, 40], [150, -40, 50, 50], [0, -180, 60, 30]],
			"village": Vector2(0, 160), "front": -70.0,
			"routes": {
				"route": [[40, -250], [50, -150], [45, -60], [40, 30], [20, 110], [4, 158]],
				"chemin": [[-170, -250], [-150, -140], [-110, -40], [-80, 60], [-30, 130], [-6, 158]],
				"champ": [[180, -250], [160, -150], [120, -40], [100, 60], [40, 130], [8, 160]],
			},
			"labels": {"route": "la route du col", "chemin": "le chemin forestier", "champ": "les champs est"},
			"ponts": ["route"],
		},
		"pois": [["dca", Vector2(0, 80)], ["crete", Vector2(-20, 30)], ["village", Vector2(20, 140)]],
		"start": Vector2(0, 120),
	},
	{
		"nom": "La dernière ligne", "notion": "Synthèse : tout ensemble", "fiche": "synthese",
		"intro": "La bataille décisive. Relief, tirs croisés, appui mutuel, camouflage, logistique, observation, génie, réserve et DCA : toutes vos leçons sont nécessaires à la fois.",
		"regles": ["feu_croise", "assaut", "artillerie", "munitions", "energie", "genie", "contre_attaque", "aviation"],
		"ouvrages": ["mg", "ac", "art", "obs", "dca", "depot", "centrale", "caserne", "mines", "barb", "rails"], "credits": 260, "chars_des": 1,
		"obs_ennemi": Vector3(-60, 0, -195),
		"terrain": {
			"seed": 1950, "base": 10.0, "noise": 5.0,
			"ridges": [{"z": 40.0, "h": 20.0, "w": 40.0, "col_x": 10.0, "col_w": 36.0, "col": 0.6}],
			"hills": [[-60, -200, 50, 26], [-160, 100, 30, 14]],
			"river": {"z": -70.0, "a1": 10.0, "f1": 0.02, "a2": 5.0, "f2": 0.05, "w": 14.0, "deep": true},
			"ravines": [{"x": 120.0, "amp": 9.0, "f": 0.035, "z0": -50.0, "z1": 150.0, "depth": 14.0, "w": 13.0}],
			"forests": [[-140, -10, 70, 40], [170, -150, 40, 50], [40, -160, 50, 25]],
			"village": Vector2(0, 160), "front": -50.0,
			"routes": {
				"route": [[0, -250], [10, -150], [10, -70], [10, 40], [5, 158]],
				"chemin": [[-180, -250], [-150, -150], [-120, -70], [-100, 20], [-50, 110], [-6, 158]],
				"champ": [[160, -250], [140, -150], [125, -70], "ravin", [60, 150], [8, 160]],
			},
			"labels": {"route": "la route du col", "chemin": "le chemin forestier", "champ": "le thalweg"},
			"ponts": ["route", "chemin"],
		},
		"pois": [["synthese", Vector2(0, 100)], ["crete", Vector2(-30, 40)], ["village", Vector2(20, 140)]],
		"start": Vector2(0, 120),
	},
]

## Épreuves aléatoires : tirées aux vagues 3, 6 et 9, elles se cumulent jusqu'à la fin du secteur.
const EPREUVES := {
	"pluie": {"nom": "Pluie battante", "texte": "Le terrain détrempé ralentit l'ennemi (-15 %), mais vos tirs portent moins loin (-15 %)."},
	"nuit": {"nom": "Attaque de nuit", "texte": "Portée de tir -35 %, sauf sur ce qu'éclairent vos observatoires."},
	"penurie": {"nom": "Pénurie", "texte": "Les renforts entre les vagues sont réduits de moitié."},
	"renforts": {"nom": "Renforts ennemis", "texte": "L'ennemi engage 30 % de troupes en plus."},
	"elite": {"nom": "Troupes d'élite", "texte": "Les ennemis résistent 25 % de mieux."},
	"sabotage": {"nom": "Sabotage", "texte": "Un ouvrage au hasard perd la moitié de son intégrité à chaque vague."},
	"bombardement": {"nom": "Bombardement préparatoire", "texte": "Avant chaque vague, des obus tombent au hasard sur vos lignes."},
}

## Arsenal de modernisation : achats définitifs avec les étoiles gagnées.
const ARSENAL := {
	"beton": {"nom": "Béton spécial", "texte": "+25 % d'intégrité pour tous les ouvrages.", "cout": 2},
	"reibel": {"nom": "Mitrailleuses jumelées Reibel", "texte": "+25 % de dégâts des mitrailleuses.", "cout": 2},
	"canon47": {"nom": "Canon de 47 modèle 1937", "texte": "+25 % de dégâts des canons antichars.", "cout": 2},
	"periscope": {"nom": "Périscopes et goniomètres", "texte": "+15 % de portée pour toutes les armes.", "cout": 3},
	"eclipse": {"nom": "Tourelle à éclipse rapide", "texte": "La tourelle de 75 tire 25 % plus vite.", "cout": 2},
	"filets": {"nom": "Filets de camouflage", "texte": "Le camouflage ne coûte plus rien.", "cout": 2},
	"intendance": {"nom": "Intendance", "texte": "+10 crédits de renforts à chaque vague.", "cout": 2},
	"budget": {"nom": "Budget du secteur", "texte": "+25 crédits au début de chaque secteur.", "cout": 2},
	"dca_rapide": {"nom": "Canon de 25 mm modernisé", "texte": "+30 % de cadence pour la DCA.", "cout": 2},
}


## Génère la composition d'une vague : [type, itinéraire, nombre, délai].
static func vague(niveau: int, w: int, regles: Array, chars_des: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = niveau * 1000 + w * 17 + 5
	var routes := ["route", "chemin", "champ"]
	var g: Array = []
	var n_inf := 2 + w + int(niveau / 3)
	var t := 0.0
	for k in n_inf:
		var r: String = routes[(k + w) % 3] if w > 0 else "route"
		g.append(["inf", r, 1, t])
		t += rng.randf_range(3.0, 6.0)
	if w >= chars_des - 1:
		var n_char := 1 + int(max(0, w - chars_des + 1) / 2)
		for k in n_char:
			g.append(["char", "route" if k % 3 != 2 else "chemin", 1, 6.0 + k * 9.0])
	if regles.has("assaut") and w >= 1:
		for k in 1 + int(w / 3):
			g.append(["assaut", routes[(k + 1) % 3], 1, 10.0 + k * 8.0])
	if regles.has("genie"):
		for k in 1 + int(w / 4):
			g.append(["genie", "route" if k % 2 == 0 else "chemin", 1, 2.0 + k * 10.0])
	if regles.has("aviation") and w >= 1:
		for k in 1 + int(w / 3):
			g.append(["avion", "route", 1, 8.0 + k * 14.0])
	return g
