extends SceneTree
# Race flow track-position effects (VFX batch 2, dev-brief-vfx-batch2-v1, 2026-12-14 지훈). Run:
#   godot --headless --path <studio> --script res://tools/race_flow_preset_generator.gd
# Four WORLD_AREA packages (no vehicle anchor, WORLD plane = on the road under the cars). The Game starts them with
# VfxService.start_world_effect at the finish line (RacePath distance 0): root origin on the line, local -Y = the racing
# direction, +X across the track to the right, root scale = the track's lane_offset_scale (x2 for the winner's burst).
# Units are world px at track scale 1 (road ~49 px wide, a car ~24 x 49). Every visible line is >= 1.5 screen px.
# Art is white / grey; the Game colours each start with tint_rgb (blue-white hologram, white checker, gold for the winner).
# The same on every car (no HERO layer). No screen shake, no full-screen flash; the only pulse is the pillars' 1 Hz breath.
#   race.start_sweep        GO: a thin translucent scan runs along the start line edge to edge in 0.6 s, over the cars
#                           (the Game starts it with over_vehicles).
#   race.final_lap_gate     leader's final lap: two pillars outside the road edges + the film + the checker across the
#                           road. START 0.5 s strong (rise 0.06 s, fall to the faint level by 0.5 s), LOOP faint to the end
#                           of the race (pillars breathe at 1 Hz). Started twice: blue-white without the checker layers,
#                           white with only the checker layers (skip_layer_ids), so each part keeps its own colour.
#   race.finish_burst       a car crosses the line: checker light spreads under it (14 -> 40 px in 0.4 s, gone by 0.5 s),
#                           a centre flare, a thin ring and 7 checker chips; the winner also gets chips_extra (11 more) and
#                           root scale x2 (burst up to 80 px). 2nd and below skip chips_extra.
#   race.finish_gate_pulse  the winner's moment on the gate: the pillars flash and grow, the film swells (scale y 1 -> 3) and
#                           fades, 0.5 s.
const OUT_DIR := "res://presets/examples/"
const VfxPresetPipelineModel := preload("res://src/app/vfx_preset_pipeline.gd")
const ROAD_HALF := 24.5 # world px at track scale 1
const PILLAR_X := ROAD_HALF + 10.0 # outside the curb
const STRIP_SCALE := ROAD_HALF / 256.0 # one 256 px strip covers half the road
const STRIP_Y := STRIP_SCALE * 1.6 # band ~10 px deep (12-14 mockup: 6.5 px vanished on the painted checker)
const PILLAR_SCALE := 0.18 # 104 px of glow -> ~19 px
const SWEEP_BEHIND_LINE := 14.0 # world px behind the line: over the front row of the grid
const SWEEP_SCALE := 0.085 # 256 x 64 -> ~22 x 5 px (head ~3.7 px)
const BURST_SCALE := 40.0 / 455.0 # 455 px of art -> 40 px


func _init() -> void:
	_write("race.start_sweep", _start_sweep())
	_write("race.final_lap_gate", _final_lap_gate())
	_write("race.finish_burst", _finish_burst())
	_write("race.finish_gate_pulse", _finish_gate_pulse())
	quit(0)


func _preset(id: String, display: String, category: String, duration: float, start_seconds: float, start_layers: Array, loop_layers: Array, extra_sources := []) -> Dictionary:
	var sources: Array = [{"id": "start.t", "type": "LINEAR_PHASE", "frequency_hz": 1.0 / duration}]
	sources.append_array(extra_sources)
	return {
		"schema_version": 1.0,
		"preset_id": id,
		"display_name": display,
		"category": category,
		"lifecycle": {"mode": "START_LOOP_END"},
		"default_space_mode": "WORLD_AREA",
		"runtime_inputs": [],
		"runtime_modulation_sources": sources,
		"phases": {
			"start": {"duration_seconds": start_seconds, "layers": start_layers},
			"loop": {"layers": loop_layers},
			"end": {"duration_seconds": 0.05, "layers": []},
		},
	}


# --- race.start_sweep: 0.7 s, all in START (the Game stops it at 0.7 s). Drawn over the cars (the Game's over_vehicles
# option, 12-14 지훈): one thin translucent scan (opacity 0.55, the cars show through) runs along the start line from one road
# edge to the other in 0.6 s. No film flash (it would cover the front row).
func _start_sweep() -> Dictionary:
	var d := 0.7
	var t := func(s: float) -> float: return s / d
	var travel := (ROAD_HALF + 4.0) * 2.0
	# Half a car behind the line (local +Y): over the front row, off the painted checker (on it the scan vanished, 12-14).
	var layers: Array = [_sprite("start.sweep", "CORE", "fx.start_line_sweep", Vector2(-travel * 0.5, SWEEP_BEHIND_LINE), Vector2(SWEEP_SCALE, SWEEP_SCALE), 0.55, 2, [
		_t_mod("start.sweep.move", "TRANSFORM_OFFSET_X", t.call(0.02), t.call(0.62), 0.0, travel, "ADD"),
		_t_mod("start.sweep.rise", "VISUAL_OPACITY_MULTIPLIER", t.call(0.02), t.call(0.08), 0.0, 1.0),
		_t_mod("start.sweep.fall", "VISUAL_OPACITY_MULTIPLIER", t.call(0.54), t.call(0.62), 1.0, 0.0),
	])]
	return _preset("race.start_sweep", "Race Start Line Sweep", "UTILITY", d, d, layers, [])


# --- race.final_lap_gate: START 0.5 s strong, LOOP faint (no start.t in LOOP: LINEAR_PHASE wraps every 0.5 s).
func _final_lap_gate() -> Dictionary:
	var d := 0.5
	var t := func(s: float) -> float: return s / d
	var start: Array = []
	var loop: Array = []
	for side in [-1.0, 1.0]:
		var s := "l" if side < 0.0 else "r"
		var pillar_at := Vector2(side * PILLAR_X, 0.0)
		start.append(_sprite("start.pillar_" + s, "CORE", "fx.gate_pillar_emitter", pillar_at, Vector2(PILLAR_SCALE, PILLAR_SCALE), 1.0, 4, [
			_t_mod("start.pillar_%s.rise" % s, "VISUAL_OPACITY_MULTIPLIER", 0.0, t.call(0.06), 0.0, 1.0),
			_t_mod("start.pillar_%s.fall" % s, "VISUAL_OPACITY_MULTIPLIER", t.call(0.2), t.call(0.5), 1.0, 0.8),
			_t_mod("start.pillar_%s.pop_x" % s, "TRANSFORM_SCALE_X", 0.0, t.call(0.25), 1.35, 1.0),
			_t_mod("start.pillar_%s.pop_y" % s, "TRANSFORM_SCALE_Y", 0.0, t.call(0.25), 1.35, 1.0),
		]))
		start.append(_glow("start.flare_" + s, pillar_at, 12.0, 0.8, 5, [
			_t_mod("start.flare_%s.fall" % s, "VISUAL_OPACITY_MULTIPLIER", t.call(0.05), t.call(0.4), 1.0, 0.0),
		]))
		start.append(_sprite("start.film_" + s, "CORE", "fx.gate_light_film", Vector2(side * ROAD_HALF * 0.5, 0.0), Vector2(STRIP_SCALE, STRIP_Y), 1.0, 0, [
			_t_mod("start.film_%s.rise" % s, "VISUAL_OPACITY_MULTIPLIER", 0.0, t.call(0.06), 0.0, 1.0),
			_t_mod("start.film_%s.fall" % s, "VISUAL_OPACITY_MULTIPLIER", t.call(0.2), t.call(0.5), 1.0, 0.65),
			_t_mod("start.film_%s.swell" % s, "TRANSFORM_SCALE_Y", 0.0, t.call(0.3), 1.6, 1.0),
		]))
		start.append(_sprite("start.checker_" + s, "CORE", "fx.gate_checker_tile", Vector2(side * ROAD_HALF * 0.5, 0.0), Vector2(STRIP_SCALE, STRIP_Y), 0.9, 1, [
			_t_mod("start.checker_%s.rise" % s, "VISUAL_OPACITY_MULTIPLIER", 0.0, t.call(0.06), 0.0, 1.0),
			_t_mod("start.checker_%s.fall" % s, "VISUAL_OPACITY_MULTIPLIER", t.call(0.2), t.call(0.5), 1.0, 0.6),
		]))
		loop.append(_sprite("loop.pillar_" + s, "CORE", "fx.gate_pillar_emitter", pillar_at, Vector2(PILLAR_SCALE, PILLAR_SCALE), 0.8, 4, [
			{"id": "loop.pillar_%s.breath" % s, "target": "VISUAL_OPACITY_MULTIPLIER", "operation": "MULTIPLY",
				"source": {"type": "PRESET_SOURCE", "source_id": "loop.breath"},
				"mapping": {"type": "LINEAR_RANGE", "input_min": -1.0, "input_max": 1.0, "output_min": 0.7, "output_max": 1.0}},
		]))
		loop.append(_sprite("loop.film_" + s, "CORE", "fx.gate_light_film", Vector2(side * ROAD_HALF * 0.5, 0.0), Vector2(STRIP_SCALE, STRIP_Y), 0.65, 0, []))
		loop.append(_sprite("loop.checker_" + s, "CORE", "fx.gate_checker_tile", Vector2(side * ROAD_HALF * 0.5, 0.0), Vector2(STRIP_SCALE, STRIP_Y), 0.54, 1, []))
	# The breath is at its top (x1.0) when LOOP starts at 0.5 s: sin(2 pi * 1 * 0.5 + phase) = 1 -> phase -90 deg.
	var breath := {"id": "loop.breath", "type": "OSCILLATOR", "wave": "SINE", "frequency_hz": 1.0, "phase_degrees": -90.0}
	return _preset("race.final_lap_gate", "Race Final Lap Gate", "FINISH", d, d, start, loop, [breath])


# --- race.finish_burst: 0.6 s, all in START (the Game stops it at 0.6 s). Root on the line under the crossing car.
func _finish_burst() -> Dictionary:
	var d := 0.6
	var t := func(s: float) -> float: return s / d
	var layers: Array = []
	layers.append(_sprite("start.burst", "CORE", "fx.finish_checker_burst", Vector2.ZERO, Vector2(BURST_SCALE, BURST_SCALE), 1.0, 0, [
		_t_mod("start.burst.grow_x", "TRANSFORM_SCALE_X", 0.0, t.call(0.4), 0.35, 1.0),
		_t_mod("start.burst.grow_y", "TRANSFORM_SCALE_Y", 0.0, t.call(0.4), 0.35, 1.0),
		_t_mod("start.burst.turn", "TRANSFORM_ROTATION_DEGREES", 0.0, t.call(0.5), 0.0, 12.0, "ADD"),
		_t_mod("start.burst.rise", "VISUAL_OPACITY_MULTIPLIER", 0.0, t.call(0.03), 0.0, 1.0),
		_t_mod("start.burst.fall", "VISUAL_OPACITY_MULTIPLIER", t.call(0.15), t.call(0.5), 1.0, 0.0),
	]))
	layers.append(_glow("start.flash", Vector2.ZERO, 9.0, 0.9, 1, [
		_t_mod("start.flash.fall", "VISUAL_OPACITY_MULTIPLIER", t.call(0.02), t.call(0.15), 1.0, 0.0),
	]))
	layers.append({
		"id": "start.ring", "type": "RING", "importance": "CORE", "blend_mode": "ADDITIVE",
		"render_plane": "WORLD", "enabled": true, "sort_order": 2.0,
		"transform": {"offset": [0.0, 0.0], "rotation_degrees": 0.0, "scale": [1.0, 1.0]},
		"parameters": {"radius_start": 4.0, "radius_end": 22.0, "width": 2.0, "duration_seconds": 0.35,
			"alpha_start": 1.0, "alpha_end": 0.0, "color_rgba": [1.0, 1.0, 1.0, 1.0], "repeat_interval_seconds": 0.0},
	})
	layers.append(_chips("start.chips", 7, "CORE"))
	layers.append(_chips("start.chips_extra", 11, "DETAIL"))
	return _preset("race.finish_burst", "Race Finish Checker Burst", "FINISH", d, d, layers, [])


# --- race.finish_gate_pulse: 0.5 s, all in START. Same root as the gate.
func _finish_gate_pulse() -> Dictionary:
	var d := 0.5
	var t := func(s: float) -> float: return s / d
	var layers: Array = []
	for side in [-1.0, 1.0]:
		var s := "l" if side < 0.0 else "r"
		var pillar_at := Vector2(side * PILLAR_X, 0.0)
		layers.append(_sprite("start.pillar_" + s, "CORE", "fx.gate_pillar_emitter", pillar_at, Vector2(PILLAR_SCALE, PILLAR_SCALE), 1.0, 4, [
			_t_mod("start.pillar_%s.grow_x" % s, "TRANSFORM_SCALE_X", 0.0, t.call(0.3), 1.0, 1.6),
			_t_mod("start.pillar_%s.grow_y" % s, "TRANSFORM_SCALE_Y", 0.0, t.call(0.3), 1.0, 1.6),
			_t_mod("start.pillar_%s.fall" % s, "VISUAL_OPACITY_MULTIPLIER", t.call(0.05), t.call(0.4), 1.0, 0.0),
		]))
		layers.append(_glow("start.flare_" + s, pillar_at, 16.0, 0.9, 5, [
			_t_mod("start.flare_%s.fall" % s, "VISUAL_OPACITY_MULTIPLIER", t.call(0.03), t.call(0.35), 1.0, 0.0),
		]))
		layers.append(_sprite("start.film_" + s, "CORE", "fx.gate_light_film", Vector2(side * ROAD_HALF * 0.5, 0.0), Vector2(STRIP_SCALE, STRIP_Y), 0.9, 0, [
			_t_mod("start.film_%s.swell" % s, "TRANSFORM_SCALE_Y", 0.0, t.call(0.4), 1.0, 3.0),
			_t_mod("start.film_%s.fall" % s, "VISUAL_OPACITY_MULTIPLIER", t.call(0.1), t.call(0.45), 1.0, 0.0),
		]))
	return _preset("race.finish_gate_pulse", "Race Finish Gate Pulse", "FINISH", d, d, layers, [])


func _chips(id: String, count: int, importance: String) -> Dictionary:
	return {
		"id": id, "type": "PARTICLE", "importance": importance, "blend_mode": "ADDITIVE",
		"render_plane": "WORLD", "enabled": true, "sort_order": 3.0,
		"transform": {"offset": [0.0, 0.0], "rotation_degrees": 0.0, "scale": [1.0, 1.0]},
		"parameters": {"emission_mode": "BURST", "burst_count": count, "emitter": {"shape": "CIRCLE", "radius": 3.0},
			"sprite_asset_ref": "fx.finish_checker_chip", "lifetime_seconds": 0.5, "direction_degrees": 0.0,
			"spread_degrees": 360.0, "speed_min": 30.0, "speed_max": 60.0, "acceleration": [0.0, 0.0],
			"size_start": 3.0, "size_end": 1.8, "size_multiplier_min": 0.85, "size_multiplier_max": 1.15,
			"alpha_start": 1.0, "alpha_end": 0.0, "color_rgba": [1.0, 1.0, 1.0, 1.0],
			"rotation_min_degrees": 0.0, "rotation_max_degrees": 90.0,
			"angular_velocity_min_degrees_per_second": 240.0, "angular_velocity_max_degrees_per_second": 540.0},
	}


func _sprite(id: String, importance: String, texture: String, offset: Vector2, scale: Vector2, opacity: float, sort_order: int, modulations: Array) -> Dictionary:
	var layer := {
		"id": id, "type": "TEXTURED_SPRITE", "importance": importance, "blend_mode": "ADDITIVE",
		"render_plane": "WORLD", "enabled": true, "sort_order": float(sort_order),
		"transform": {"offset": [offset.x, offset.y], "rotation_degrees": 0.0, "scale": [scale.x, scale.y]},
		"parameters": {"texture_asset_ref": texture, "opacity": opacity},
	}
	if not modulations.is_empty():
		layer["modulations"] = modulations
	return layer


# A soft flare that fades: GLOW takes no modulation, so it is the batch 1 soft radial light (fx.talent_impact_aura,
# 256 px, visible to about r 100 px) as a sprite scaled to the radius.
func _glow(id: String, offset: Vector2, radius: float, opacity: float, sort_order: int, modulations: Array) -> Dictionary:
	var s := radius / 100.0
	return _sprite(id, "CORE", "fx.talent_impact_aura", offset, Vector2(s, s), opacity, sort_order, modulations)


func _t_mod(id: String, target: String, in_min: float, in_max: float, out_min: float, out_max: float, operation := "MULTIPLY") -> Dictionary:
	return {"id": id, "target": target, "operation": operation, "source": {"type": "PRESET_SOURCE", "source_id": "start.t"},
		"mapping": {"type": "LINEAR_RANGE", "input_min": in_min, "input_max": in_max, "output_min": out_min, "output_max": out_max}}


func _write(id: String, preset: Dictionary) -> void:
	var result: VfxResult = VfxPresetPipelineModel.new().build_document_from_value(preset)
	print("%s -> %s" % [id, "VALID" if result.success else "INVALID"])
	for issue in result.issues:
		print("  ", issue.code, " ", issue.message, " ", issue.json_pointer)
	var file := FileAccess.open(OUT_DIR + id + ".vfx.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(preset, "  ", true) + "\n")
	file.close()
