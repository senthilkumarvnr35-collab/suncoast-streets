class_name CityTextures
extends RefCounted

## Generates crisp procedural StandardMaterial3D textures in memory so the
## project stays tiny (<1MB), loads instantly on mobile, and needs zero external assets.

static var _cache: Dictionary = {}

static func get_asphalt_mat() -> StandardMaterial3D:
	if _cache.has("asphalt"):
		return _cache["asphalt"]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 101
	for y in 128:
		for x in 128:
			var n := rng.randf_range(-0.04, 0.04)
			var c := Color(0.18 + n, 0.19 + n, 0.21 + n, 1.0)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.uv1_scale = Vector3(24.0, 24.0, 1.0)
	mat.roughness = 0.92
	_cache["asphalt"] = mat
	return mat

static func get_sidewalk_mat() -> StandardMaterial3D:
	if _cache.has("sidewalk"):
		return _cache["sidewalk"]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	for y in 128:
		for x in 128:
			var border := (x % 32 == 0 or y % 32 == 0)
			var n := rng.randf_range(-0.03, 0.03)
			var base := 0.56 if border else 0.72
			img.set_pixel(x, y, Color(base + n, base - 0.01 + n, base - 0.04 + n, 1.0))
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.uv1_scale = Vector3(12.0, 12.0, 1.0)
	mat.roughness = 0.88
	_cache["sidewalk"] = mat
	return mat

static func get_sand_mat() -> StandardMaterial3D:
	if _cache.has("sand"):
		return _cache["sand"]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	for y in 128:
		for x in 128:
			var wave := sin(float(y) * 0.25 + sin(float(x) * 0.12) * 2.0) * 0.03
			var n := rng.randf_range(-0.025, 0.025)
			img.set_pixel(x, y, Color(0.93 + wave + n, 0.82 + wave + n, 0.58 + n, 1.0))
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.uv1_scale = Vector3(10.0, 20.0, 1.0)
	mat.roughness = 0.96
	_cache["sand"] = mat
	return mat

static func get_water_mat() -> StandardMaterial3D:
	if _cache.has("water"):
		return _cache["water"]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var u := float(x) / 128.0 * TAU
			var v := float(y) / 128.0 * TAU
			var r := 0.5 + 0.5 * sin(u * 3.0 + cos(v * 2.0)) * cos(v * 3.0)
			var col := Color(0.05 + r * 0.08, 0.50 + r * 0.22, 0.72 + r * 0.20, 0.92)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.18
	mat.metallic = 0.12
	mat.uv1_scale = Vector3(12.0, 24.0, 1.0)
	_cache["water"] = mat
	return mat

static func get_facade_mat(style: String, base_col: Color, window_col: Color) -> StandardMaterial3D:
	var key := "facade_%s_%s" % [style, base_col.to_html(false)]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	for y in 128:
		for x in 128:
			var col := base_col
			if style == "glass":
				var mullion_x := (x % 16 < 2)
				var slab_y := (y % 20 < 4)
				if mullion_x or slab_y:
					col = base_col.darkened(0.28)
				else:
					var glint := float((x + y) % 32) / 180.0
					var shade := rng.randf_range(-0.02, 0.02)
					col = window_col.lightened(glint + shade)
			elif style == "apartment":
				var floor_y := y % 24
				var cell_x := x % 24
				if floor_y < 3:
					col = base_col.darkened(0.18)
				elif cell_x >= 5 and cell_x <= 18 and floor_y >= 6 and floor_y <= 18:
					col = window_col.darkened(0.08 if rng.randf() < 0.15 else 0.0)
				else:
					col = base_col.lightened(rng.randf_range(-0.03, 0.03))
			else: # shop / industrial
				var rib := sin(float(x) * 0.65) * 0.04
				col = base_col.lightened(rib)
				if y > 88 and (x % 32 >= 4 and x % 32 <= 28):
					col = window_col
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.roughness = 0.25 if style == "glass" else 0.78
	mat.metallic = 0.35 if style == "glass" else 0.05
	mat.uv1_scale = Vector3(2.0, 2.0, 1.0)
	_cache[key] = mat
	return mat

static func get_solid_mat(col: Color, rough: float = 0.75, metal: float = 0.0, emission_strength: float = 0.0) -> StandardMaterial3D:
	var key := "solid_%s_%.2f_%.2f_%.2f" % [col.to_html(false), rough, metal, emission_strength]
	if _cache.has(key):
		return _cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	if emission_strength > 0.0:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = emission_strength
	_cache[key] = mat
	return mat
