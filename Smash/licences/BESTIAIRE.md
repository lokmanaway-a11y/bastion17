# Bestiaire de Bastion 17

Pack de six ennemis 3D autonomes pour Godot 4. Les matériaux et les animations sont embarqués dans chaque GLB. Les deux chiens sont deux scènes distinctes. Le développeur peut choisir la variante au moment de créer un ennemi.

## Catalogue

| Modèle | Animations présentes dans le GLB | Triangles dans les maillages sources |
| --- | --- | ---: |
| [boss](modeles/boss.glb) | `idle`, `marche`, `attaque` | 6986 |
| [le-hurleur](modeles/le-hurleur.glb) | `idle`, `walk`, `attack` | 7218 |
| [le-suture](modeles/le-suture.glb) | `idle`, `walk`, `attack` | 6030 |
| [le-veilleur-de-scories](modeles/le-veilleur-de-scories.glb) | `idle`, `walk`, `attack` | 7182 |
| [levrier-de-scories](modeles/levrier-de-scories.glb) | `Idle`, `Course`, `Attaque` | 2426 |
| [molosse-bifide](modeles/molosse-bifide.glb) | `Idle`, `Course`, `Attaque` | 3608 |

## Utilisation

1. Copier les GLB voulus dans le projet du développeur. Godot les importe comme des scènes 3D.
2. Instancier la scène du modèle comme enfant visuel de l’ennemi. Les unités sont des mètres, l’axe vertical est +Y et les créatures regardent vers +Z.
3. Dans l’AnimationPlayer importé, relier les clips du tableau au déplacement, au repos et aux attaques. Régler la lecture en boucle des cycles de repos et de déplacement selon les besoins.
4. Garder la gestion des collisions, des dégâts, du déplacement et de la synchronisation dans la logique du jeu. Adapter le volume de collision à la silhouette, notamment pour le boss élancé.

La planche Bestiaire.png montre les vrais modèles rendus dans Godot. Le cadrage varie pour rendre chaque silhouette lisible.
