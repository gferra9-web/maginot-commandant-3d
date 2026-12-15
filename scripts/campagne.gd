extends Node
## Progression de la campagne, sauvegardée dans le navigateur (user://).

const N = preload("res://scripts/niveaux.gd")
const SAVE := "user://campagne.cfg"

var niveau := 0            # secteur en cours
var etoiles: Array = []    # étoiles obtenues par secteur (0 à 3)
var points := 0            # points de modernisation disponibles
var arsenal: Array = []    # améliorations achetées
var carnet: Array = []     # fiches découvertes
var lancer_direct := false # relancer directement un secteur après rechargement


func _ready() -> void:
	etoiles.resize(N.NIVEAUX.size())
	etoiles.fill(0)
	charger()


func debloque(i: int) -> bool:
	return i == 0 or etoiles[i - 1] > 0


func a(item: String) -> bool:
	return arsenal.has(item)


func gagner(i: int, nb: int) -> void:
	if nb > etoiles[i]:
		points += nb - etoiles[i]
		etoiles[i] = nb
	sauver()


func acheter(item: String) -> bool:
	var c: int = N.ARSENAL[item]["cout"]
	if arsenal.has(item) or points < c:
		return false
	points -= c
	arsenal.append(item)
	sauver()
	return true


func noter_fiche(key: String) -> void:
	if not carnet.has(key):
		carnet.append(key)
		sauver()


func sauver() -> void:
	var cf := ConfigFile.new()
	cf.set_value("c", "etoiles", etoiles)
	cf.set_value("c", "points", points)
	cf.set_value("c", "arsenal", arsenal)
	cf.set_value("c", "carnet", carnet)
	cf.save(SAVE)


func charger() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE) != OK:
		return
	var e: Array = cf.get_value("c", "etoiles", etoiles)
	for k in min(e.size(), etoiles.size()):
		etoiles[k] = int(e[k])
	points = int(cf.get_value("c", "points", 0))
	arsenal = cf.get_value("c", "arsenal", [])
	carnet = cf.get_value("c", "carnet", [])


func reinitialiser() -> void:
	etoiles.fill(0)
	points = 0
	arsenal = []
	carnet = []
	sauver()
