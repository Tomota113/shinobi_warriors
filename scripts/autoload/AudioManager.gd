extends Node
## Gestionnaire audio centralisé : associe des identifiants logiques aux chemins de fichiers.
## Pas de class_name : ce script est enregistré comme autoload AudioManager.

const SFX_POOL_SIZE: int = 8

## Tables id -> chemin (vides à l'étape Bootstrap, remplies aux étapes suivantes).
var sfx_library: Dictionary = {}
var music_library: Dictionary = {}

var _music_player: AudioStreamPlayer = null
var _sfx_players: Array[AudioStreamPlayer] = []
var _current_music_id: StringName = &""


func _ready() -> void:
	_ensure_players()


func _ensure_players() -> void:
	if _music_player == null:
		_music_player = AudioStreamPlayer.new()
		_music_player.name = "MusicPlayer"
		add_child(_music_player)
	if _sfx_players.is_empty():
		for i: int in range(SFX_POOL_SIZE):
			var player: AudioStreamPlayer = AudioStreamPlayer.new()
			player.name = "SfxPlayer%d" % i
			add_child(player)
			_sfx_players.append(player)


## Joue un effet sonore identifié par son StringName. Avertit sans planter si inconnu ou absent.
func play_sfx(id: StringName) -> void:
	if not sfx_library.has(id):
		push_warning("AudioManager: SFX inconnu '%s'" % String(id))
		return
	var path: String = String(sfx_library[id])
	if path.is_empty() or not ResourceLoader.exists(path):
		push_warning("AudioManager: ressource SFX introuvable '%s' (%s)" % [String(id), path])
		return
	var stream: Resource = ResourceLoader.load(path)
	if not (stream is AudioStream):
		push_warning("AudioManager: ressource invalide pour SFX '%s'" % String(id))
		return

	_ensure_players()
	var target_player: AudioStreamPlayer = _sfx_players[0]
	for player: AudioStreamPlayer in _sfx_players:
		if not player.playing:
			target_player = player
			break
	target_player.stream = stream as AudioStream
	target_player.play()


## Joue une musique identifiée par son StringName. Avertit sans planter si inconnue ou absente.
func play_music(id: StringName) -> void:
	if not music_library.has(id):
		push_warning("AudioManager: musique inconnue '%s'" % String(id))
		return
	if id == _current_music_id and _music_player != null and _music_player.playing:
		return
	var path: String = String(music_library[id])
	if path.is_empty() or not ResourceLoader.exists(path):
		push_warning("AudioManager: ressource musique introuvable '%s' (%s)" % [String(id), path])
		return
	var stream: Resource = ResourceLoader.load(path)
	if not (stream is AudioStream):
		push_warning("AudioManager: ressource invalide pour musique '%s'" % String(id))
		return

	_ensure_players()
	_current_music_id = id
	_music_player.stream = stream as AudioStream
	_music_player.play()


func stop_music() -> void:
	_current_music_id = &""
	if _music_player != null:
		_music_player.stop()
