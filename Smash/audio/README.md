# Audio de Smash

`dock-score.ogg` contient la boucle instrumentale d’environ 32 secondes diffusée en partie. Les quatre WAV `zombie-*` et `hound-*` proviennent d’une banque originale créée avec Sound. Les effets de tir, d’élimination, de grenade et de Symbiote sont produits au démarrage dans `sfx.gd`. La musique, les sons d’interface et la révélation du coffre passent tous par le bus `Master`.

## Pleurs du Gros Bébé

`gros-bebe.wav` contient **10 secondes** du MP3 fourni, converti en mono pour le positionnement dans l’espace. Le lecteur positionne le son sur le leurre armé et choisit le bon point de lecture à partir de son temps restant, y compris si un client reçoit l’état après la pose. Le son s’arrête quand le leurre expire. Le clic de pose est déjà intégré.

Le contrôle d’intégration se lance depuis la racine du projet avec `godot --headless --script res://tests/test_audio.gd`.
