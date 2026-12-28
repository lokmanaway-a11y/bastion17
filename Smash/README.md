# Bastion 17

Défends le Quai 17 en solo ou avec trois autres soldats. Dégage une ligne de tir entre les conteneurs, garde une issue pour semer la meute et dépense tes crédits en améliorations ou en accès aux quatre secteurs voisins. Le marché noir, les ateliers et le bunker ouvrent à mesure que l’escouade avance. Pour remporter la partie, alimente le train et évacue l’escouade.

## Lancer le jeu

### Version prête à jouer

Décompresse entièrement l’archive de ton système avant de lancer le jeu. Chaque membre de l’escouade doit avoir la même version du jeu.

- **Windows 64 bits** — Lance `Bastion17.exe`. Laisse `Bastion17.pck` dans le même dossier.
- **Linux x86-64** — Lance `./Bastion17.x86_64`. Si ton gestionnaire d’archives a perdu les permissions, exécute d’abord `chmod +x Bastion17.x86_64`.

Appuie sur **Échap** pour passer l’introduction du casque. Le pseudo, le réglage du son, le record de manches terminées et le coloris choisi pour chaque classe sont conservés localement dans `user://profile.cfg`.

### Projet source

1. Décompresse le projet dans un dossier.
2. Ouvre **Godot 4.7.2**, clique sur **Importer** et sélectionne `project.godot`.
3. Ouvre le projet, attends la fin de l’import puis appuie sur **F5**.
4. Saisis ton pseudo, choisis une classe et clique sur **Jouer en solo** pour ta première partie.

## Commandes

Déplace la souris pour viser. Clique pour tirer ou maintiens le bouton gauche pour tirer à la cadence de ton arme.

| Clavier et souris | Manette | Action |
| --- | --- | --- |
| ZQSD, WASD ou flèches | Stick gauche | Se déplacer |
| Souris | Stick droit | Viser |
| Clic gauche | RT | Tirer. Maintiens le bouton pour enchaîner les coups |
| R | X | Recharger |
| E | LB | Acheter un sas à 2,5 m ou utiliser un coffre d’armes ou un poste à portée |
| E maintenu | LB maintenu | Réanimer un allié à 2,2 m |
| Tab | Clic du stick gauche | Afficher ou masquer le panneau d’améliorations |
| 1 à 4 | Croix ↑ → ↓ ← | Acheter vitesse, cadence, perforation ou dégâts à l’armurerie lorsque le panneau est ouvert |
| 5 à 7 | LT + croix ↑ → ↓ | Acheter visière, torse ou jambières à l’armurerie |
| Maj | B | Activer la capacité cosmique équipée, roulade comprise |
| C | — | Changer de capacité cosmique équipée |
| G | RB | Lancer une grenade explosive |
| H | Y | Lancer le leurre Gros Bébé |
| V ou clic droit | — | Attaquer au couteau |
| Échap | Menu | Ouvrir le menu, couper ou rétablir le son, reprendre ou quitter |
| F11 | Clic du stick droit | Basculer entre fenêtre et plein écran |

Sur AZERTY, les touches 1 à 7 de la rangée numérique fonctionnent sans Maj. Tu peux aussi utiliser le pavé numérique ou cliquer sur les cartes d’amélioration 1 à 7 lorsqu’elles sont affichées. Les réserves de munitions sont illimitées et le soldat recharge automatiquement à vide.

## Jouer à plusieurs

Dans les deux modes d’hébergement, chacun lance le jeu, entre son pseudo et choisit sa classe. Le salon accepte jusqu’à quatre joueurs, hôte compris. Une fois l’escouade réunie, l’hôte clique sur **Lancer la partie**.

### Connexion directe

1. L’hôte clique sur **Hôte IP** et partage l’adresse du salon. Le jeu utilise ENet sur le port **UDP 27117**.
2. Sur un même réseau local, utilise l’adresse affichée dans le salon. Pour jouer depuis plusieurs instances d’un même ordinateur, utilise `127.0.0.1`. Une connexion directe par Internet utilise l’IP publique de l’hôte et le port UDP 27117 doit être accessible.
3. Les invités cliquent sur **Rejoindre**, saisissent l’adresse IP sans le port, puis cliquent sur **Se connecter**.

### Tunnel temporaire

1. L’hôte installe `cloudflared` et clique sur **Hôte tunnel**. Le jeu ouvre un serveur WebSocket local sur **127.0.0.1, port TCP 27118**. Le salon affiche aussi un code à dix caractères.
2. Clique sur **Copier la commande**, colle-la dans un terminal sur le PC hôte et lance-la. Laisse le terminal ouvert pendant la partie.

   ```sh
   cloudflared tunnel --protocol http2 --url http://127.0.0.1:27118
   ```

3. L’hôte récupère l’URL HTTPS affichée dans le terminal, clique sur **Copier le code**, colle ce suffixe à la fin de l’adresse et partage le lien avec l’escouade. Par exemple, `https://xxxx.trycloudflare.com#0123abcdef`.
4. Les invités cliquent sur **Rejoindre** dans le jeu, collent le lien complet avec le code et choisissent **Se connecter**.

Le lien temporaire fonctionne tant que `cloudflared` tourne. Partage-le seulement avec les invités. Le code est renouvelé à chaque salon. Les invités ont uniquement besoin du jeu. Quitte le salon et arrête le tunnel avec `Ctrl+C` une fois la partie finie. [Documentation Cloudflare sur les tunnels temporaires](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/)

En ligne, le combat continue quand tu ouvres le menu avec **Échap**. L’hôte dirige la simulation et son départ ferme la session. Pour accueillir un nouveau joueur, ouvre un salon avant la manche de départ.

## Choisir sa classe

Les quatre classes proposent chacune quatre coloris. Choisis le tien dans le menu, sous la fiche de la classe. Le coloris est visible par l’escouade et sert uniquement à personnaliser ton soldat.

Tu commences avec le pistolet de ta classe. Les coffres d’armes de la Centrale, du Hangar gelé, du Terminal déserté et du Dépôt ferroviaire vendent chacun le palier suivant. Approche-toi à **2,4 m** du coffre d’une annexe ouverte et interagis. Chaque joueur peut acheter une fois par annexe, dans l’ordre de son choix. Les quatre paliers coûtent **450**, **900**, **1 425** et **2 050 crédits**.

| Classe | Départ | Palier 1 | Palier 2 | Palier 3 | Palier 4 |
| --- | --- | --- | --- | --- | --- |
| Assaut | M9 | MP7 | AUG A3 | FAMAS | M4A1 |
| Fusilier | Glock 18 | AKS-74U | AEK-971 | AK-74 | AK-47 |
| Éclaireur | G18C | MAC-10 | MP9 | Uzi | MP5 |
| Soutien | FN Five-seveN | P90 | L86 LSW | RPK | M249 |

| Classe | Arme finale | PV | Dégâts par tir | Coups/min | Chargeur | Point fort |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| Assaut | M4A1 | 110 | 28 | 630 | 30 | Précision à moyenne portée |
| Fusilier | AK-47 | 115 | 46 | 440 | 30 | Impacts puissants |
| Éclaireur | MP5 | 95 | 19 | 950 | 40 | Course et tir très rapides |
| Soutien | M249 | 150 | 26 | 730 | 100 | Longues rafales et résistance élevée |

## Survivre aux manches

En solo, la première manche compte 19 ennemis. Chaque soldat supplémentaire augmente le contingent de 60 % avant arrondi. Ouvrir des secteurs augmente le nombre de points d’apparition et la taille de la horde. Dès la manche 10, les ennemis deviennent plus nombreux, plus rapides et plus résistants.

Une **meute de chiens zombies** remplace en général les ennemis ordinaires toutes les **2 à 8 manches**. Un **Grand Frère** peut remplacer un zombie ou un coureur dans **5 %** des cas. Le **Draugr** et la **Dame Blanche** apparaissent lors de certaines manches. La Dame Blanche arrive escortée par trois Petites Dames.

Une rencontre de boss arrive toutes les **4 à 6 manches**. Le Colosse, le Wendigo, le Symbiote et La Longue Raclure apparaissent une fois par cycle, dans un ordre aléatoire dès le premier cycle. Deux boss consécutifs sont toujours différents. Le Colosse annonce sa frappe de zone, le Symbiote grossit en absorbant la horde et La Longue Raclure peut immobiliser un soldat à distance. Tire sur le bras tendu pour libérer ton allié. Le Wendigo arrive seul, disperse l’escouade au début du combat et annonce ses charges. Sa vitesse de poursuite vaut 85 % du maximum entre sa vitesse de base et celle de sa cible. Une escouade de **3 à 6 militaires d’élite** remplace le boss au quatrième ou au cinquième créneau, puis tous les trois à cinq créneaux. Abrite-toi quand les militaires annoncent leurs tirs.

Le brouillard de guerre masque les soldats, ennemis et coffres derrière les murs et les obstacles depuis ton point de vue. Le rayon de vision de départ vaut **80 %** de celui de la version précédente. Le radar légendaire ajoute une mini-carte et signale les ennemis que tu peux voir. Tant que le Wendigo est en vie, la vision est limitée à **3,7 m** autour de toi. Le radar et les repères des alliés sont désactivés.

Un soldat à terre dispose de **45 secondes**. Pour le relever, maintiens **E** ou **LB** à moins de 2,2 m, avec une ligne de vue dégagée. Une réanimation dure **7 secondes** de base, **5,5 secondes** avec Médecin de combat ou **5 secondes** avec Réanimation rapide. Le décompte du blessé s’arrête pendant le soin et reprend si tu interromps l’action. Une réanimation rend la moitié des PV et donne deux secondes d’invulnérabilité.

À l’expiration du décompte, tu perds tes bonus, tes achats d’amélioration et les déblocages des coffres. Tu reviens au début de la manche suivante avec ta classe, ton palier d’arme, les achats de paliers déjà effectués dans les annexes, tes crédits et ton score. Le bonus épique **Dernier recours** permet de tirer avec ton pistolet de départ en étant à terre. Le bonus légendaire **Seconde chance** te relève une fois par partie. Si toute l’escouade tombe, la partie se termine sauf si une Seconde chance est en cours.

Après **5 secondes** sans subir de dégâts, un soldat debout régénère **8 PV par seconde** jusqu’à **50 % de ses PV maximum**. La pause commence à **5 secondes** avant la première manche et augmente progressivement jusqu’à **8 secondes** à partir de la manche 10. Chaque soldat debout retrouve un chargeur plein.

Tu commences avec **une grenade explosive**. Elle explose en arrivant au sol. Tu en récupères une au début des manches **5, 10, 15**, et ainsi de suite, avec un stock maximal de **trois**. Les coffres communs peuvent aussi en fournir. Un coffre cosmique peut débloquer **Gros Bébé** et t’en donner un. Tu en récupères ensuite un toutes les **sept manches** à compter du déblocage, avec un stock maximal de **deux**. Le leurre attire les zombies et les coureurs proches pendant dix secondes. Ses pleurs sont intégrés au jeu et proviennent de son point de pose. Les boss ignorent le leurre et le gel.

## Crédits, améliorations et secteurs

Une élimination rapporte **38 crédits** pour un zombie, **45** pour un chien ou un coureur, **165** pour un militaire d’élite, **375** pour le Colosse, **431** pour le Wendigo et **488** pour le Symbiote. Une élimination au couteau rapporte environ **26 crédits supplémentaires**, selon l’arrondi du total. Le **Bowie**, obtenu dans un coffre légendaire, inflige davantage de dégâts que le couteau de départ. Les autres membres de l’équipe reçoivent chacun **15 crédits** par élimination alliée. La prime individuelle de fin de manche vaut **75 crédits**, puis **150 crédits** après l’ouverture du Terminal.

Les améliorations sont individuelles et comportent **huit niveaux**, sauf les jambières qui en ont **six**. Pour acheter, approche-toi à **3,3 m** de l’armurerie avec une ligne de vue dégagée et sur le même niveau. Au clavier et à la souris, les sept cartes s’affichent automatiquement à portée, s’achètent d’un clic et se ferment quand tu t’éloignes. **Tab** masque ou réaffiche les quatre cartes d’arme. À la manette, utilise le **clic du stick gauche** pour afficher ou masquer ces quatre cartes. Au début de chaque partie, l’hôte tire au sort un emplacement parmi quatre sites du Quai 17. Toute l’équipe peut y accéder dès le départ et le HUD en indique la direction.

| Touche | Amélioration et gain par niveau | Prix successifs en crédits |
| --- | --- | --- |
| 1 | Vitesse +8 % | 220, 550, 1 200, 2 150, 2 900, 3 750, 4 700, 5 800 |
| 2 | Cadence +20 % | 260, 620, 1 250, 2 100, 2 850, 3 700, 4 600, 5 700 |
| 3 | Perforation +1 cible par projectile | 500, 1 050, 1 800, 2 800, 3 650, 4 600, 5 700, 6 900 |
| 4 | Dégâts +15 % | 300, 650, 1 250, 2 150, 2 900, 3 800, 4 800, 5 950 |
| 5 | Visière +15 % de portée de vision, à zoom fixe | 240, 550, 1 100, 1 750, 2 350, 3 050, 3 850, 4 800 |
| 6 | Torse +12 PV maximum et +8 points de résistance aux dégâts | 300, 700, 1 350, 2 350, 3 150, 4 100, 5 200, 6 500 |
| 7 | Jambières +6 % de vitesse | 260, 610, 1 200, 1 950, 2 650, 3 450 |

Un seul soldat paie le sas. **Toute l’équipe** reçoit son avantage jusqu’à la fin de la partie. Les nouveaux secteurs offrent de l’espace pour manœuvrer et créent aussi de nouveaux points d’apparition pour la horde. Un passage périphérique s’ouvre automatiquement dès que les deux secteurs voisins qu’il relie sont ouverts.

| Depuis le Quai 17 | Secteur | Prix | Avantage d’équipe |
| --- | --- | ---: | --- |
| Nord | Centrale | 1 125 | Cadence +15 % |
| Est | Hangar gelé | 750 | Durée du rechargement −25 % |
| Sud | Terminal déserté | 1 500 | Prime de fin de manche portée à 150 crédits |
| Ouest | Dépôt ferroviaire | 900 | Dégâts +15 % |

## Marché noir et ateliers

- **Marché noir**, derrière la Centrale. Le marchand est présent aux manches multiples de cinq. Les coffres personnels coûtent **3 000** crédits en commun, **8 000** en épique, **20 000** en légendaire et **50 000** en cosmique. Le prestige devient accessible après l’ouverture des quatre annexes, l’achat de l’arme finale et la dernière amélioration de chaque catégorie. Chaque niveau ajoute **5 %** aux dégâts de l’arme, jusqu’à **25 %**.
- **Ateliers du bastion**, derrière le Terminal. Chaque joueur peut contribuer au financement des projets d’équipe par versements de **1 000 crédits**. Le générateur et le bunker s’activent en combat, une fois par manche.

| Projet | Coût total | Effet |
| --- | ---: | --- |
| Infirmerie | 30 000 | La régénération atteint 75 % des PV maximum |
| Usine | 45 000 | Une grenade toutes les trois manches, dans la limite de trois en réserve |
| Générateur | 60 000 | Électrifie les passages pendant 10 secondes |
| Radar | 80 000 | Annonce le type et la manche du prochain boss |
| Bunker | 100 000 | Protège les soldats dans l’abri pendant 15 secondes après activation sur place |

Les crédits, les améliorations et les sas sont réinitialisés à chaque nouvelle partie.

## Évacuer le bastion

1. Ouvre le **Terminal déserté** et traverse les ateliers pour rejoindre le bunker.
2. Élimine des zombies dans la zone de charge du bunker. Le compteur est commun à l’escouade et vise **50 zombies en solo**, puis **20 de plus par soldat supplémentaire**.
3. Une fois le train alimenté, verse des contributions de **1 000 crédits** avec **E** ou **LB** au panneau près de la porte du hangar. La porte s’ouvre quand l’escouade atteint **30 000 crédits**.
4. Rejoins le train et appuie sur **E** ou **LB** pour faire partir toute l’escouade. L’écran de victoire apparaît après le départ.

## Bonus au sol

Approche-toi à moins de 1,25 m du bonus dans les **17 secondes** qui suivent son apparition. Un bonus apparaît toutes les **10 à 16 éliminations**. La Frénésie représente **3,5 %** des tirages de bonus au sol dès le premier tirage.

| Bonus | Effet |
| --- | --- |
| Soin | Restaure 35 PV immédiatement |
| Bouclier | Te rend invulnérable pendant 8 s |
| Frénésie | Pendant 10 s, augmente ta cadence de 60 % et ta vitesse de 30 %, maintient le chargeur plein et ajoute des tirs autour de toi |
| Crédits ×2 | Double tes gains sur les éliminations pendant 16 s, hors prime de manche |
| Gel | Immobilise les zombies, les coureurs et les chiens et suspend leurs attaques pendant 5 s pour toute l’équipe |

## Coffres dorés

Les ennemis ordinaires ont **1 %** de chances de laisser un coffre **personnel**, disponible pendant **32 secondes**. Le premier soldat debout qui s’approche à **1,15 m** avec une ligne de vue dégagée ouvre automatiquement le coffre et reçoit la récompense. Les coffres **d’équipe** s’ouvrent de la même façon et accordent la récompense à toute l’escouade.

Le Quai 17 abrite un coffre d’équipe **épique** qui reste disponible jusqu’à son ouverture. Le Colosse, le Wendigo, le Symbiote, La Longue Raclure et le dernier soldat de chaque escouade d’élite laissent toujours un coffre d’équipe de rareté **épique ou supérieure**. Le Grand Frère, le Draugr et la Dame Blanche laissent toujours un coffre personnel. L’achat de chaque sas fait apparaître un **coffre d’expédition d’équipe** au fond du secteur ouvert. Il reste disponible **120 secondes**.

| Secteur | Emplacement | Coordonnées X/Z en mètres |
| --- | --- | --- |
| Centrale | Aile ouest, au sud des transformateurs | (−15 ; −22,25) |
| Hangar gelé | Aile nord, à l’ouest de la chenillette | (27 ; −9) |
| Terminal déserté | Au fond du terminal, à l’ouest des bancs | (4,8 ; 27,75) |
| Dépôt ferroviaire | Dans l’espace entre les deux wagons, côté ouest | (−34 ; 1) |

| Signal | Rareté | Probabilité hors rareté garantie | Récompenses |
| --- | --- | ---: | --- |
| Bleu | Commun | 60 % | Chargeur, vitesse, dégâts, rechargement, résistance, soins ou équipement |
| Violet | Épique | 25 % | Ricochet, munitions incendiaires ou cryogéniques, Médecin de combat, Dernier recours et autres passifs |
| Jaune | Légendaire | 10 % | Tir arrière, tir double, radar tactique, drone sentinelle, Seconde chance, Bowie ou arme finale en or |
| Rouge | Cosmique | 5 % | Transformation cosmique de l’arme finale et récompense supplémentaire, comme une capacité active, la roulade ou le leurre Gros Bébé |

Les nouveaux bonus communs de statistiques peuvent atteindre trois niveaux par effet. Les dégâts de coffre peuvent monter jusqu’à six niveaux à **+15 %** chacun et se cumulent avec les améliorations achetées. Les facultés épiques et légendaires se débloquent une fois chacune. Un coffre cherche une récompense disponible dans sa rareté. Dans un coffre d’équipe, cette récompense doit être disponible pour tous. Si aucune récompense n’est disponible, le coffre donne un bouclier de 8 secondes.

Un coffre cosmique rend l’arme finale dorée et lui permet d’infliger un saignement de quatre secondes. Si tu n’as pas encore acheté le dernier palier, la transformation se déclenche quand tu l’obtiens. Tu peux équiper une seule capacité cosmique à la fois, roulade comprise.

Le **tir arrière** ajoute une salve à l’opposé de ta visée à **50 %** des dégâts d’une salve vers l’avant. Le **tir double** ajoute une salve vers l’avant. Les deux bonus sont légendaires, peuvent s’utiliser ensemble et ne consomment qu’une munition par tir.

| Arme en or | Effet de la transformation |
| --- | --- |
| M4A1 | Dégâts +45 %, portée +20 % |
| AK-47 | Dégâts +55 %, dispersion −38 % |
| MP5 | Dégâts +20 %, cadence +32 %, portée +35 % |
| M249 | Dégâts +20 %, 35 cartouches supplémentaires, durée du rechargement −40 % |

La roulade se déclenche avec **Maj** ou **B**, suit le déplacement ou la visée si tu es immobile, et permet d’esquiver les attaques pendant **0,38 s**. Le tir est suspendu pendant cette durée. L’intervalle entre deux roulades est de **4,5 s**. L’arme en or et la roulade restent acquises jusqu’à la mort définitive.

## Modifier le jeu

- `main.tscn` et `main.gd` relient les commandes, la simulation, le réseau et l’affichage.
- `game/catalog.gd` regroupe les caractéristiques des armes, les prix et les bonus.
- `game/loot.gd` regroupe les probabilités des coffres, leurs récompenses et les effets des armes en or.
- `game/arena.gd` définit le plan commun à la carte 3D, aux collisions et au radar.
- `game/simulation.gd` gère les combats et les vagues sur la machine de l’hôte. `game/network.gd` synchronise les clients.
- `art/`, `ui/` et `audio/` contiennent les modèles et animations générés par code, l’interface et les effets sonores. Les deux extraits `lock.wav` et `cache.wav` viennent des vidéos fournies pour le projet. Vérifie leurs droits avant une diffusion publique. La carte et les personnages se construisent au lancement de la scène.

Les mentions légales de Godot sont dans `licences/`. Les licences des polices Anton, Barlow, Barlow Condensed et IBM Plex Mono se trouvent avec les polices dans `ui/fonts/` du projet source et dans `licences/` des versions prêtes à jouer.
