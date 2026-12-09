class_name Textures
extends RefCounted
## Surfaces for Welcome to the Trenches.
## Real CC0 photo textures (Poly Haven, 1k JPG, diffuse + roughness) are used
## when present under res://textures/ — see textures/CREDITS.md.
## If a CC0 file is missing, the procedural texture generated in code is the
## fallback, so the game still runs. Honest note: these are photographs of
## real surfaces on simple geometry, not a photo-real renderer — the game aims
## for a believable dusk-lit 26th Street, and says so.

const CC0_DIR := "res://textures/"

static func _cc0(name: String) -> Texture2D:
	var path := CC0_DIR + name + "_diffuse_1k.jpg"
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t != null:
			return t
	return null

static func _cc0_rough(name: String) -> Texture2D:
	var path := CC0_DIR + name + "_rough_1k.jpg"
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t != null:
			return t
	return null

## Roughness map for a CC0 surface ("asphalt_01", "brick_wall_001", ...).
## Returns null when the file is missing — callers treat null as "no map".
static func rough_map(cc0_name: String) -> Texture2D:
	return _cc0_rough(cc0_name)

static func _noise_image(size: int, base: Color, variance: float, seed_val: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = 0.08
	noise.fractal_octaves = 3
	for y in range(size):
		for x in range(size):
			var n := noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var v := clampf(1.0 - variance + n * variance * 2.0, 0.0, 1.6)
			img.set_pixel(x, y, Color(base.r * v, base.g * v, base.b * v, 1.0))
	return img

static func _to_texture(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)

static func asphalt() -> Texture2D:
	var cc := _cc0("asphalt_01")
	if cc != null:
		return cc
	var img := _noise_image(256, Color(0.20, 0.20, 0.23), 0.35, 11)
	# Speckle: light aggregate dots.
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in range(2500):
		var x := rng.randi_range(0, 255)
		var y := rng.randi_range(0, 255)
		var g := rng.randf_range(0.30, 0.55)
		img.set_pixel(x, y, Color(g, g, g * 1.05, 1.0))
	# Faint cracks.
	for i in range(6):
		var x := rng.randi_range(0, 255)
		var y := rng.randi_range(0, 255)
		for j in range(40):
			if x >= 0 and x < 256 and y >= 0 and y < 256:
				img.set_pixel(x, y, Color(0.07, 0.07, 0.08, 1.0))
			x += rng.randi_range(-1, 1)
			y += 1
	return _to_texture(img)

static func concrete() -> Texture2D:
	var cc := _cc0("concrete_pavement")
	if cc != null:
		return cc
	var img := _noise_image(256, Color(0.58, 0.56, 0.52), 0.25, 21)
	var rng := RandomNumberGenerator.new()
	rng.seed = 22
	# Expansion joints every 64 px.
	for i in range(0, 256, 64):
		for j in range(256):
			img.set_pixel(i, j, Color(0.35, 0.34, 0.32, 1.0))
			img.set_pixel(j, i, Color(0.35, 0.34, 0.32, 1.0))
	return _to_texture(img)

static func brick(base: Color) -> Texture2D:
	var cc := _cc0("brick_wall_001")
	if cc != null:
		return cc
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var mortar := Color(0.62, 0.58, 0.52)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var bh := 16
	var bw := 42
	var row := 0
	var y := 0
	while y < 256:
		var offset := (bw / 2) if row % 2 == 1 else 0
		var x := -offset
		while x < 256:
			var v := rng.randf_range(0.85, 1.15)
			var c := Color(clampf(base.r * v, 0.0, 1.0), clampf(base.g * v, 0.0, 1.0), clampf(base.b * v, 0.0, 1.0), 1.0)
			for yy in range(y + 1, mini(y + bh - 1, 256)):
				for xx in range(maxi(x + 1, 0), mini(x + bw - 1, 256)):
					img.set_pixel(xx, yy, c)
			x += bw
		y += bh
		row += 1
	# Mortar background where no brick was drawn (Image.create starts transparent).
	for yy in range(256):
		for xx in range(256):
			if img.get_pixel(xx, yy).a == 0.0:
				img.set_pixel(xx, yy, mortar)
	return _to_texture(img)

static func wood() -> Texture2D:
	var cc := _cc0("dark_wooden_planks")
	if cc != null:
		return cc
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var pw := 32
	for p in range(8):
		var base := Color(rng.randf_range(0.45, 0.60), rng.randf_range(0.30, 0.40), rng.randf_range(0.16, 0.24))
		for y in range(256):
			for x in range(p * pw, (p + 1) * pw):
				var grain := 0.9 + 0.1 * sin(float(y) * 0.15 + float(p) * 2.0)
				img.set_pixel(x, y, Color(base.r * grain, base.g * grain, base.b * grain, 1.0))
		for y in range(256):
			img.set_pixel(p * pw, y, Color(0.20, 0.14, 0.08, 1.0))
	return _to_texture(img)

static func stucco(base: Color) -> Texture2D:
	var cc := _cc0("beige_wall_001")
	if cc != null:
		return cc
	return _to_texture(_noise_image(256, base, 0.30, 51))

## Second red-brick variant (brick_wall_02, CC0). Falls back to the
## procedural brick in the same red-brown family when the file is missing.
static func brick2() -> Texture2D:
	var cc := _cc0("brick_wall_02")
	if cc != null:
		return cc
	return brick(Color(0.55, 0.36, 0.25))

## Painted brick (painted_brick, CC0) — shopfronts painted over old brick.
## Falls back to procedural brick in a pale painted tone.
static func painted_brick() -> Texture2D:
	var cc := _cc0("painted_brick")
	if cc != null:
		return cc
	return brick(Color(0.78, 0.74, 0.68))

## Bare concrete wall (concrete_wall_001, CC0) — jail, auto shops, the
## Pink Line structure. Falls back to procedural concrete.
static func concrete_wall() -> Texture2D:
	var cc := _cc0("concrete_wall_001")
	if cc != null:
		return cc
	return concrete()

## Rough white plaster (white_plaster_rough_01, CC0) — church, apartments.
## Falls back to procedural stucco in a warm white.
static func plaster() -> Texture2D:
	var cc := _cc0("white_plaster_rough_01")
	if cc != null:
		return cc
	return stucco(Color(0.88, 0.85, 0.78))

static var _wet_asphalt_mats := {}

## Wet / glossy asphalt: dark, low roughness with noise variation, a
## normal map for puddle shimmer, and clearcoat so the street catches the
## golden-hour sun and the lamps. All StandardMaterial3D features the
## GL Compatibility renderer supports — no SSR, no desktop-only passes.
static func wet_asphalt_mat(uv_scale: Vector3 = Vector3(50, 2, 1)) -> StandardMaterial3D:
	var key := str(uv_scale)
	if _wet_asphalt_mats.has(key):
		return _wet_asphalt_mats[key]
	var mat := StandardMaterial3D.new()
	var diffuse := _cc0("asphalt_01")
	if diffuse != null:
		mat.albedo_texture = diffuse
	else:
		mat.albedo_texture = asphalt()
	mat.uv1_scale = uv_scale
	# v1.3.0 night-read lift: albedo 0.55 -> 0.62. The street surface
	# itself was swallowing the raised ambient at night; roughness /
	# clearcoat (0.18 / 0.55) are untouched, so the wet look survives.
	mat.albedo_color = Color(0.62, 0.63, 0.68)
	mat.metallic = 0.05
	# v1.2.1 UE5-look: wetter street — lower roughness + stronger
	# clearcoat so the asphalt reads as filmic wet tarmac under the
	# golden-hour sun and the lamps (still GL Compatibility-safe).
	mat.roughness = 0.18
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.06
	noise.seed = 7
	var rough_tex := NoiseTexture2D.new()
	rough_tex.noise = noise
	rough_tex.seamless = true
	mat.roughness_texture = rough_tex
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	var normal_tex := NoiseTexture2D.new()
	normal_tex.noise = noise
	normal_tex.seamless = true
	normal_tex.as_normal_map = true
	normal_tex.bump_strength = 0.35
	mat.normal_enabled = true
	mat.normal_texture = normal_tex
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.55
	mat.clearcoat_roughness = 0.15
	_wet_asphalt_mats[key] = mat
	return mat

static var _car_paint_mats := {}
static var _glass_mat: StandardMaterial3D = null
static var _metal_mat: StandardMaterial3D = null

## Transparent glass for cabins, windshields and storefronts.
static func glass_mat() -> StandardMaterial3D:
	if _glass_mat == null:
		_glass_mat = StandardMaterial3D.new()
		_glass_mat.albedo_color = Color(0.75, 0.85, 0.95, 0.6)
		_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass_mat.metallic = 0.15
		_glass_mat.roughness = 0.05
		_glass_mat.clearcoat_enabled = true
		_glass_mat.clearcoat = 0.9
	return _glass_mat

## Bare metal for rims, props, skids, railings.
static func metal_mat() -> StandardMaterial3D:
	if _metal_mat == null:
		_metal_mat = StandardMaterial3D.new()
		_metal_mat.albedo_color = Color(0.55, 0.56, 0.60)
		_metal_mat.metallic = 0.9
		_metal_mat.roughness = 0.25
	return _metal_mat

## Rain wetness (0 = dry, 1 = raining): the cached wet-asphalt mats get
## glossier while it rains and dry out after.
static func set_rain_wetness(wetness: float) -> void:
	for key in _wet_asphalt_mats:
		var mat: StandardMaterial3D = _wet_asphalt_mats[key]
		mat.roughness = lerpf(0.18, 0.08, wetness)
		mat.clearcoat = lerpf(0.55, 0.8, wetness)

## Automotive clearcoat paint for vehicles and props.
static func car_paint_mat(paint_color: Color) -> StandardMaterial3D:
	var key := str(paint_color)
	if _car_paint_mats.has(key):
		return _car_paint_mats[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = paint_color
	# v1.2.1 UE5-look: deeper filmic paint — more metal, less haze.
	mat.metallic = 0.85
	mat.roughness = 0.15
	mat.clearcoat_enabled = true
	mat.clearcoat = 1.0
	mat.clearcoat_roughness = 0.06
	_car_paint_mats[key] = mat
	return mat
