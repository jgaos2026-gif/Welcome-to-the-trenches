extends Node
class_name TrenchesMobileGovernor

signal quality_changed(tier_name: String, frame_time_ms: float, memory_mb: float)

enum QualityTier { PERFORMANCE, BALANCED, HIGH }

var current_tier := QualityTier.BALANCED
var frame_time_ema_ms := 16.7
var sample_clock := 0.0
var recovery_clock := 0.0
var last_memory_mb := 0.0
var thermal_telemetry := "UNAVAILABLE"
var battery_telemetry := "UNAVAILABLE"

static func classify(frame_ms: float, memory_mb: float) -> int:
	if frame_ms >= 24.0 or memory_mb >= 600.0:
		return QualityTier.PERFORMANCE
	if frame_ms >= 18.0 or memory_mb >= 420.0:
		return QualityTier.BALANCED
	return QualityTier.HIGH

func _ready() -> void:
	Engine.max_fps = 60
	_apply_tier(current_tier)

func _process(delta: float) -> void:
	var frame_ms := delta * 1000.0
	frame_time_ema_ms = lerpf(frame_time_ema_ms, frame_ms, 0.08)
	sample_clock += delta
	if sample_clock < 2.0:
		return
	sample_clock = 0.0
	last_memory_mb = float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0
	var candidate := classify(frame_time_ema_ms, last_memory_mb)
	if candidate < current_tier:
		# Degrade immediately when measured frame time or memory crosses a hard limit.
		recovery_clock = 0.0
		current_tier = candidate
		_apply_tier(current_tier)
		quality_changed.emit(_tier_name(current_tier), frame_time_ema_ms, last_memory_mb)
	elif candidate > current_tier:
		# Require sustained headroom before restoring expensive rendering quality.
		if frame_time_ema_ms < 17.5 and last_memory_mb < 380.0:
			recovery_clock += 2.0
		else:
			recovery_clock = 0.0
		if recovery_clock >= 10.0:
			recovery_clock = 0.0
			current_tier = candidate
			_apply_tier(current_tier)
			quality_changed.emit(_tier_name(current_tier), frame_time_ema_ms, last_memory_mb)
	elif candidate == current_tier:
		recovery_clock = 0.0

func _apply_tier(tier: int) -> void:
	match tier:
		QualityTier.HIGH:
			get_viewport().scaling_3d_scale = 1.0
		QualityTier.BALANCED:
			get_viewport().scaling_3d_scale = 0.85
		QualityTier.PERFORMANCE:
			get_viewport().scaling_3d_scale = 0.70

func _tier_name(tier: int) -> String:
	match tier:
		QualityTier.HIGH: return "HIGH"
		QualityTier.PERFORMANCE: return "PERFORMANCE"
		_: return "BALANCED"
