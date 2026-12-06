extends Node3D
class_name TrenchesEasterEggManager

const EGG_DATA: Array[Dictionary] = [
	{"id":"cassette_26th","title":"The 26th Street Mixtape","clue":"A cassette left beside the payphone.","position":Vector3(1.8, 0.35, -5.8)},
	{"id":"arch_coin","title":"The Arch Penny","clue":"A lucky penny tucked by the Village Arch.","position":Vector3(-33.0, 0.35, -2.5)},
	{"id":"rosa_recipe","title":"Rosa's Recipe Card","clue":"A handwritten recipe near the taqueria awning.","position":Vector3(8.0, 0.35, -12.5)},
	{"id":"johnson_photo","title":"Old Block Photograph","clue":"A photograph near Mr. Johnson's bench.","position":Vector3(-8.8, 0.35, 12.0)},
	{"id":"tony_sparkplug","title":"Tony's Lucky Spark Plug","clue":"A polished spark plug outside the garage.","position":Vector3(29.5, 0.35, -12.5)},
	{"id":"nia_chalk","title":"Nia's Chalk Sketch","clue":"A chalk drawing near the community wall.","position":Vector3(-27.0, 0.35, 12.0)},
	{"id":"blue_transfer","title":"Blue Line Transfer","clue":"An old transit transfer caught by a curb.","position":Vector3(-19.0, 0.35, -7.5)},
	{"id":"corner_token","title":"Corner Store Token","clue":"A brass token outside the corner store.","position":Vector3(-7.0, 0.35, 12.5)},
	{"id":"gym_wristband","title":"Golden Gym Wristband","clue":"A worn wristband by the gym entrance.","position":Vector3(13.0, 0.35, 12.5)},
	{"id":"church_bell","title":"St. Agnes Bell Charm","clue":"A tiny bell charm near the church steps.","position":Vector3(31.0, 0.35, 12.5)},
	{"id":"tree_marble","title":"Summer Marble","clue":"A glass marble under the west-side tree.","position":Vector3(-24.0, 0.35, 9.5)},
	{"id":"bus_schedule","title":"Folded Bus Schedule","clue":"A folded schedule near the north sidewalk.","position":Vector3(-2.0, 0.35, -11.0)},
	{"id":"lost_key","title":"Mystery House Key","clue":"A key beside the south curb.","position":Vector3(20.0, 0.35, 10.8)},
	{"id":"photo_negative","title":"Photo Negative","clue":"A camera negative by the laundromat.","position":Vector3(-28.0, 0.35, -12.5)},
	{"id":"paper_crane","title":"Paper Crane","clue":"A folded crane near the community building.","position":Vector3(-33.0, 0.35, 12.5)},
	{"id":"toy_sedan","title":"Pocket-Sized Sedan","clue":"A tiny toy car near the parking space.","position":Vector3(5.0, 0.35, 7.0)},
	{"id":"poetry_page","title":"Six Lines of Summer","clue":"A handwritten poem near a streetlight.","position":Vector3(15.0, 0.35, -6.0)},
	{"id":"game_token","title":"Arcade Token","clue":"An arcade token near the east end of the block.","position":Vector3(37.0, 0.35, 4.0)},
	{"id":"polaroid_2015","title":"Summer 2015 Polaroid","clue":"A faded instant photo near the south trees.","position":Vector3(34.0, 0.35, 12.0)},
	{"id":"golden_thread","title":"Golden Thread","clue":"The final keepsake, hidden near the middle of 26th Street.","position":Vector3(0.0, 0.35, 5.8)}
]

var discovered: Array[String] = []

func _ready() -> void:
	for data in EGG_DATA:
		var egg := Node3D.new()
		egg.name = "EasterEgg_" + str(data["id"])
		egg.position = data["position"]
		egg.set_meta("easter_egg_id", data["id"])
		egg.set_meta("easter_egg_title", data["title"])
		egg.set_meta("easter_egg_clue", data["clue"])
		var mesh_instance := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.17
		mesh.height = 0.34
		mesh_instance.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.92, 0.64, 0.22)
		material.metallic = 0.55
		material.roughness = 0.22
		material.emission_enabled = true
		material.emission = Color(0.42, 0.19, 0.035)
		mesh_instance.material_override = material
		egg.add_child(mesh_instance)
		var label := Label3D.new()
		label.text = str(data["title"])
		label.position.y = 0.42
		label.font_size = 22
		label.pixel_size = 0.004
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = Color(1.0, 0.86, 0.58)
		label.visible = false
		egg.add_child(label)
		add_child(egg)

func find_nearby(origin: Vector3, max_distance: float) -> Node3D:
	var nearest: Node3D = null
	var best := max_distance
	for egg in get_children():
		if not is_instance_valid(egg) or not egg.has_meta("easter_egg_id"):
			continue
		if discovered.has(str(egg.get_meta("easter_egg_id"))):
			continue
		var distance := origin.distance_to(egg.global_position)
		var label := egg.get_child(1) as Label3D
		if is_instance_valid(label):
			label.visible = distance < 5.0
		if distance < best:
			best = distance
			nearest = egg
	return nearest

func discover(egg: Node3D) -> Dictionary:
	if not is_instance_valid(egg) or not egg.has_meta("easter_egg_id"):
		return {}
	var egg_id := str(egg.get_meta("easter_egg_id"))
	if discovered.has(egg_id):
		return {}
	discovered.append(egg_id)
	egg.visible = false
	return {
		"id": egg_id,
		"title": str(egg.get_meta("easter_egg_title")),
		"clue": str(egg.get_meta("easter_egg_clue")),
		"reward": 5.0,
		"found_count": discovered.size()
	}

func get_discovered_ids() -> Array[String]:
	return discovered.duplicate()

func restore_discovered(ids: Variant) -> void:
	if not ids is Array:
		return
	discovered.clear()
	for value in ids:
		var egg_id := str(value)
		if _is_known_id(egg_id) and not discovered.has(egg_id):
			discovered.append(egg_id)
	for egg in get_children():
		if egg.has_meta("easter_egg_id") and discovered.has(str(egg.get_meta("easter_egg_id"))):
			egg.visible = false

func _is_known_id(egg_id: String) -> bool:
	for data in EGG_DATA:
		if str(data["id"]) == egg_id:
			return true
	return false
