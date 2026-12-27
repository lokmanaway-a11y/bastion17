# Bastion 17 V2 | Décors et animations • Godot 4.7.2

Copier Bastion17/ sous res://. Glisser les scènes .scn dans la carte. Les ressources sont embarquées. Aucun script, import FBX ou plugin requis. Conserver les collisions, la navigation et la logique de combat du projet. Les décors sont visuels, sans collision.

## Décors
- Conteneurs — deux livrées, marquage B / 17 sur le toit et les flancs.
- Vehicules — pickup, sportive et camion en versions standard et blindée. Phares cyan et feux arrière rouges selon le modèle.
- Voirie — 28 éléments de route, signalisation, barricades, débris et accessoires. Palette acier froid, turquoise et rouille.

## Zombie classique — The Wrapped V2

Maillage anguleux Bastion 17. Squelette et six animations de Codyanka conservés.
Instancier ZombieClassique/TheWrapped.scn sous la racine de déplacement de l’ennemi. Hauteur au repos de 1,75 m. Le lecteur embarqué contient déjà les six clips. Exemple avec la variable zombie qui désigne cette instance.

~~~gdscript
var lecteur := zombie.find_child("AnimationPlayer", true, false) as AnimationPlayer
lecteur.play("Walk_Nervous", 0.15)
~~~

Utiliser Idle_Watchful à l’arrêt, Walk_Nervous en approche et Run_Frantic en poursuite. Ces trois clips bouclent. Attack_Lunge, Scream_lol et WallSlam_Recover sont ponctuels. Revenir à la locomotion à la fin de l’action. Aucun dégât ni déplacement piloté par script dans ce pack.

## Animations
Chaque Clips.res est une AnimationLibrary. Les scènes Squelette.scn fournissent le squelette nu et le lecteur déjà configuré pour chaque famille Quaternius. Pour réutiliser seulement la bibliothèque, la charger dans le gestionnaire d’animations du lecteur cible. Respecter les chemins depuis sa racine.

| Dossier | Clips | Chemin du squelette |
| --- | ---: | --- |
| Joueur | 20 | CharacterArmature/Skeleton3D |
| ZombieKit | 16 | CharacterArmature/Skeleton3D |
| AnimatedZombie | 5 | Zombie/Skeleton3D |
| TheWrapped | 6 | MonsterPSX_Rig/Skeleton3D |

AnimatedZombie contient Bite, Crawl, Idle, Run et Walk. Les animations de tir en posture armée du joueur ne fournissent aucune arme. Pour une autre hiérarchie, adapter les pistes et la pose de repos. Les acteurs procéduraux de Bastion 17 nécessitent un raccordement aux os ou un retargeting. Les clips Quaternius ne sont pas convertis au squelette de The Wrapped.

## Sources CC0
- [Zombie Apocalypse Kit, Quaternius](https://quaternius.com/packs/zombieapocalypsekit.html)
- [Animated Zombie, Quaternius](https://quaternius.com/packs/animatedzombie.html)
- [The Wrapped V2, Codyanka](https://codyanka.itch.io/the-wrapped)

Vérification en projet isolé sous Godot 4.7.2 — chargement des scènes, présence des os ciblés et lancement des clips sur leurs squelettes sources. Aucun test dans le jeu.
