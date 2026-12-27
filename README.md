<p align="center">
  <img width="128" height="128" src="icon.png">
</p>

![](https://img.shields.io/github/license/djalexkidd/trackermania) <img alt="Godot Engine" src="https://img.shields.io/badge/GODOT-%232050FF.svg?style=flat&logo=godot-engine"/> <img alt="Windows 10" src="https://img.shields.io/badge/Windows-0078D6?style=flat&logo=windows&logoColor=white" /> <img alt="Linux" src="https://img.shields.io/badge/Linux-FCC624?style=flat&logo=linux&logoColor=black"> <img alt="Android" src="https://img.shields.io/badge/Android-3DDC84?style=flat&logo=android&logoColor=white" /> <img alt="HTML5" src="https://img.shields.io/badge/html5-%23E34F26.svg?style=flat&logo=html5&logoColor=white"/>

# noiseBMS

## Présentation
noiseBMS est un jeu de rythme libre inspiré par IIDX. Ce projet utilise le moteur de jeu Godot Engine 4.

Le jeu est en cours de développement.

## Jouer au jeu
[Jouer sur navigateur](https://djalexkidd.github.io/noisebms)

[Télécharger le jeu](https://github.com/djalexkidd/noisebms/releases)

## Fonctionnalités
- [x] Gameplay de base
- [x] Mutateurs de jeu et options d'assistance (HI-SPEED, RANDOM, AUTO-SCRATCH...)
- [x] Sauvegarde des scores
- [x] Multijoueur local (avec le mode BATTLE)
- [x] DOUBLE PLAY (14 touches sur les deux platines) pour les modules Amiga et les BMS
- [x] Multijoueur en ligne
- [ ] Classements en ligne
- [x] Éditeur de niveaux
- [ ] Téléchargement de contenu crée par la communauté
- [x] Lecture directe des beatmaps Quaver (.qua)
- [x] Lecture directe des BMS (.bms, .bme, .bml) et bmson avec keysounds (SP 5 et 7 touches, DP)
- [x] Vidéos (FMV) entre les terrains
- [x] Modules Amiga jouables directement avec keysounds

## Bibliothèque musicale
La sélection conserve les métadonnées des beatmaps Quaver, des BMS et des modules Amiga dans `user://song_catalog.json`. Une analyse est lancée automatiquement si le cache est absent, vide ou invalide ; les ouvertures suivantes réutilisent cette liste.

Après avoir ajouté, modifié ou supprimé des musiques manuellement dans `user://songs`, utilisez **Refresh song list** dans le menu de téléchargement et d'importation. L'importation d'un ZIP ou le téléchargement d'un pack actualise automatiquement la liste.

## Vidéos (FMV)
Les vidéos des BMS sont lues pendant la partie. Pour un module ou une beatmap Quaver, placez à côté une vidéo du même nom (`musique.mod` et `musique.mp4`) ; pour un `.qua`, le nom du fichier audio marche aussi et sert à toutes les difficultés.

Les formats MP4, WMV, MPG, AVI, WebM... demandent [FFmpeg](https://ffmpeg.org), installé sur le système ou placé à côté de l'exécutable du jeu. Sans lui (et toujours sur le web et Android), seuls les `.ogv` sont lus. L'affichage se coupe dans OPTIONS, VIDEO SETTINGS, FMV.

## Crédits
Ce jeu contient du code source de ces projets :

[gd-rhythm](https://github.com/scenent/gd-rhythm)

[Websocket-Multiplayer-Demo-Godot-4.0](https://github.com/pleyland/Websocket-Multiplayer-Demo-Godot-4.0)
