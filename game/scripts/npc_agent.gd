extends CharacterBody3D
class_name TrenchesNPC

var npc_id := ""
var display_name := "Resident"
var role := "Neighbor"
var trust := 30.0
var loyalty := 20.0
var grudge := 0.0
var suspicion := 10.0
var home_position := Vector3.ZERO
var phase := 0.0
var current_behavior := "ROUTINE"
var player_ref: Node3D

func configure(data: Dictionary, player: Node3D) -> void:
	npc_id = data["id"]
	display_name = data["name"]
	role = data["role"]
	trust = data["trust"]
	loyalty = data["loyalty"]
	grudge = data["grudge"]
	suspicion = data["suspicion"]
	home_position = data["position"]
	player_ref = player
	position = home_position
	_build_visual()

func _build_visual() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.65
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.82
	add_child(collision)
	var visual := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.32
	mesh.height = 1.62
	visual.mesh = mesh
	visual.position.y = 0.82
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.58, 0.43, 0.30) if npc_id == "rosa" else Color(0.29, 0.40, 0.34)
	visual.material_override = material
	add_child(visual)
	var label := Label3D.new()
	label.text = display_name
	label.position.y = 2.0
	label.font_size = 32
	label.pixel_size = 0.004
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color(1.0, 0.88, 0.62)
	add_child(label)

func _process(delta: float) -> void:
	phase += delta
	if not is_instance_valid(player_ref): return
	var distance := global_position.distance_to(player_ref.global_position)
	if distance < 9.0:
		current_behavior = _evaluate_behavior()
	else:
		current_behavior = "ROUTINE"
		var drift := Vector3(sin(phase * 0.45 + home_position.x) * 0.35, 0, cos(phase * 0.38) * 0.25)
		global_position = global_position.lerp(home_position + drift, delta * 0.35)

func _evaluate_behavior() -> String:
	if suspicion >= 80.0: return "WARY"
	if grudge >= 70.0 and loyalty < 30.0: return "CHALLENGE"
	if loyalty >= 70.0 and trust >= 50.0: return "HELPFUL"
	if trust < 15.0: return "DISTANT"
	return "NEUTRAL"

func react_to_choice(kind: String) -> void:
	match kind:
		"kind":
			trust = clamp(trust + 8.0, 0.0, 100.0)
			loyalty = clamp(loyalty + 3.0, 0.0, 100.0)
			grudge = clamp(grudge - 2.0, 0.0, 100.0)
		"aggressive":
			suspicion = clamp(suspicion + 10.0, 0.0, 100.0)
			grudge = clamp(grudge + 8.0, 0.0, 100.0)
		"neutral":
			trust = clamp(trust + 2.0, 0.0, 100.0)
