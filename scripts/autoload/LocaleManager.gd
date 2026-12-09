extends Node
## Gestionnaire de localisation FR/EN via TranslationServer à partir de locale/strings.csv.
## Pas de class_name : ce script est enregistré comme autoload LocaleManager.

signal locale_changed(new_locale: String)

const SUPPORTED_LOCALES: PackedStringArray = ["fr", "en"]
const DEFAULT_LOCALE: String = "fr"
const CSV_PATH: String = "res://locale/strings.csv"

var current_locale: String = DEFAULT_LOCALE


func _ready() -> void:
	load_translations()
	var initial_locale: String = DEFAULT_LOCALE
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null:
		var saved_lang: Variant = game_state.get("language")
		if saved_lang is String and saved_lang in SUPPORTED_LOCALES:
			initial_locale = saved_lang
	set_locale(initial_locale)


## Charge les ressources .translation importées par Godot ou, à défaut, parse directement le CSV.
func load_translations() -> void:
	var missing_locales: Array[String] = []
	for loc: String in SUPPORTED_LOCALES:
		var res_path: String = "res://locale/strings.%s.translation" % loc
		if ResourceLoader.exists(res_path):
			var loaded: Resource = ResourceLoader.load(res_path)
			if loaded is Translation:
				TranslationServer.add_translation(loaded as Translation)
				continue
		missing_locales.append(loc)

	if not missing_locales.is_empty():
		_load_translations_from_csv(missing_locales)


func _load_translations_from_csv(locales_to_load: Array[String]) -> void:
	if not FileAccess.file_exists(CSV_PATH):
		push_warning("LocaleManager: fichier introuvable '%s'" % CSV_PATH)
		return

	var file: FileAccess = FileAccess.open(CSV_PATH, FileAccess.READ)
	if file == null:
		push_warning("LocaleManager: impossible d'ouvrir '%s'" % CSV_PATH)
		return

	var header: PackedStringArray = file.get_csv_line()
	if header.size() < 2:
		file.close()
		push_warning("LocaleManager: en-tête CSV invalide dans '%s'" % CSV_PATH)
		return

	var locale_columns: Dictionary = {}
	var translations: Dictionary = {}
	for i: int in range(1, header.size()):
		var loc: String = header[i].strip_edges()
		if loc in locales_to_load:
			locale_columns[i] = loc
			var tr_obj: Translation = Translation.new()
			tr_obj.locale = loc
			translations[loc] = tr_obj

	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.is_empty():
			continue
		var key: String = row[0].strip_edges()
		if key.is_empty():
			continue
		for col_idx: int in locale_columns.keys():
			if col_idx < row.size():
				var loc: String = String(locale_columns[col_idx])
				var tr_obj: Translation = translations[loc] as Translation
				tr_obj.add_message(StringName(key), row[col_idx])

	file.close()

	for loc: String in translations.keys():
		TranslationServer.add_translation(translations[loc] as Translation)


## Change la langue active ("fr" ou "en").
func set_locale(locale: String) -> bool:
	if not (locale in SUPPORTED_LOCALES):
		push_warning("LocaleManager: locale non supportée '%s'" % locale)
		return false
	current_locale = locale
	TranslationServer.set_locale(locale)
	locale_changed.emit(locale)
	return true


func get_locale() -> String:
	return current_locale


func translate_key(key: StringName) -> String:
	return TranslationServer.translate(key)
