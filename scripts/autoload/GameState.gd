extends Node
## État global du jeu et persistance (langue, difficulté, record de Survie, Ryō).
## Pas de class_name : ce script est enregistré comme autoload GameState.

const DEFAULT_SAVE_PATH: String = "user://save_data.json"
const DEFAULT_LANGUAGE: String = "fr"
const DEFAULT_DIFFICULTY: String = "normal"
const DEFAULT_SURVIVAL_RECORD: int = 0
const DEFAULT_RYO: int = 0

const VALID_LANGUAGES: PackedStringArray = ["fr", "en"]
const VALID_DIFFICULTIES: PackedStringArray = ["easy", "normal", "hard", "very_hard"]

var save_path: String = DEFAULT_SAVE_PATH
var language: String = DEFAULT_LANGUAGE
var difficulty: String = DEFAULT_DIFFICULTY
var record_survie: int = DEFAULT_SURVIVAL_RECORD
var ryo: int = DEFAULT_RYO

## Réglages du prochain combat (non sauvegardés) : slots contrôlés par l'IA.
## Rempli par le menu principal, relu par Battle (et donc conservé pour la revanche).
var match_ai_slots: Array[bool] = [false, false]


func _ready() -> void:
	load_data()


## Réinitialise les valeurs de sauvegarde aux valeurs par défaut.
func reset_defaults() -> void:
	language = DEFAULT_LANGUAGE
	difficulty = DEFAULT_DIFFICULTY
	record_survie = DEFAULT_SURVIVAL_RECORD
	ryo = DEFAULT_RYO


## Charge les données depuis le fichier JSON. Retourne false et applique les défauts si absent ou corrompu.
func load_data(path: String = "") -> bool:
	reset_defaults()
	var target_path: String = save_path if path.is_empty() else path
	if not FileAccess.file_exists(target_path):
		return false

	var file: FileAccess = FileAccess.open(target_path, FileAccess.READ)
	if file == null:
		push_warning("GameState: impossible d'ouvrir '%s'" % target_path)
		return false

	var content: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	var parse_err: Error = json.parse(content)
	if parse_err != OK:
		push_warning("GameState: sauvegarde corrompue (%s), défauts appliqués" % json.get_error_message())
		return false

	if typeof(json.data) != TYPE_DICTIONARY:
		push_warning("GameState: format racine invalide, défauts appliqués")
		return false

	var data: Dictionary = json.data
	var raw_lang: Variant = data.get("language", DEFAULT_LANGUAGE)
	if raw_lang is String and raw_lang in VALID_LANGUAGES:
		language = raw_lang

	var raw_diff: Variant = data.get("difficulty", DEFAULT_DIFFICULTY)
	if raw_diff is String and raw_diff in VALID_DIFFICULTIES:
		difficulty = raw_diff

	var raw_record: Variant = data.get("record_survie", DEFAULT_SURVIVAL_RECORD)
	if raw_record is int or raw_record is float:
		record_survie = maxi(0, int(raw_record))

	var raw_ryo: Variant = data.get("ryo", DEFAULT_RYO)
	if raw_ryo is int or raw_ryo is float:
		ryo = maxi(0, int(raw_ryo))

	return true


## Sauvegarde les données actuelles en JSON.
func save_data(path: String = "") -> bool:
	var target_path: String = save_path if path.is_empty() else path
	var file: FileAccess = FileAccess.open(target_path, FileAccess.WRITE)
	if file == null:
		push_warning("GameState: impossible d'écrire '%s'" % target_path)
		return false

	file.store_string(JSON.stringify(to_dict(), "\t"))
	file.close()
	return true


func to_dict() -> Dictionary:
	return {
		"language": language,
		"difficulty": difficulty,
		"record_survie": record_survie,
		"ryo": ryo,
	}
