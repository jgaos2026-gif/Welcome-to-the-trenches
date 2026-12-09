class_name TrenchWildlife
extends Node3D
## Wildlife (the encyclopedia: living Chicago). Pigeons, rats, and the
## block's stray dog. Visual-only movers — no collision, no combat.
## Random walk; flees from the player within 6m. The dog follows the
## player when fed (world["dog"]["following"]) and growls when cops or
## rivals are close (main checks the distance and toasts).

var kind := "pigeon"  # pigeon / rat / dog
var walk_target := Vector3.ZERO
var walk_speed := 1.0
var _retarget := 0.0
var _anim := 0.0
var _body: MeshInstance3D

func setup(p_kind: String, pos: Vector3) -> void:
	kind = p_kind
	global_position = pos
	match kind:
		"pigeon":
			walk_speed = 1.5
		"rat":
			walk_speed = 2.5
		"dog":
			walk_speed = 2.0
	_build_mesh()

func _build_mesh() -> void:
	_body = MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	match kind:
		"pigeon":
			mat.albedo_color = Color(0.5, 0.5, 0.55)
			var sm := SphereMesh.new()
			sm.radius = 0.15
			sm.height = 0.3
			_body.mesh = sm
			_body.position = Vector3(0, 0.15, 0)
		"rat":
			mat.albedo_color = Color(0.35, 0.3, 0.28)
			var cm := CapsuleMesh.new()
			cm.radius = 0.08
			cm.height = 0.4
			_body.mesh = cm
			_body.rotation_degrees = Vector3(90, 0, 0)
			_body.position = Vector3(0, 0.08, 0)
		"dog":
			mat.albedo_color = Color(0.55, 0.4, 0.25)
			var bm := BoxMesh.new()
			bm.size = Vector3(0.4, 0.35, 0.9)
			_body.mesh = bm
			_body.position = Vector3(0, 0.35, 0)
			# Head + ears + tail.
			var head := MeshInstance3D.new()
			var hm := BoxMesh.new()
			hm.size = Vector3(0.3, 0.3, 0.35)
			head.mesh = hm
			head.material_override = mat
			head.position = Vector3(0, 0.45, 0.55)
			add_child(head)
			var tail := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(0.08, 0.08, 0.4)
			tail.mesh = tm
			tail.material_override = mat
			tail.position = Vector3(0, 0.45, -0.6)
			tail.rotation_degrees = Vector3(-30, 0, 0)
			add_child(tail)
	_body.material_override = mat
	add_child(_body)

func _process(delta: float) -> void:
	_anim += delta
	var player: Node3D = get_tree().current_scene.get("player_node") if get_tree().current_scene != null else null
	if kind == "dog" and bool(Game.world.get("dog", {}).get("following", false)) and player != null:
		# The stray follows the player (fed) — a loyal shadow.
		var to_p: Vector3 = player.global_position - global_position
		to_p.y = 0.0
		if to_p.length() > 2.0:
			_walk_toward(player.global_position, delta)
		return
	_retarget -= delta
	if player != null:
		var d := player.global_position.distance_to(global_position)
		if d < 6.0:
			# Flee from the player.
			var away := (global_position - player.global_position).normalized()
			_walk_toward(global_position + away * 10.0, delta * 2.0)
			return
	if _retarget <= 0.0 or global_position.distance_to(walk_target) < 0.5:
		_retarget = randf_range(3.0, 8.0)
		walk_target = global_position + Vector3(randf_range(-10, 10), 0, randf_range(-10, 10))
	_walk_toward(walk_target, delta)

func _walk_toward(target: Vector3, delta: float) -> void:
	var dir: Vector3 = target - global_position
	dir.y = 0.0
	if dir.length() < 0.3:
		return
	dir = dir.normalized()
	global_position += dir * walk_speed * delta
	rotation.y = atan2(-dir.x, -dir.z)
	if _body != null:
		_body.position.y = (0.15 if kind == "pigeon" else (0.08 if kind == "rat" else 0.35)) + absf(sin(_anim * 8.0)) * 0.03
