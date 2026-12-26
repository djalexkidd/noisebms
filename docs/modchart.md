# Créer une modchart

Une **modchart** ajoute des effets visuels à une chart : le terrain tourne, zoome, se tord, les lanes changent de place… Le principe vient de NotITG, mais les fichiers ne sont pas compatibles.

C'est un script GDScript (`.gd`) posé à côté de la chart qu'il joue. Il ne change que l'**affichage** : les notes, les fenêtres de jugement, la jauge et les scores suivent les mêmes règles que d'habitude.

> [!WARNING]
> **Une modchart est un programme.** Elle peut tout faire sur votre ordinateur, comme lire ou supprimer des fichiers. Ne jouez que celles dont vous connaissez l'auteur, ou dont vous avez lu le code.

- [Jouer une modchart](#jouer-une-modchart)
- [Première modchart](#première-modchart)
- [L'en-tête](#len-tête)
- [Le temps](#le-temps)
- [Placer les mods](#placer-les-mods)
- [Easings](#easings)
- [Liste des mods](#liste-des-mods)
- [Créer un mod](#créer-un-mod)
- [Copies du terrain](#copies-du-terrain)
- [Dessiner un décor](#dessiner-un-décor)
- [Mise au point](#mise-au-point)
- [Limites](#limites)

## Jouer une modchart

1. Activez **OPTIONS → EXPERIMENTAL → ENABLE MODCHARTS** (désactivé par défaut).
2. Mettez le `.gd` dans le dossier de sa chart, dans `user://songs` (sous Linux : `~/.local/share/godot/app_userdata/noiseBMS/songs/`).
3. Dans le menu DOWNLOAD, choisissez **Refresh song list**.
4. La modchart apparaît dans la sélection comme une musique à part, dans la catégorie **MODCHART**.

À la première partie, le jeu demande votre accord avant d'exécuter le script. Il le redemande chaque fois que le fichier change.

Les modcharts ne sont disponibles ni en TRAINING ni en NETPLAY. Leurs scores sont séparés de ceux de la chart normale.

## Première modchart

Dans un dossier qui contient `ma_chart.bme`, créez `ma_modchart.gd` :

```gdscript
#CHART ma_chart.bme
#TITLE Ma musique [MODCHART]
extends Modchart

func build() -> void:
	# Le terrain va au milieu de l'écran pendant les 4 premiers beats
	easeMod(0, 4, inOutCubic, {"center": 1.0})

	# Un coup de zoom sur chaque beat, du beat 16 au beat 31
	for beat in range(16, 32):
		kickMod(beat, 0.8, outCubic, {"zoom": 0.1})

	# Un tour complet, puis l'angle est remis à zéro
	easeMod(32, 4, inOutCubic, {"rotationz": 360.0})
	setMod(36, {"rotationz": 0.0})
```

`build()` est appelée une seule fois, au chargement. Elle place tous les effets à l'avance : elle ne s'exécute pas pendant la partie.

L'indentation se fait avec des tabulations, comme dans tout le projet.

## L'en-tête

Le fichier commence par des commentaires, que la sélection lit **sans exécuter le script**. Ils doivent être avant la première ligne de code.

| Champ | Rôle |
|---|---|
| `#CHART fichier` | **Obligatoire.** La chart à jouer, dans le même dossier : `.qua`, BMS (`.bms`, `.bme`, `.bml`, `.bmson`) ou module (`.mod`, `.xm`). Un nom de fichier seul, sans chemin. |
| `#TITLE texte` | Titre affiché dans la sélection. Sans lui, c'est celui de la chart. |
| `#DIFFICULTY nom` | Pour un module seulement : `Normal`, `Hyper` ou `Another` (par défaut), en SINGLE PLAY. |
| `#WARNING texte` | Avertissement affiché avec la demande d'accord. Mettez-en un si la modchart clignote : les flashs peuvent déclencher des crises d'épilepsie. |

Un `.gd` sans `#CHART`, ou dont la chart n'existe pas, est ignoré.

## Le temps

Tout se place en **beats** (temps musicaux). Les décimales sont permises : `16.5` est un demi-temps après le beat 16.

**Le beat 0 est le début de la mesure `firstMeasure`** de la chart, 0 par défaut. Changez-la au début de `build()` si besoin :

- **BMS avec un offset** : la mesure 000 ne sert souvent qu'à caler la musique (c'est le cas avec l'éditeur de noiseBMS). Mettez `firstMeasure = 1`.
- **`.qua`** : le jeu ajoute des lignes de mesure dans les 2 secondes de silence avant la musique, donc la mesure 0 est souvent avant le premier temps. Affichez le beat à l'écran pour vérifier (voir [Mise au point](#mise-au-point)).
- **Module** : une mesure vaut 16 lignes de pattern, donc un beat vaut 4 lignes, quelle que soit la vitesse (`Fxx`).

```gdscript
func build() -> void:
	firstMeasure = 1
	setMod(m(17), {"center": 1.0})

# Premier beat d'une mesure, la première étant la 1 (musique à 4 temps)
func m(measure: float) -> float:
	return (measure - 1.0) * 4.0
```

Les beats suivent les changements de BPM. Un STOP ne les arrête pas.

Si le tempo de la chart ne suit pas la musique, **`at(secondes)`** donne le beat d'un moment du fichier audio. Réglez `firstMeasure` avant de l'appeler.

```gdscript
setMod(at(53.22), {"zoom": 2.0})
```

## Placer les mods

Un **mod** est un nom et une valeur. En général, `0.0` est l'état normal et `1.0` l'effet complet. On peut dépasser 1 ou passer en négatif. Les angles sont en degrés, les déplacements en pixels.

| Fonction | Effet |
|---|---|
| `setMod(beat, mods)` | Donne tout de suite ces valeurs. |
| `easeMod(beat, durée, easing, mods)` | Va jusqu'à ces valeurs, en partant de celles du moment. |
| `addMod(beat, durée, easing, mods)` | Ajoute ces quantités aux valeurs du moment. |
| `kickMod(beat, durée, easing, mods)` | Un coup : ajoute ces quantités d'un seul coup, puis elles s'effacent. |

`mods` est un dictionnaire, avec un ou plusieurs mods : `{"zoom": 1.5, "rotationz": 20.0}`.

À savoir :

- **Une valeur reste** jusqu'au prochain changement du même mod. Pensez à la remettre à zéro.
- **Un nouveau changement interrompt le précédent**, en partant de la valeur du moment.
- **Les `kickMod` s'ajoutent par-dessus** tout le reste, et entre eux. Un kick de zoom ne dérange donc pas un `easeMod` de zoom en cours.
- L'ordre d'écriture ne compte pas, sauf pour deux changements du même mod au même beat : le dernier écrit gagne.
- Une valeur ne dépend que du beat, jamais des images précédentes. Le résultat est le même à 60 ou à 240 images par seconde.

## Easings

La courbe d'un mouvement, à donner sans parenthèses :

| Famille | Easings |
|---|---|
| Constant | `linear` |
| Doux | `inQuad`, `outQuad`, `inOutQuad`, `inCubic`, `outCubic`, `inOutCubic`, `inOutSine` |
| Brusque | `inExpo`, `outExpo`, `inOutExpo` |
| Avec rebond | `outBack` (dépasse puis revient), `outElastic` (ressort), `outBounce` (balle) |

`in` démarre lentement, `out` finit lentement. Pour un `kickMod`, `outCubic` ou `outExpo` donnent un coup sec.

On peut écrire le sien : une fonction qui reçoit l'avancement de 0 à 1 et renvoie la position, 0 au départ et 1 à l'arrivée.

```gdscript
static func steps(p: float) -> float:
	return floorf(p * 4.0) / 4.0
```

## Liste des mods

Les valeurs au repos sont 0, sauf `zoom`, `zoomx`, `zoomy`, `zoomz` et `xmod`, qui sont à 1. Un nom inconnu est signalé par une erreur dans la console, et ignoré.

### Terrain entier

Le terrain tourne et zoome autour du centre des lanes. Il fait environ 370 px de large et 500 px de haut, sur un écran de 1280 × 720.

| Mod | Effet |
|---|---|
| `center` | Amène le terrain au milieu de l'écran. Sans effet en versus et en DOUBLE PLAY. |
| `movex`, `movey`, `movez` | Déplacement en px : droite, bas, vers le joueur. |
| `rotationx` | Incline le terrain. En positif, le haut s'éloigne (effet « autoroute »). |
| `rotationy` | Fait pivoter autour de l'axe vertical. |
| `rotationz` | Fait tourner à plat, dans le sens horaire. |
| `zoom` | Taille. 2 = deux fois plus grand. |
| `zoomx`, `zoomy`, `zoomz` | Taille sur un seul axe. `zoomz` ne se voit que si les lanes ont de la profondeur (`bumpy`…). |
| `skewx` | Penche les lanes. En positif, le haut va vers la droite. |
| `hide` | À 1, le terrain disparaît. |

### Place et sens des lanes

| Mod | Effet |
|---|---|
| `flip` | Inverse la gauche et la droite, scratch compris. À 0.5, toutes les lanes sont au même endroit. |
| `invert` | Échange les touches deux par deux (1-2, 3-4, 5-6). |
| `split` | Retourne la moitié droite du terrain : les notes montent. |
| `alternate` | Retourne une lane sur deux. |
| `cross` | Retourne les quatre lanes du milieu. |

### Mouvement des lanes

| Mod | Effet |
|---|---|
| `drunk` | Les lanes ondulent de gauche à droite. |
| `tipsy` | Les lanes montent et descendent chacune à leur tour. |
| `beat` | Secousse sur chaque beat, une fois de chaque côté. |
| `bumpy` | Vagues en profondeur. Se voit surtout avec une rotation. |

### Vitesse et aspect des notes

| Mod | Effet |
|---|---|
| `xmod` | Multiplie la vitesse de défilement. |
| `brake` | Les notes ralentissent en approchant. |
| `boost` | Les notes accélèrent en approchant. |
| `wave` | Les notes accélèrent et ralentissent par vagues. |
| `randomspeed` | Chaque note a sa vitesse, jusqu'à 2 fois plus rapide à 1. Sans effet sur les notes longues. |
| `hidden` | Les notes disparaissent avant la ligne de jugement. |
| `sudden` | Les notes n'apparaissent qu'au dernier moment. |
| `dizzy` | Les notes tournent sur elles-mêmes, et sont droites en arrivant. |
| `thick` | Épaissit les notes et les touches. |
| `white` | Blanchit les notes. |
| `trail` | Copies de chaque côté des notes et de la ligne de jugement, espacées de cette distance en **px**. |

### Écran

Ces effets ne s'appliquent qu'à tout l'écran, jamais à une seule copie du terrain.

| Mod | Effet |
|---|---|
| `nodeck` | Efface la platine, les touches, la jauge et le score. Le jugement reste. |
| `glitch` | Image déchirée en blocs. |
| `chroma` | Sépare le rouge et le bleu. |
| `tint` | Teinte violette. |
| `negative` | Couleurs inversées, à partir de 0.5 (tout ou rien). |

### Par lane

Ces mods acceptent un **numéro** après leur nom : `1` à `7` pour les touches, `8` pour le scratch. Sans numéro, ils touchent toutes les lanes. Les deux s'additionnent.

| Mod | Effet |
|---|---|
| `reverse` | Les notes vont dans l'autre sens, avec la ligne de jugement en haut. |
| `centered` | Ligne de jugement au milieu du terrain. |
| `tiny` | Notes et touches plus petites : deux fois à 1. En négatif, plus grandes. |
| `confusion` | Fait tourner les notes et les touches, en degrés. |
| `stealth` | Notes invisibles. |
| `dark` | Ligne de jugement et touches invisibles. |
| `nolanes` | Fond des lanes invisible. |

`movex`, `movey` et `movez` acceptent aussi un numéro, pour déplacer une seule lane. Sans numéro, ils déplacent le terrain.

```gdscript
# La 1re et la 7e touche échangent leurs places (une touche fait 40 px de large)
easeMod(16, 0.5, outBack, {"movex1": 240.0, "movex7": -240.0})
```

Les numéros sont ceux des lanes à l'écran. Avec RANDOM ou MIRROR, ce ne sont donc plus forcément les mêmes notes de la chart.

## Créer un mod

`defineMod(nom, effet)` ajoute un mod, à placer ensuite comme les autres. À définir **avant** de s'en servir.

`effet` reçoit la valeur du mod et un **point** d'une lane, qu'il déplace. Il est appelé tout le long de la lane : le fond, les notes et les notes longues se tordent ensemble.

```gdscript
func build() -> void:
	defineMod("serpent", func(value: float, p: ModPoint) -> void:
		p.x += value * 45.0 * sin(p.distance * 0.012 - p.beat * PI / 4.0))
	easeMod(32, 4, inOutSine, {"serpent": 1.0})
```

| Propriété | Contenu |
|---|---|
| `p.x`, `p.y`, `p.z` | Position en px depuis le centre du terrain, **à modifier** : droite, bas, vers le joueur. |
| `p.lane` | Lane : 0 à 6 pour les touches, 7 pour le scratch. |
| `p.place` | Place à l'écran depuis la gauche, de 0 à 7. |
| `p.distance` | Distance avant la ligne de jugement, en px. 0 sur la ligne. |
| `p.beat` | Beat en cours. |

- Attention, `p.lane` commence à 0 alors que les numéros des mods commencent à 1.
- Multipliez toujours par `value`, pour que le mod n'ait aucun effet à 0.
- Cette fonction est appelée des centaines de fois par image : gardez-la courte.
- Si l'effet ne concerne qu'une musique, c'est ici qu'il doit aller, pas dans le code du jeu.

## Copies du terrain

`addField(nom)` ajoute un terrain qui montre les mêmes notes. Il est caché au départ : mettez son mod `hide` à 0 pour l'afficher.

Un mod avec le **nom du terrain devant** (`b.rotationz`) ne touche que lui. Il s'ajoute au mod sans préfixe, qui touche tous les terrains. Le terrain joué s'appelle `a`.

```gdscript
func build() -> void:
	addField("b")
	setMod(32, {"b.hide": 0.0})
	# Les deux terrains s'écartent, et tournent ensemble
	easeMod(32, 4, outCubic, {"a.movex": -250.0, "b.movex": 250.0})
	easeMod(36, 4, inOutSine, {"rotationz": 15.0})
	setMod(64, {"b.hide": 1.0})
```

- Le terrain le plus proche (`movez`) est dessiné devant.
- Pour montrer une lane sur un terrain et les autres ailleurs, cachez-la avec `stealth`, `dark` et `nolanes` : `{"a.stealth1": 1.0, "a.dark1": 1.0, "a.nolanes1": 1.0}`, et l'inverse sur `b`.
- Chaque copie visible coûte autant à dessiner que le terrain. Deux copies suffisent souvent.

## Dessiner un décor

`stage` est un `Node2D` placé **derrière** les terrains, aux coordonnées de l'écran (1280 × 720). Ajoutez-y vos nœuds dans `build()`.

`update(beat)` est appelée à chaque image, pour les animer. La variable `time` y donne le temps de la musique en secondes, négatif avant son début.

```gdscript
func build() -> void:
	stage.add_child(Circle.new())

func update(beat: float) -> void:
	stage.get_child(0).beat = beat
	stage.get_child(0).queue_redraw()

class Circle extends Node2D:
	var beat: float = 0.0

	func _draw() -> void:
		var pulse: float = 1.0 - fposmod(beat, 1.0)
		draw_circle(Vector2(640, 360), 200.0 + 60.0 * pulse, Color(0.3, 0.1, 0.4))
```

- Les images de votre dossier ne sont pas importées par Godot : `load()` ne marche pas. Utilisez `Image.load_from_file()`, puis `ImageTexture.create_from_image()`. Le dossier est `Loader.file_path.get_base_dir()`.
- Calculez les positions à partir du beat plutôt que de les accumuler à chaque image.
- `value("zoom")` donne la valeur d'un mod à ce moment, pour animer le décor avec le terrain.
- Assombrissez le décor : les notes doivent rester devant.

## Mise au point

- **Lancez le jeu depuis un terminal** (ou l'éditeur Godot) : les erreurs du script et les noms de mods inconnus y sont écrits.
- **Pas besoin de relancer le jeu** : le script est relu à chaque partie. **Refresh song list** ne sert que si l'en-tête ou la chart change.
- **AUTO PLAY** permet de regarder sans jouer : dans le panneau OPTION SETTING, maintenez la 3e touche noire une seconde.
- **Pour trouver un beat**, affichez-le :

```gdscript
var label := Label.new()

func build() -> void:
	label.position = Vector2(20, 20)
	stage.add_child(label)

func update(beat: float) -> void:
	label.text = "%.2f" % beat
```

Quelques conseils :

- Suivez la musique : un effet simple sur le bon temps vaut mieux qu'un gros effet au hasard.
- Évitez de déplacer la ligne de jugement juste au moment d'une note difficile.
- Quand les notes sont denses, calmez les effets.
- Jouez-la pour de vrai. Une modchart lisible en AUTO PLAY ne l'est pas toujours les mains sur les touches.

### Exemple d'effet : les lanes qui s'inversent

```gdscript
# Une mesure sur deux, les notes viennent d'en bas
for k in range(8):
	easeMod(64 + k * 4, 1, inOutCubic, {"reverse": 1.0 if k % 2 == 0 else 0.0})
```

### Exemple d'effet : route en perspective

```gdscript
easeMod(96, 4, inOutCubic, {"rotationx": 45.0, "bumpy": 0.5})
easeMod(124, 4, inOutCubic, {"rotationx": 0.0, "bumpy": 0.0})
```

## Limites

- Pas de SUDDEN+, de LIFT ni de PACEMAKER pendant une modchart.
- En solo, l'autre côté est masqué pour laisser la place au terrain.
- En versus, `movex` peut faire sortir un terrain de l'écran.
- L'éclair du FULL COMBO reste à la place normale des lanes.
- Les notes sont créées deux fois plus tôt que d'habitude : avec un `xmod` ou un `zoom` très petit, elles peuvent apparaître au milieu des lanes.
- La fonction est expérimentale : l'API peut changer d'une version à l'autre. Les modcharts en ARCADE, en DOUBLE PLAY, sur un module, sur Android et dans la version web n'ont pas encore été testées.
