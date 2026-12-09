class_name CinemaArt
extends RefCounted
## AI-generated in-game art (v1.4.0): movie-looking textures baked into
## the world as real Godot textures on decal planes. This is the movie
## quality IN THE GAME ITSELF — art + light + behavior, not video.
## The four textures were generated from prompts (muse media pipeline),
## downscaled to 1024 px wide for the A17, and judged by eye before
## wiring: facade (warm taqueria storefront), mural (Frida-style wall),
## neon (TACOS sign — the text rendered correctly), skyline (Chicago
## at dusk, Willis Tower visible).
##
## Wiring: thin QuadMesh decals a few cm in front of the street-facing
## walls (the flattest surfaces the camera spends time on), an emissive
## neon sign, and two unshaded skyline matte backdrops at the ends of
## 26th St. No new lights, no new passes, no UV rework of the world
## builders — decals only. cast_shadow is OFF on every decal.
## A missing texture skips its piece silently (no crash, no placeholder).
## dress_street() is idempotent: rebuilding the world clears the old
## "CinemaArt" node first.
##
## Honest limits: character faces stay primitive — a texture cannot map
## onto the sphere heads cleanly, so no face art was attempted. The
## street/asphalt already uses real CC0 photo textures, which AI art
## would not beat. The decals dress the street-facing walls; the
## builders' real fronts (windows/doors) face the far side of the
## buildings, unchanged.

const TEX_DIR := "res://textures/"

static func ai_texture(kind: String) -> Texture2D:
	var path := TEX_DIR + "ai_" + kind + ".jpg"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D

static func _quad(parent: Node, pos: Vector3, rot_y: float, size: Vector2, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _flat_mat(tex: Texture2D, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = rough
	return m

static func _neon_mat(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.emission_enabled = true
	m.emission_texture = tex
	m.emission = Color(1, 1, 1)
	m.emission_energy_multiplier = 1.8
	m.roughness = 0.6
	return m

static func _skyline_mat(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	m.roughness = 1.0
	return m

## Dress 26th St with the AI art. root is the built world node.
## Returns {"placed": int, "missing": Array[String]}.
static func dress_street(root: Node) -> Dictionary:
	var placed := 0
	var missing: Array = []
	var old := root.get_node_or_null("CinemaArt")
	if old != null:
		old.queue_free()
	var holder := Node3D.new()
	holder.name = "CinemaArt"
	root.add_child(holder)

	# Storefront facades on the street-facing walls (face z=±7.0;
	# decals sit 7 cm proud). Width 10 keeps clear of the lamps at
	# x=-80/-40 (north) and the tree at x=-65.
	var facade := ai_texture("facade")
	if facade == null:
		missing.append("facade")
	else:
		var fm := _flat_mat(facade)
		_quad(holder, Vector3(-59, 2.3, -6.93), 0.0, Vector2(10, 4.6), fm)
		_quad(holder, Vector3(-86, 2.3, -6.93), 0.0, Vector2(10, 4.6), fm)
		_quad(holder, Vector3(-77, 2.3, 6.93), PI, Vector2(10, 4.6), fm)
		placed += 3

	# Mural on the existing mural wall (60, 2, -8.5; face at -8.35).
	# The player's paintable tag quad sits at -8.3, in front of this.
	var mural := ai_texture("mural")
	if mural == null:
		missing.append("mural")
	else:
		_quad(holder, Vector3(60, 2.0, -8.32), 0.0, Vector2(7.5, 3.5), _flat_mat(mural))
		placed += 1

	# Neon TACOS sign above the taqueria's street wall, emissive so it
	# glows at night with no new light.
	var neon := ai_texture("neon")
	if neon == null:
		missing.append("neon")
	else:
		_quad(holder, Vector3(-59, 4.9, -6.93), 0.0, Vector2(5, 3.3), _neon_mat(neon))
		placed += 1

	# Skyline matte backdrops past the ends of 26th St, unshaded and
	# unfogged so they read as a distant city, not a wall.
	var skyline := ai_texture("skyline")
	if skyline == null:
		missing.append("skyline")
	else:
		var sm := _skyline_mat(skyline)
		_quad(holder, Vector3(112, 8, 0), -PI / 2.0, Vector2(90, 18), sm)
		_quad(holder, Vector3(-112, 8, 0), PI / 2.0, Vector2(90, 18), sm)
		placed += 2

	return {"placed": placed, "missing": missing}
