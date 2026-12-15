# Ligne Maginot – Le commandant de secteur (Godot 4.8, 3D)

Jeu pédagogique en 3D : vous êtes le commandant d'un secteur de la ligne Maginot en mai 1940.
Vous parcourez le terrain à pied, vous lisez le relief, puis vous fortifiez avant de subir dix vagues d'assaut.

## Campagne
Onze secteurs, chacun avec sa propre carte 3D et une notion indispensable : relief et angles morts, tirs croisés, appui mutuel, camouflage, munitions, énergie et vivres, observation (brume), génie (ponts, mines), contre-attaque, aviation et DCA, puis une synthèse. Trois itinéraires par carte (route, chemin, champ), épreuves aléatoires cumulées aux vagues 3, 6 et 9, étoiles à dépenser dans l'arsenal de modernisation. La progression est sauvegardée dans le navigateur.

Les niveaux sont décrits dans `scripts/niveaux.gd`, la progression dans `scripts/campagne.gd`.

## Boucle de jeu
1. **Reconnaissance** : marchez jusqu'aux fanions tricolores du secteur. Chaque point ajoute une fiche au carnet.
2. **Fortification** : choisissez un ouvrage (mitrailleuse, antichar 47, tourelle de 75, observatoire, barbelés, rails), faites-le glisser, pivotez, regardez les couleurs au sol, puis **Valider**.
   - vert : vu par une casemate ; or : tirs croisés ; rouge : angle mort (caché par le relief ou la forêt) ; bleu : observé (guide la tourelle).
3. **Assaut** : l'ennemi arrive par trois itinéraires. Les ouvrages ne tirent que sur ce qu'ils voient réellement.
4. **Bilan** : retour d'expérience (distance parcourue sans être vu, percées, ouvrages pris au contact, tourelle muette faute d'observation) et renforts.

## Contrôles
- Téléphone : pouce gauche = marcher, glisser à droite = regarder, pincer = zoomer, glisser l'ouvrage fantôme pour le déplacer.
- Ordinateur : ZQSD/WASD ou flèches, souris pour regarder, molette pour zoomer, 1/2/3 caméras, R pivoter, Entrée valider, Tab champs de tir.

## Lancer / exporter
- Ouvrir le dossier dans Godot 4.8 (rendu Compatibility, compatible mobile et web).
- Export web : `godot --headless --export-release "Web" build/web/index.html` (modèles d'export 4.8 requis, sans threads : aucun en-tête serveur spécial).

Tout le décor est généré par code (aucun asset externe).
