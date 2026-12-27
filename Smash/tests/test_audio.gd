extends SceneTree

const GAME := preload("res://main.tscn")
const KILL := {"type": "kill", "kind": "zombie", "id": 1, "pos": Vector2.ZERO}
const LOOT := {"type": "loot", "id": 1, "rarity": "common", "reward": "damage", "recipients": [1], "pos": Vector2.ZERO, "drop": 501, "weapon": "M4A1", "scope": "personal", "owner": 1, "roll_unlocked": false, "expedition": false}
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

func _run() -> void:
	var game = GAME.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	var sound = game.sound
	var reveal = game.ui.hud.reveal
	var initial_mute := AudioServer.is_bus_mute(0)
	_expect(initial_mute == game.ui.menu.muted, "Profil audio appliqué dès l’ouverture")
	_expect(not sound._lock.playing and not sound._menu_music.playing, "Pas de verrouillage ni de musique pendant le préchauffage de l’introduction")
	game._command("mute", {"muted": true})
	game._intro.started.emit()
	_expect(not sound._lock.playing, "Verrouillage silencieux au démarrage en mode muet")
	game._command("mute", {"muted": false})
	game._intro.started.emit()
	_expect(sound._lock.playing and not sound._music.playing and not sound._menu_music.playing, "Verrouillage seul sur le signal du premier plan")
	game._intro.skip()
	_expect(not sound._lock.playing and not sound._air.playing and sound._menu_music.playing, "Le menu joue uniquement sa musique")
	_expect(sound._menu_music.stream.loop and sound._menu_music.stream.get_length() >= 32.0 and sound._menu_music.stream.get_length() <= 40.0, "Boucle instrumentale du menu dans la durée prévue")
	game._command("mute", {"muted": true})
	sound.click()
	_expect(not sound._menu_click.playing and sound._menu_music.stream_paused, "Musique et clic du menu muets")
	game._command("solo", {"name": "Audio", "cls": 0})
	game._render(1.0 / 60.0)
	sound.fx([KILL, LOOT])
	reveal.push(LOOT)
	_expect(not sound._music.playing and not sound._kill.playing and not reveal.sound.playing, "Entrée solo muette avec kill et coffre")
	_expect(AudioServer.is_bus_mute(0) and reveal.sound.bus == &"Master", "Le coffre et le mix partagent le mute Master")
	game._command("mute", {"muted": false})
	_expect(sound._music.playing and sound._music.stream.loop and sound._music.stream.get_length() > 31.0, "Musique de partie chargée en boucle")
	_expect(sound._air.playing and not sound._menu_music.playing, "La musique du menu s’arrête en partie")
	sound.fx([KILL])
	var solo_db: float = sound._kill.volume_db
	var solo_pitch: float = sound._kill.pitch_scale
	_expect(sound._kill.playing and not sound._chain.playing and sound._streak == 1, "Une seule élimination, confirmation discrète")
	sound.fx([KILL, KILL, KILL, KILL, KILL])
	_expect(sound._streak == 6 and sound._chain.playing and sound._kill.volume_db > solo_db, "Une salve groupée fait monter la série")
	_expect(sound._kill.pitch_scale > solo_pitch and sound._duck > 0.0, "Série aiguë avec baisse temporaire de la musique")
	game._render(1.3)
	sound.fx([KILL])
	_expect(sound._streak == 1 and is_equal_approx(sound._kill.volume_db, solo_db), "Fenêtre de série expirée")
	sound.fx([{"type": "kill", "kind": "zombie", "id": 2, "pos": Vector2.ZERO}])
	_expect(sound._streak == 1, "Une élimination à distance ne compte pas pour le joueur local")

	reveal.clear()
	reveal.push(LOOT)
	_expect(reveal.sound.playing, "Coffre audible avant la coupure")
	game._command("mute", {"muted": true})
	_expect(reveal.visible and not reveal.sound.playing, "Couper le son arrête un coffre déjà ouvert")
	_expect(not sound._chain.playing and not sound._kill.playing and sound._music.stream_paused, "Coupure simultanée de la série et de la musique")
	var busy := false
	for voice in sound._pool:
		busy = busy or voice.playing
	_expect(not busy, "Les effets de combat déjà démarrés sont arrêtés")
	game.net.online = true
	game._pause(true)
	reveal.clear()
	game._on_snapshot(game.state, [KILL, LOOT])
	game._render(1.0 / 60.0)
	_expect(AudioServer.is_bus_mute(0) and not reveal.sound.playing and not sound._kill.playing, "Le menu coop et ses événements réseau respectent le mute")
	_expect(reveal.visible and sound._streak == 0, "La révélation continue et les éliminations muettes ne se rejouent pas")
	game._command("mute", {"muted": false})
	_expect(not reveal.sound.playing and not sound._kill.playing, "Rétablissement sans rejouer les anciens effets")

	game._pause(false)
	game.net.online = false
	game._pause(true)
	game._render(0.0)
	_expect(sound._music.stream_paused, "Pause solo de la musique")
	game._pause(false)
	game._render(1.0 / 60.0)
	_expect(not sound._music.stream_paused, "Reprise de la musique en solo")

	sound.fx([{"type": "explosion", "kind": "grenade", "id": 1, "pos": Vector2.ZERO}])
	var voice: AudioStreamPlayer2D = sound._pool[posmod(sound._cursor - 1, sound.VOICES)]
	_expect(voice.stream == sound._sounds.explosion and voice.playing, "Explosion positionnée")
	sound.fx([{"type": "decoy_start", "kind": "decoy", "id": 1, "pos": Vector2.ONE}])
	voice = sound._pool[posmod(sound._cursor - 1, sound.VOICES)]
	_expect(voice.stream == sound._sounds.latch and voice.playing, "Clic de pose du leurre")
	sound._decoy_sample = sound._sounds.howl
	var state: Dictionary = game.state
	state.wendigo_active = true
	sound.wendigo_cry_db = -12.0
	game._render(1.0 / 60.0)
	_expect(sound._wendigo_cry.playing and is_equal_approx(sound._wendigo_cry.volume_db, -12.0) and is_equal_approx(sound._wendigo_cry.stream.get_length(), 2.0), "Cri de Wendigo réglable à la première activation")
	game._pause(true)
	game._render(0.0)
	_expect(sound._wendigo_cry.stream_paused, "Le cri du Wendigo suit la pause solo")
	game._pause(false)
	game._render(1.0 / 60.0)
	_expect(not sound._wendigo_cry.stream_paused, "Le cri du Wendigo reprend avec la partie")
	sound._wendigo_cry.stop()
	game._render(1.0 / 60.0)
	_expect(not sound._wendigo_cry.playing, "Un Wendigo actif ne relance pas son cri")
	state.wendigo_active = false
	game._render(1.0 / 60.0)
	game._command("mute", {"muted": true})
	state.wendigo_active = true
	game._render(1.0 / 60.0)
	game._command("mute", {"muted": false})
	game._render(1.0 / 60.0)
	_expect(not sound._wendigo_cry.playing, "Une apparition en mode muet ne se rejoue pas")
	state.wendigo_active = false
	state.throwables[21] = {"kind": "decoy", "armed": true, "ttl": 9.5, "pos": Vector2.ONE}
	game._render(1.0 / 60.0)
	_expect(sound._decoys.has(21) and sound._decoys[21].playing, "Un leurre détecté dans le snapshot démarre le fichier fourni")
	state.throwables.clear()
	game._render(1.0 / 60.0)
	_expect(sound._decoys.is_empty(), "Le retrait du leurre arrête son fichier")
	game._menu()
	_expect(sound._menu_music.playing and not sound._air.playing and not sound._music.playing and not sound._kill.playing and not sound._wendigo_cry.playing, "Retour à la musique du menu, sans effets résiduels")
	game.queue_free()
	await process_frame
	AudioServer.set_bus_mute(0, initial_mute)
	print("Audio / %d contrôles, %d échecs" % [checks, failures])
	quit(1 if failures else 0)
