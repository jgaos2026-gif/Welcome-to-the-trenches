class_name BctGovernor
extends Node
# v1.3 BCT Adaptive Runtime governor. WORKLOAD governor only: it measures, then sheds or
# restores visual workload in tiers. It cannot create capacity.
# Signals actually measured: frame time (process delta + the viewport's measured CPU/GPU
# render time when the driver reports it) and memory (static memory in use).
# Thermal and battery: Godot 4.3 exposes no thermal or battery API on Android, so both are
# reported as "unavailable" — never invented.
# Tiers: Ultra / High / Balanced / Survival. Phones start on Balanced at a 30 fps cap.

signal tier_changed(tier: String)

const TIERS: = ["survival", "balanced", "high", "ultra"]
const BUDGET_MS: = 33.3          # 30 fps target on A17-class hardware
const WINDOW_S: = 2.0
const DOWN_WINDOWS: = 2          # 2 bad windows in a row (~4 s) -> step down
const UP_WINDOWS: = 6            # 6 good windows in a row (~12 s) -> step up
const MEM_LIMIT_MB: = 1400.0     # static memory above this -> step down

static func tier_settings(tier: String) -> Dictionary:
	match tier:
		"ultra":
			return {"shadows": true, "shadow_dist": 70.0, "shadow_splits": 2, "vis_mult": 1.25, "crowd": 40, "post_fx": true, "grain": true, "normal_maps": true, "fake_ao": true, "sway": true, "render_scale": 1.0, "msaa": 1}
		"high":
			return {"shadows": true, "shadow_dist": 55.0, "shadow_splits": 2, "vis_mult": 1.0, "crowd": 32, "post_fx": true, "grain": true, "normal_maps": true, "fake_ao": true, "sway": true, "render_scale": 1.0, "msaa": 0}
		"balanced":
			return {"shadows": true, "shadow_dist": 35.0, "shadow_splits": 1, "vis_mult": 0.8, "crowd": 22, "post_fx": false, "grain": false, "normal_maps": true, "fake_ao": true, "sway": true, "render_scale": 1.0, "msaa": 0}
		_:
			return {"shadows": true, "shadow_dist": 15.0, "shadow_splits": 1, "vis_mult": 0.6, "crowd": 12, "post_fx": false, "grain": false, "normal_maps": false, "fake_ao": false, "sway": false, "render_scale": 0.8, "msaa": 0}

static func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android")

static func default_tier() -> String:
	return "balanced" if is_mobile() else "high"

var tier: = "high"
var auto: = true
var sun: DirectionalLight3D = null
var main_node: Node = null
var _acc: = 0.0
var _frames: = 0
var _sum_ms: = 0.0
var _worst_ms: = 0.0
var _bad: = 0
var _good: = 0
var last_avg_ms: = 0.0
var last_worst_ms: = 0.0
var last_work_ms: = -1.0
var changes: Array = []
var _measuring: = false
const MIN_DWELL_MS: = 20000      # auto switches at most once per 20 s (hysteresis on top of the window counts)
var _shadow_tw: Tween = null

func _ready() -> void:
	var s: String = String(Game.settings.get("gfx_tier", "auto"))
	auto = s == "auto"
	tier = default_tier() if auto else s
	if is_mobile():
		Engine.max_fps = 30
	var vp: = get_viewport()
	if vp != null:
		RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
		_measuring = true
	call_deferred("apply_tier")

func set_manual(t: String) -> void:
	if t == "auto":
		auto = true
		Game.settings["gfx_tier"] = "auto"
		return
	if t in TIERS:
		auto = false
		Game.settings["gfx_tier"] = t
		set_tier(t, "manual")

func set_tier(t: String, reason: String) -> void:
	if not (t in TIERS) or t == tier:
		return
	changes.append({"from": tier, "to": t, "reason": reason, "msec": Time.get_ticks_msec()})
	tier = t
	apply_tier()
	tier_changed.emit(tier)

# Shadows fade in/out over ~0.8 s instead of popping on the frame the tier changes.
func _blend_shadows(on: bool) -> void:
	if _shadow_tw != null and _shadow_tw.is_valid():
		_shadow_tw.kill()
	if not is_inside_tree():
		sun.shadow_enabled = on
		sun.shadow_opacity = 1.0
		return
	if on and not sun.shadow_enabled:
		sun.shadow_opacity = 0.0
		sun.shadow_enabled = true
		_shadow_tw = create_tween()
		_shadow_tw.tween_property(sun, "shadow_opacity", 1.0, 0.8)
	elif not on and sun.shadow_enabled:
		_shadow_tw = create_tween()
		_shadow_tw.tween_property(sun, "shadow_opacity", 0.0, 0.8)
		_shadow_tw.tween_callback(func() -> void: sun.shadow_enabled = false; sun.shadow_opacity = 1.0)

func step(dir: int, reason: String) -> void:
	if reason != "manual" and not changes.is_empty() and Time.get_ticks_msec() - int(changes[-1]["msec"]) < MIN_DWELL_MS:
		return
	var i: = TIERS.find(tier)
	var j: = clampi(i + dir, 0, TIERS.size() - 1)
	if j != i:
		set_tier(TIERS[j], reason)

func settings() -> Dictionary:
	return tier_settings(tier)

func apply_tier() -> void:
	var st: = settings()
	if sun != null:
		_blend_shadows(bool(st["shadows"]))
		var sd: = maxf(10.0, float(st["shadow_dist"]))
		if is_inside_tree() and sun.shadow_enabled:
			create_tween().tween_property(sun, "directional_shadow_max_distance", sd, 1.5)
		else:
			sun.directional_shadow_max_distance = sd
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if int(st["shadow_splits"]) >= 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	TrenchesPerfLOD.range_mult = float(st["vis_mult"])
	if main_node != null and main_node.is_inside_tree():
		TrenchesPerfLOD.rescale_tree(main_node)
	TrenchRealism.set_normal_maps(bool(st["normal_maps"]))
	TrenchRealism.set_fake_ao(bool(st["fake_ao"]))
	var vp: = get_viewport()
	if vp != null:
		vp.scaling_3d_scale = float(st["render_scale"])
	if main_node != null and main_node.has_method("apply_crowd_cap"):
		main_node.apply_crowd_cap(int(st["crowd"]))
	if main_node != null and main_node.get("cinematic") != null:
		main_node.cinematic.apply_tier(st)

func _process(delta: float) -> void:
	_acc += delta
	_frames += 1
	var ms: = delta * 1000.0
	_sum_ms += ms
	_worst_ms = maxf(_worst_ms, ms)
	if _acc < WINDOW_S:
		return
	last_avg_ms = _sum_ms / float(maxi(1, _frames))
	last_worst_ms = _worst_ms
	last_work_ms = _work_ms()
	_acc = 0.0
	_frames = 0
	_sum_ms = 0.0
	_worst_ms = 0.0
	if not auto:
		return
	var mem_mb: = memory_mb()
	if mem_mb > MEM_LIMIT_MB:
		step(-1, "memory %.0f MB" % mem_mb)
		_bad = 0
		_good = 0
		return
	# Frame time: when capped at 30 fps the delta sits at ~33 ms even with headroom, so use
	# the measured render work when the driver reports it; otherwise fall back to delta.
	var load_ms: = last_work_ms if last_work_ms > 0.0 else last_avg_ms
	if last_avg_ms > BUDGET_MS * 1.12 or load_ms > BUDGET_MS * 0.95:
		_bad += 1
		_good = 0
	elif load_ms < BUDGET_MS * 0.55 and last_avg_ms < BUDGET_MS * 1.05:
		_good += 1
		_bad = 0
	else:
		_bad = 0
		_good = 0
	if _bad >= DOWN_WINDOWS:
		step(-1, "frame %.1f ms (work %.1f)" % [last_avg_ms, load_ms])
		_bad = 0
	elif _good >= UP_WINDOWS:
		step(1, "headroom (work %.1f ms)" % load_ms)
		_good = 0

func _work_ms() -> float:
	if not _measuring or get_viewport() == null:
		return -1.0
	var rid: = get_viewport().get_viewport_rid()
	var cpu: = RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
	var gpu: = RenderingServer.viewport_get_measured_render_time_gpu(rid)
	var w: = maxf(cpu, gpu)
	return w if w > 0.0 else -1.0

static func memory_mb() -> float:
	return float(OS.get_static_memory_usage()) / 1048576.0

# Honest report: values Godot can measure, "unavailable" for the rest.
func report() -> Dictionary:
	return {"tier": tier, "auto": auto, "frame_avg_ms": last_avg_ms, "frame_worst_ms": last_worst_ms,
		"render_work_ms": last_work_ms if last_work_ms > 0.0 else "unavailable",
		"memory_static_mb": memory_mb(), "thermal": "unavailable", "battery": "unavailable",
		"changes": changes.size()}
