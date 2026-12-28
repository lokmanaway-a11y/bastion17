# Bastion 17 V2 · Passation

**Version du projet** `0.2.0` · **Moteur de validation** Godot 4.7.2 stable officiel, révision `ed1daf0bf`, sous Windows. Le projet utilise GDScript et le moteur de rendu GL Compatibility. Le code reprend la V1 existante. Le jeu Windows est jouable depuis le livrable prêt à lancer.

## Livrables présents

| Chemin relatif à ce fichier | Contenu et état |
| --- | --- |
| [Bastion17-Godot](Bastion17-Godot/) | Projet source avec `project.godot`, les ressources, les quatre scripts de test et le [guide des joueurs](Bastion17-Godot/README.md). C’est la copie à reprendre. Le dossier `.godot/` est un cache d’import local. |
| [Bastion17-Windows-x64](Bastion17-Windows-x64/) | Dossier prêt à jouer avec `Bastion17.exe`, `Bastion17.pck`, `Guide.md` et les licences. L’exécutable a atteint le menu sur GPU. Garde le `.pck` à côté du `.exe`. |
| [Bastion17-Windows-x64.zip](Bastion17-Windows-x64.zip) | Archive Windows x64 présente. Son répertoire contient l’exécutable, le pack Godot, le guide et les licences. |
| [Bastion17-Linux-x64.zip](Bastion17-Linux-x64.zip) | Archive Linux x86-64 présente. Son répertoire contient `Bastion17.x86_64` avec pack intégré, le guide et les licences. Une exécution native sous Linux reste à faire. |
| [Bastion17-Apercu.mp4](Bastion17-Apercu.mp4) | Démonstration séparée de 18,70 s capturée dans Godot. Les situations et le tirage cosmique y sont mis en scène. |

La source est livrée en dossier. Aucune archive ZIP source n’est présente. Ce fichier rassemble le rapport et les spécifications de reprise. Les journaux de travail restent dans `work/`, à côté du dossier `outputs/`.

## Ce qui a été fait

### Combat, progression et survie

- Solo et coopération de 1 à 4 joueurs. Les six classes et leurs armes de base sont conservées. Assaut M4A1, Fusilier AK-47, Briseur SPAS-12 à huit plombs, Éclaireur MP5, Tireur M82 traversant quatre cibles de base et Soutien M249. Le menu permet de sélectionner la classe et d’inspecter son équipement. Le pseudo, le réglage du son et le record restent locaux dans `user://profile.cfg`.
- Déplacement ZQSD, WASD ou flèches. Visée à la souris et tir au clic gauche ou au maintien. `R` recharge, le chargeur vide déclenche le rechargement et la réserve est illimitée. `Échap` suspend le solo et ouvre le menu sans suspendre la partie en réseau. `F11` commute le plein écran.
- Les trois achats restent accessibles pendant la partie, marqués en bas du HUD avec coût, effet et niveau. Les niveaux vont de 1 à 4 et les bonus sont individuels.

| Touche | Gain par niveau | Prix successifs en crédits |
| --- | --- | --- |
| 1 | Vitesse de déplacement +8 % de la base | 350, 800, 1 500, 2 500 |
| 2 | Cadence +20 % de la base | 300, 700, 1 250, 2 100 |
| 3 | Une cible traversée de plus par projectile | 500, 1 050, 1 800, 2 800 |

- En solo, le contingent ordinaire est `9 + 4 × manche`, soit 13 zombies à la première manche. Chaque membre supplémentaire ajoute 58 % du contingent solo, avant arrondi. Les pauses durent 2 s avant la première manche et 3 s ensuite. Les zombies et les coureurs sont plus rapides. L’intervalle entre apparitions est `max(0.14, 0.50 - manche * 0.026) / sqrt(joueurs debout)` en secondes et le plafond est de 48 ennemis actifs.
- Les chiens remplacent le contingent ordinaire toutes les 2 à 8 manches. Les créneaux de boss arrivent toutes les 4 à 6 manches et peuvent tomber sur une meute. Le Colosse annonce une frappe de zone de 4 m pendant 1,2 s. Les militaires d’élite remplacent le troisième ou quatrième créneau de boss puis reviennent tous les 3 à 5 créneaux. Leur escouade compte deux unités de plus que le nombre de joueurs, soit 3 à 6. Leurs tirs s’annoncent pendant 0,95 s, visée figée. Les murs arrêtent le tir et la première cible atteinte l’intercepte.
- Un allié à terre a 45 s. Un coéquipier debout maintient `E` pendant 10 s à 2,2 m maximum avec une ligne de vue libre. Le délai de 45 s est suspendu pendant cette action. Relâcher `E` ou sortir de portée réinitialise la progression du soin et reprend le décompte. Une réanimation rend la moitié des PV et 2 s de protection.
- La fin du décompte entraîne la mort définitive pour la manche. Les achats et bonus individuels, dont l’arme dorée, la roulade et le radar, sont perdus. Les crédits et les éliminations sont conservés. Le soldat revient à son point de départ à la manche suivante, avec ses PV et son chargeur de classe. Un simple blessé reste à terre au changement de manche. La partie se termine dès que toute l’escouade est à terre ou morte.
- Chaque élimination rapporte 50 crédits pour un zombie, 60 pour un chien ou un coureur, 220 pour un élite et 500 pour le Colosse. Les alliés gagnent chacun 20 crédits. La prime individuelle est de 100 crédits, doublée par le Terminal. Entre les manches, les joueurs debout gagnent jusqu’à 25 PV et récupèrent un chargeur plein.

### Carte fixe, visibilité et direction artistique

Le Quai 17 dessert quatre secteurs de formes irrégulières. Le Hangar gelé a de la neige et une tempête. Le Terminal déserté a des cloisons et des guichets abandonnés. La Centrale est organisée autour de ses transformateurs et le Dépôt autour des wagons. Les sas coûtent une fois à l’équipe et débloquent de nouveaux chemins, des points d’apparition ennemis, un avantage partagé et un coffre d’expédition.

| Sas | Secteur et prix | Bonus partagé | Coffre X/Z en mètres |
| --- | --- | --- | --- |
| 1 | Centrale · 750 | Cadence +15 % | `(-15, -22.25)`, aile ouest |
| 2 | Hangar gelé · 500 | Durée du rechargement −25 % | `(27, -9)`, aile nord |
| 3 | Terminal déserté · 1 000 | Prime de manche à 200 crédits | `(4.8, 27.75)`, au fond du terminal |
| 4 | Dépôt ferroviaire · 600 | Dégâts +15 % | `(-34, 1)`, à l’ouest entre les wagons |

Le brouillard de guerre assombrit les zones masquées par la géométrie depuis le point de vue du joueur. Les ennemis et coffres cachés disparaissent aussi du rendu. Le radar légendaire donne une mini-carte avec les cibles et objets visibles. Le point de vue suit un allié debout à la mort du joueur local. Les silhouettes, casques et armes 3D distinguent les six classes, le Colosse, les chiens et les militaires. L’introduction originale montre la fermeture du casque et l’allumage du faisceau. Elle dure 3,34 s et peut être passée avec Échap, Entrée, Espace ou le clic gauche.

Les modèles, animations, matériaux et effets visuels du jeu sont construits dans Godot. Les polices Anton, Barlow, Barlow Condensed et IBM Plex Mono ont leurs fichiers de licence. `audio/lock.wav` provient de la vidéo fournie `casque.mp4`. `audio/cache.wav` provient de `son et coffre mega.mp4`. Le traitement MDX réduit la voix dans ce dernier extrait, avec un fond encore audible. Le guide indique de vérifier les droits des extraits avant une diffusion publique.

### Coffres et récompenses

- Les bonus au sol de la V1 sont conservés séparément. Ils durent 17 s, sont ramassés à 1,25 m avec visibilité et incluent soin complet, bouclier 8 s, frénésie de cadence +60 % pendant 10 s, crédits d’élimination doublés pendant 16 s et gel collectif 5 s. Le premier bonus arrive après 3 à 5 éliminations, puis le compteur se réarme entre 5 et 9 éliminations. Le Colosse en lâche systématiquement un.
- Le coffre doré ordinaire apparaît avec 8 % de probabilité par élimination et à coup sûr sur le Colosse ou le dernier élite de l’escouade. Il expire après 32 s. L’achat de chaque sas crée une fois un coffre d’expédition de 120 s. Ces quatre positions sont accessibles depuis le quai à l’ouverture du seul sas correspondant. Les tests vérifient un dégagement de 1,25 m autour du centre du modèle de 1,64 × 1,04 m.
- Le premier soldat debout à portée de 2 m, avec ligne de vue et action `E`, reçoit le contenu. L’élimination et l’achat du sas ne réservent pas le coffre. Réanimation, coffre, puis porte constituent l’ordre de priorité pour `E`. L’hôte retire le coffre avant de tirer la récompense et tranche les actions reçues au même tick selon l’ordre des joueurs dans l’état.
- La révélation 3D latérale du coffre dure environ 3,9 s, montre la rareté et joue un son adapté. Le bénéficiaire voit la révélation et les coéquipiers voient une notification. Le combat et le déplacement continuent pendant cette révélation. L’hôte applique les effets à l’ouverture.

| Couleur et rareté | Poids par ouverture | Récompenses |
| --- | ---: | --- |
| Bleu · Commun | 60 % | Un niveau de dégâts, ravitaillement de 35 PV et chargeur plein, ou bouclier de 8 s |
| Violet · Épique | 25 % | Tir arrière ou deux niveaux de dégâts |
| Jaune · Légendaire | 10 % | Tir double ou radar tactique |
| Rouge · Cosmique | 5 % | Arme équipée dorée et renforcée à chaque résultat. Chance indépendante de 50 % de débloquer aussi la roulade si elle est encore indisponible |

Les dégâts personnels s’additionnent par niveau à raison de +15 % de la base, jusqu’à six niveaux. Le bonus partagé du Dépôt et le multiplicateur cosmique s’appliquent en plus. Les déblocages déjà obtenus sont écartés du tirage. Un rare butin déjà épuisé donne des dégâts et le ravitaillement remplace le gain de dégâts quand le plafond est atteint. Un nouveau coffre cosmique remplit le chargeur et ajoute un niveau de dégâts si l’arme est déjà dorée, dans la limite du plafond. Les tirs double et arrière se cumulent et consomment une seule munition.

| Arme cosmique | Modificateurs propres |
| --- | --- |
| M4A1 | Dégâts +45 %, portée +20 % |
| AK-47 | Dégâts +55 %, dispersion −38 % |
| SPAS-12 | Dégâts +25 % par plomb, quatre plombs supplémentaires |
| MP5 | Dégâts +20 %, cadence +32 %, portée +35 % |
| M82 | Dégâts +50 %, deux cibles supplémentaires traversées |
| M249 | Dégâts +20 %, 35 cartouches de plus, durée de recharge −40 % |

`Espace` déclenche la roulade une fois la capacité obtenue. La direction vient du mouvement ou de la visée à l’arrêt. À 15 m/s pendant 0,38 s, le joueur est invulnérable, le tir est suspendu et les collisions s’appliquent. L’intervalle entre déclenchements est de 4,5 s.

## Architecture pour reprendre le code

| Fichier ou dossier | Point d’entrée et responsabilité |
| --- | --- |
| `project.godot`, `main.tscn`, `main.gd` | La scène principale relie `Session`, `Port`, `Interface` et `Sound`. `main.gd` gère intro, menus, salon, partie, pause, transitions et commandes. Seul l’hôte appelle `Simulation.step()`. Les clients appliquent les états reçus et ajustent visuellement la visée locale. |
| `game/simulation.gd` | `start(roster)`, `step(dt, inputs)`, `remove_player(id)`. Vagues, collisions, rayons, poursuite AStar, dégâts, achats, récompenses, soins et états de vie. `state` et `events` forment l’interface avec les autres couches. |
| `game/arena.gd` | Plan fixe par parcelles `ROOMS[].cells`, `WALLS`, `PROPS`, `DOORS`, `STARTS`, `SPAWNS`. `obstacles(opened)` fournit la géométrie partagée et `room_at(pos)` le secteur. Les coordonnées de jeu `Vector2(x, z)` deviennent `Vector3(x, hauteur, z)` à l’affichage. |
| `game/catalog.gd`, `game/loot.gd` | Caractéristiques de base, prix, bonus au sol, poids des raretés, récompenses, profils dorés, positions des coffres de sas et paramètres de roulade. |
| `game/network.gd` | Protocole `2`, deux transports et contrôle de l’admission. L’hôte reste l’autorité du salon, de la partie, du hasard et des achats. `epoch` identifie la partie. Les inputs anciens expirent après 450 ms. |
| `art/world.gd`, `quay.gd`, `sector_props.gd`, `sector_details.gd`, `blizzard.gd` | Vue caméra, composition fixe des secteurs et éléments rendus. `art/sight.gd` calcule le masque d’occultation et `visible_at` avec les empreintes des obstacles. |
| `art/actor.gd`, `soldier.gd`, `helmet.gd`, `intro.gd`, `chest.gd`, `markers.gd` | Modèles articulés, casques, séquence d’intro, coffres et effets sur la scène. Les shaders sont dans `art/`. |
| `ui/menu.gd`, `interface.gd`, `hud.gd`, `reveal.gd` | Menus et profil local, commandes, achats, retours d’équipe, radar et révélation 3D du butin. `audio/sfx.gd` joue les effets de jeu et le verrouillage de l’intro. |
| `tests/`, `export_presets.cfg` | Vérification de simulation, carte, scène et réseau. Préréglages `Windows` et `Linux` x64. Les scripts de test sont exclus des exports. |

### Contrats de simulation et de réseau

- Le roster est indexé par ID de pair et chaque entrée expose `name` et `cls`. L’entrée d’un joueur comprend `move: Vector2`, `aim: Vector2`, `fire: bool`, `roll: bool`, `action: bool`, `reload: bool` et `upgrade: int` (`-1` ou `0..2`). `action` porte l’état maintenu de `E` et son appui court. `roll` est une impulsion. Les transitions réseau du clic sont fiables et préservent un appui puis relâchement reçu au même tick. Le tir reste soumis à la phase, la cadence, la visée, les munitions, la recharge et la roulade.
- `state` contient `players`, `enemies`, `drops`, `opened` et les champs synchronisés `wave`, `dogs`, `boss`, `elite`, `left`, `phase` (`break`, `fight`, `over`), `timer`, `time`, `freeze`. Les IDs numériques sont ceux de la simulation pour les ennemis et objets. Un joueur expose notamment `life` (`alive`, `down`, `dead`), `hp`, `cash`, `kills`, `up`, `damage_up`, `bleedout` en secondes, `revive` de 0 à 1, `reviver` et `reviving` (0 sans cible), `mag`, `mag_size`, `reload`, `reload_time`, `cosmic`, `rear_shot`, `double_shot`, `minimap`, `roll_unlocked`, `roll_time`, `roll_cooldown`, `roll_dir`, `loot_rarity`, `loot_reward`.
- Un coffre est un drop `{kind: "chest", pos: Vector2, ttl: float}`, avec `expedition: true` pour celui d’un sas. L’événement `door` contient `id`, `door` (ID du sas) et `chest` (ID du drop). L’événement `loot` contient `id`, `rarity`, `reward`, `drop`, `pos`, `weapon`, `roll_unlocked` (débloqué lors de ce tirage) et `expedition`. Les identifiants de rareté sont `common`, `epic`, `legendary`, `cosmic`.
- Les états ennemis exposent `kind` (`zombie`, `runner`, `dog`, `boss`, `elite`), `pos`, `aim`, `hp`, `max_hp`, `hurt`, `windup` et `fire_reach`. Les événements `shot` et `elite_shot` donnent une origine `pos` et les extrémités `ends`. `shot` porte `cosmic`. `roll` donne `direction`. `revive` donne le soigneur dans `by`. `down`, `death` et `respawn` donnent l’ID et la position.
- L’hôte envoie les états et effets transitoires environ 20 fois par seconde en `unreliable_ordered`, via un payload sérialisé et compressé en DEFLATE. Le début et la fin de partie, les commandes ponctuelles, les transitions du clic et le résultat des coffres passent par des RPC fiables. Les résultats des coffres sont transmis aux pairs admis. Le brouillard est une règle de rendu local. Les snapshots répliquent l’état complet aux clients admis.

## Jouer à distance

**Hôte IP.** Choisir **Hôte IP**, partager l’adresse indiquée et attendre que les invités choisissent **Rejoindre** et saisissent l’IP. ENet utilise UDP 27117. Sur le même PC, utiliser `127.0.0.1`. Une connexion directe à travers Internet requiert l’IP publique et l’accessibilité du port UDP chez l’hôte.

**Hôte tunnel via Cloudflare.**

1. Sur le PC hôte, installer `cloudflared` et choisir **Hôte tunnel** dans Bastion 17. Le serveur WebSocket écoute uniquement sur `127.0.0.1:27118` en TCP. Le jeu génère un code hexadécimal de dix caractères.
2. Cliquer sur **Copier la commande** dans le salon, ou exécuter manuellement cette commande sur le PC hôte. Garder le terminal ouvert.

   ```sh
   cloudflared tunnel --protocol http2 --url http://127.0.0.1:27118
   ```

3. Récupérer l’URL HTTPS `trycloudflare.com` affichée par le terminal. Avec **Copier le code**, ajouter `#` et le code du salon à l’URL. Exemple fictif `https://xxxx.trycloudflare.com#0123abcdef`.
4. Les invités ouvrent le jeu, choisissent **Rejoindre** et collent l’adresse complète avec son suffixe. Seul l’hôte lance `cloudflared`. Le jeu utilise WSS à partir de l’URL HTTPS et vérifie le code à l’inscription au salon.
5. L’hôte clique sur **Lancer la partie** quand l’escouade est complète. À la fin, quitter le salon puis arrêter `cloudflared` avec `Ctrl+C`. Un nouveau salon obtient un autre code.

Le lien temporaire reste actif tant que le processus tourne. Le test réalisé a validé WebSocket en boucle locale. [Documentation Cloudflare sur les tunnels temporaires](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/)

## Vérifications déjà réalisées

| Périmètre | Résultat observé |
| --- | --- |
| Simulation `test_sim.gd` | **823 contrôles, 0 échec.** Cadences et six armes, appui obligatoire pour tirer, dépenses, sas, trajectoires, manche, soins, mort, élites, coffres, roulade et sérialisation. Le taux rouge est configuré à 5 %. L’échantillon déterministe a produit 5 104 résultats cosmiques sur 100 000. |
| Carte `test_arena.gd` | **1 101 contrôles, 0 échec.** Parcelles libres, points d’apparition, accès par combinaison de sas, absence de fuite du plan et poursuite. Les quatre coffres d’expédition ont en plus leurs contrôles de portée, marge, accès, unicité et durée dans le test de simulation. |
| Scène `test_game.gd` | **110 contrôles, 0 échec.** Six classes dans la vraie scène, entrée et sortie du menu, clic court, maintien, relâchement, pause, recharge, achats, brouillard, ouverture de coffre avec combat actif et roulade. |
| Coopération `test_net.gd` | **12 processus ont affiché PASS** au dernier passage, répartis en quatre sessions de 2 puis 4 joueurs sur ENet, puis 2 et 4 sur WebSocket loopback. Achats et porte synchronisés, tirs et arrêt après relâchement, récompense de coffre unique reçue par les clients, relance et départs. Le test force l’état de défaite pour vérifier la fin de partie et la relance. |
| Rendu GPU Windows | OpenGL sur AMD Radeon RX 7900 XT. Vérifications de l’intro, du menu, des secteurs, du coffre, de la roulade, de la pause et du retour au menu. L’exécutable Windows exporté a démarré jusqu’au menu. |
| Contenu des exports | Les préréglages Windows et Linux ont exporté avec succès. Les 110 contrôles de scène ont aussi passé sur **chacun** des deux packs chargés avec `--main-pack` sur Godot Windows. |

Les trois suites source représentent **2 034 contrôles automatisés, aucun échec**, hors processus réseau et répétitions sur les packs. Les traces disponibles dans l’espace de travail incluent `work/validation-simulation-expedition.log`, `work/validation-map-expedition.log`, `work/test_network_final.log`, `work/build-Windows.log`, `work/build-Linux.log` et les journaux `work/export-*.log`. Cette passation reprend ces vérifications, sans lancer de nouvelle session.

## Commandes de reprise

Depuis `Bastion17-Godot/`, utiliser Godot 4.7.2 et ses modèles d’export de même version. Dans les exemples `godot` désigne l’exécutable, notamment `Godot_v4.7.2-stable_win64_console.exe` sous Windows. Dans l’espace de travail d’origine, il se trouve dans `work/engine/`. Dans l’éditeur, importer `project.godot` puis lancer la scène avec F5.

```sh
godot --headless --path . --editor --import
godot --headless --path . --script res://tests/test_sim.gd
godot --headless --path . --script res://tests/test_arena.gd
godot --headless --path . --script res://tests/test_game.gd
```

Pour le réseau, lancer l’hôte d’abord puis les clients dans des terminaux séparés, sans dépasser le délai de 18 s du test. Exemple à quatre joueurs en ENet.

```sh
godot --headless --path . --script res://tests/test_net.gd -- host 4 enet
godot --headless --path . --script res://tests/test_net.gd -- 2 4 enet
godot --headless --path . --script res://tests/test_net.gd -- 3 4 enet
godot --headless --path . --script res://tests/test_net.gd -- 4 4 enet
```

À deux joueurs, utiliser `host 2 enet` et `2 2 enet`. Pour les deux variantes WebSocket locales, remplacer `enet` par `ws`. Le test utilise `ws://127.0.0.1:27118#abcd123456` en mode `ws`. Chaque processus doit terminer avec `PASS`. Choisir un chemin de log absolu distinct par processus via `--log-file` pour conserver les journaux.

Pour régénérer les exports, créer les deux répertoires de sortie de l’exemple avec un espace de build dédié, puis lancer les préréglages `Windows` et `Linux`.

```sh
godot --headless --path . --export-release "Windows" "../build/windows/Bastion17.exe"
godot --headless --path . --export-release "Linux" "../build/linux/Bastion17.x86_64"
```

L’exécution de la scène depuis un pack avec le moteur Windows utilise un chemin absolu vers le script de test source. Donner le `.pck` Windows ou l’exécutable Linux qui contient le pack.

```sh
godot --headless --main-pack "CHEMIN_ABSOLU_DU_PACK" --script "CHEMIN_ABSOLU_VERS/test_game.gd"
```

Pour distribuer, inclure l’exécutable et son pack pour Windows, l’exécutable avec pack intégré pour Linux, `README.md` copié en `Guide.md` et les licences de Godot et des polices. Sur Linux, restaurer au besoin le droit d’exécution avec `chmod +x Bastion17.x86_64`.

## Limites et prochaines étapes

1. **Tester l’archive Linux sur une machine Linux.** Vérifier l’extraction, le droit d’exécution, le menu en GL Compatibility, l’audio et une manche jouée. Le lancement natif n’a pas été testé. La validation existante porte sur le pack sous Godot Windows.
2. **Tester une partie par Internet entre deux réseaux puis à quatre.** Couvrir un tunnel Cloudflare public, l’admission avec le code du salon, une manche réellement terminée, une ouverture concurrente et les déconnexions. Une session de longue durée sur Internet n’a pas été testée. Les quatre sessions automatisées sont restées en loopback.
3. **Vérifier l’arrêt audio normal.** Un arrêt GPU forcé par `--quit-after` avec journal verbeux a laissé deux références de type `AudioStreamWAV` ou playback. Refaire la fermeture par le bouton **Quitter** après une intro et une révélation de coffre. Comparer les journaux avant d’attribuer l’observation à un problème persistant.
4. **Écouter le son de coffre et vérifier les droits des extraits avant une diffusion publique.** Le fond de l’extrait reste audible après le filtrage. La vidéo de démonstration et les archives actuelles restent disponibles pour comparer une éventuelle nouvelle livraison.
5. **Si un ZIP source est demandé**, le constituer à partir de `Bastion17-Godot/` avec le guide, cette passation ou son équivalent, les tests et licences. Écarter le cache `.godot/` et les fichiers de travail. Réimporter la copie extraite et reprendre la matrice des tests avant de remplacer les livrables.
