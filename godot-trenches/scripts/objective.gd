class_name TrenchObjective
extends Node3D
# v1.3 objective marker for the guided first mission (and any later stage with a place).
# A gold light-shaft beacon + bobbing chevron at the target, distance in metres, and an
# on-screen edge arrow when the target is behind or off screen. Cheap: 2 unshaded meshes,
# updated 5x per second, hidden on the Survival tier only if the player turns it off.

const STEPS: = {
	0: {"text": "Walk to the Little Village Arch", "target": "gate"},
	1: {"text": "The payphone by the station is ringing — answer it", "target": "payphone"},
	2: {"text": "Find Rosa at Taqueria El Sol. She has work.", "target": "npc:rosa"},
	3: {"text": "Talk to Rosa again to get paid", "target": "npc:rosa"},
	4: {"text": "Buy Work Boots at Botas Norte ($45)", "target": "enter_botas"},
	5: {"text": "Save your game: MENU → Save", "target": ""},
}

var main: Node = null
var _beam: MeshInstance3D
var _chev: MeshInstance3D
var _t: = 0.0
var _poll: = 0.0
var target_pos: = Vector3.ZERO
var has_target: = false
var text: = ""
var distance: = -1.0

func _ready() -> void:
	var mat: = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.78, 0.2, 0.28)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	var cyl: = CylinderMesh.new()
	cyl.top_radius = 0.35
	cyl.bottom_radius = 0.55
	cyl.height = 24.0
	cyl.radial_segments = 10
	cyl.rings = 1
	_beam = MeshInstance3D.new()
	_beam.mesh = cyl
	_beam.material_override = mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.position = Vector3(0, 12, 0)
	add_child(_beam)
	var cm: = StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.albedo_color = Color(1.0, 0.82, 0.25)
	var pm: = PrismMesh.new()
	pm.size = Vector3(1.0, 0.8, 0.2)
	_chev = MeshInstance3D.new()
	_chev.mesh = pm
	_chev.material_override = cm
	_chev.rotation = Vector3(PI, 0, 0)
	_chev.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_chev)
	visible = false

static func step_for(stage: int) -> Dictionary:
	return STEPS.get(stage, {})

func resolve_target(stage: int) -> Dictionary:
	var st: = step_for(stage)
	if st.is_empty():
		var info: = Missions.stage_info(stage)
		return {"text": String(info.get("title", "")), "has": false}
	var tgt: = String(st["target"])
	if tgt == "" or main == null:
		return {"text": String(st["text"]), "has": false}
	if tgt.begins_with("npc:"):
		var nid: = tgt.substr(4)
		for n in main.npcs:
			if is_instance_valid(n) and String(n.npc_id) == nid:
				return {"text": String(st["text"]), "has": true, "pos": n.global_position}
		tgt = "enter_taqueria"
	if main.player_node != null:
		for it in main.player_node.interactables:
			if String(it.get("id", "")) == tgt:
				return {"text": String(st["text"]), "has": true, "pos": it["pos"]}
	return {"text": String(st["text"]), "has": false}

func _process(delta: float) -> void:
	_t += delta
	if visible:
		_chev.position = Vector3(0, 3.2 + sin(_t * 2.4) * 0.25, 0)
		_chev.rotation.y = _t * 1.5
	_poll -= delta
	if _poll > 0.0 or main == null or main.player_node == null:
		return
	_poll = 0.2
	var c: = Game.active_char()
	var r: = resolve_target(int(c.get("mission_stage", 0)))
	text = String(r["text"])
	has_target = bool(r["has"])
	if has_target:
		target_pos = r["pos"]
		global_position = Vector3(target_pos.x, 0.0, target_pos.z)
		distance = main.player_node.global_position.distance_to(target_pos)
		visible = distance > 3.0
	else:
		distance = -1.0
		visible = false
