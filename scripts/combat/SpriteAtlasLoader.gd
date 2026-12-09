class_name SpriteAtlasLoader
extends RefCounted
## Chargeur d'atlas PNG + JSON vers SpriteFrames avec mise en cache.

static var _cache: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()


static func load_atlas(png_path: String, json_path: String = "") -> Dictionary:
	if png_path.is_empty():
		return _invalid_result()

	var resolved_json: String = json_path if not json_path.is_empty() else "%s.json" % png_path.get_basename()
	var cache_key: String = "%s|%s" % [png_path, resolved_json]
	if _cache.has(cache_key):
		return _cache[cache_key] as Dictionary

	if not FileAccess.file_exists(resolved_json):
		return _invalid_result()

	var texture: Texture2D = _load_texture(png_path)
	if texture == null:
		return _invalid_result()

	var json_text: String = FileAccess.get_file_as_string(resolved_json)
	var parser: JSON = JSON.new()
	if parser.parse(json_text) != OK:
		return _invalid_result()
	if not (parser.data is Dictionary):
		return _invalid_result()

	var root: Dictionary = parser.data as Dictionary
	var frame_size: Vector2i = _parse_vec2i(root.get("frame_size", [64, 64]), Vector2i(64, 64))
	var anchor: Vector2i = _parse_vec2i(root.get("anchor", [32, 60]), Vector2i(32, 60))
	var animations_raw: Variant = root.get("animations", {})
	if not (animations_raw is Dictionary) or frame_size.x <= 0 or frame_size.y <= 0:
		return _invalid_result()

	var animations: Dictionary = animations_raw as Dictionary
	var sprite_frames: SpriteFrames = SpriteFrames.new()
	if sprite_frames.has_animation(&"default") and not animations.has("default"):
		sprite_frames.remove_animation(&"default")

	var tex_w: int = texture.get_width()
	var tex_h: int = texture.get_height()

	for anim_key: Variant in animations.keys():
		var anim_name_str: String = String(anim_key)
		var entry_raw: Variant = animations[anim_key]
		if not (entry_raw is Dictionary):
			continue
		var entry: Dictionary = entry_raw as Dictionary
		var row: int = int(entry.get("row", 0))
		var frame_count: int = maxi(1, int(entry.get("frames", 1)))
		var fps: float = maxf(1.0, float(entry.get("fps", 8)))
		var loop: bool = bool(entry.get("loop", false))

		var anim_name: StringName = StringName(anim_name_str)
		if not sprite_frames.has_animation(anim_name):
			sprite_frames.add_animation(anim_name)
		sprite_frames.set_animation_speed(anim_name, fps)
		sprite_frames.set_animation_loop(anim_name, loop)

		for col: int in range(frame_count):
			var rx: int = col * frame_size.x
			var ry: int = row * frame_size.y
			if rx + frame_size.x > tex_w or ry + frame_size.y > tex_h:
				continue
			var atlas_tex: AtlasTexture = AtlasTexture.new()
			atlas_tex.atlas = texture
			atlas_tex.region = Rect2(float(rx), float(ry), float(frame_size.x), float(frame_size.y))
			sprite_frames.add_frame(anim_name, atlas_tex)

	var result: Dictionary = {
		"valid": sprite_frames.get_animation_names().size() > 0,
		"frames": sprite_frames,
		"frame_size": frame_size,
		"anchor": anchor,
	}
	_cache[cache_key] = result
	return result


static func load_sprite_frames(png_path: String, json_path: String = "") -> SpriteFrames:
	var atlas: Dictionary = load_atlas(png_path, json_path)
	if not bool(atlas.get("valid", false)):
		return null
	return atlas.get("frames") as SpriteFrames


static func _load_texture(png_path: String) -> Texture2D:
	if ResourceLoader.exists(png_path):
		var res: Resource = ResourceLoader.load(png_path)
		if res is Texture2D:
			return res as Texture2D
	if FileAccess.file_exists(png_path):
		var abs_path: String = ProjectSettings.globalize_path(png_path)
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


static func _parse_vec2i(raw: Variant, fallback: Vector2i) -> Vector2i:
	if raw is Array:
		var arr: Array = raw as Array
		if arr.size() >= 2:
			return Vector2i(int(arr[0]), int(arr[1]))
	return fallback


static func _invalid_result() -> Dictionary:
	return {
		"valid": false,
		"frames": null,
		"frame_size": Vector2i(64, 64),
		"anchor": Vector2i(32, 60),
	}
