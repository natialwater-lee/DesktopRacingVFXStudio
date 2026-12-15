extends SceneTree
# Presets of VFX batch 4-A (2026-12-15): Solo Run, Shockwave (caster and hit car), Sandwich Escape. Colours and key shapes
# follow each talent's cut-in video. Run:
#   godot --headless --path <studio> --script res://tools/talent_batch4a_preset_generator.gd
# Output: presets/examples/talent.{solo_run,shockwave,shockwave_impact,sandwich_escape}.vfx.json. Art: tools/talent_batch4a_art_prep.gd
#
# START: weak for the first 0.15 s (the common activation star is read first), strongest around 0.3..0.6 s, ~1.0 s in all.
# LOOP: one main shape, dimmer than START and END, plus one moving detail. Pulses stay at 8 Hz or less.
# END: particle copies (a sprite cannot ramp in END: effect-local time is unknown there), first brighter than LOOP, then spread out.
# Units: source px, 11 = 1 screen px, front -Y; car body about +-100 x +-230. Pivots and bend are texture texels.
const START_SEC := 1.0
const PERIOD := 1.25 # "t" never wraps inside START
const GOLD := [1.0, 0.78, 0.35, 1.0]
const YELLOW := [1.0, 0.85, 0.25, 1.0]
const BLUE := [0.45, 0.72, 1.0, 1.0]
const TURN_FULL := 0.1 # |turn_rate_normalized| of a hard corner (measured for Drift Master, 2026-11-26)

# Solo Run
const STRANDS := {"at": Vector2(122.0, 195.0), "size": Vector2(140.0, 760.0), "hold": 0.7}
const ROAD_LINES := {"at": Vector2(0.0, 540.0), "size": Vector2(230.0, 640.0), "hold": 0.55}
const STRAND_BEND := 150.0 # source px, strand end at a hard corner
const STRAND_SWAY := 14.0
# Shockwave
const RINGS_SIZE := 700.0
const RINGS_HOLD := 0.85
const WAVE_RADIUS_SOURCE := 231.0 # fx.shockwave_ring: ring radius in texels at scale 1
# Shockwave impact (the smoke picture is upside down: it widens away from the car)
const BROKEN_SIZE := 520.0
const SMOKE := {"at": Vector2(0.0, 470.0), "size": Vector2(230.0, 620.0)}
# Sandwich Escape
const BEAM := {"at": Vector2(118.0, -130.0), "size": Vector2(230.0, 760.0), "hold": 0.75}


func _init() -> void:
	var ok := _write("talent.solo_run", "Solo Run", _solo_run(), ["turn_rate_normalized"], [_osc("sway", 0.7)])
	ok = _write("talent.shockwave", "Shockwave", _shockwave(), ["effect_radius"], [_osc("pulse", 0.8), _phase("turn", 0.08)]) and ok
	ok = _write("talent.shockwave_impact", "Shockwave Impact", _impact(), [], [_osc("beat_a", 6.0), _osc("beat_b", 6.0, 180.0), _osc("sway", 1.1)]) and ok
	ok = _write("talent.sandwich_escape", "Sandwich Escape", _sandwich(), [], [_osc("pulse", 1.2)]) and ok
	quit(0 if ok else 1)


# --- Solo Run: white and gold strands around both sides, straight gold lines on the road behind

func _solo_run() -> Dictionary:
	var start := []
	var loop := []
	var end := []
	for side in [["l", -1.0], ["r", 1.0]]:
		var tex: String = "fx.solo_run_strands_" + side[0]
		var at := Vector2(STRANDS.at.x * side[1], STRANDS.at.y)
		for phase in ["start", "loop"]:
			var id: String = "%s.strands_%s" % [phase, side[0]]
			var mods := _corner_bend(id, STRANDS.size.x / 128.0)
			if phase == "start": # unrolls from the front wheel to the back
				mods += _rise(id, 1.0, STRANDS.hold) + [_tm(id + ".roll", "TRANSFORM_SCALE_Y", 0.1, 0.5, 0.15, 1.0)]
			var layer := _sprite(id, tex, at, STRANDS.size / Vector2(128.0, 512.0), 3, 1.0 if phase == "start" else STRANDS.hold, mods, Vector2(0.0, -245.0))
			_bendable(layer, STRANDS.size.x / 128.0)
			(start if phase == "start" else loop).append(layer)
		start.append(_particle("start.bloom_" + side[0], "fx.talent_impact_aura", Vector2(84.0 * side[1], 150.0), 2, {
			"burst_count": 1.0, "lifetime_seconds": 0.8, "size_start": 60.0, "size_end": 190.0, "alpha_start": 0.9, "color_rgba": GOLD}))
		loop.append(_particle("loop.glint_" + side[0], "fx.flow_glint", Vector2(150.0 * side[1], -150.0), 5, {
			"emission_mode": "CONTINUOUS", "emission_rate_per_second": 1.5, "max_particles": 2.0, "lifetime_seconds": 0.65,
			"emitter": {"shape": "BOX", "size": [50.0, 20.0]}, "direction_degrees": 180.0, "speed_min": 950.0, "speed_max": 1100.0,
			"rotation_min_degrees": 180.0, "rotation_max_degrees": 180.0, "size_start": 130.0, "size_end": 110.0, "alpha_start": 1.0, "color_rgba": [1.0, 0.92, 0.7, 1.0]}))
		end.append(_particle("end.strands_" + side[0], tex, at, 3, {"burst_count": 1.0, "lifetime_seconds": 0.5,
			"size_start": STRANDS.size.y * 0.5, "size_end": STRANDS.size.y * 0.58, "alpha_start": 1.0,
			"direction_degrees": 180.0 - 18.0 * side[1], "speed_min": 330.0, "speed_max": 330.0}))
	for phase in ["start", "loop"]:
		var id: String = phase + ".road_lines"
		var mods := []
		if phase == "start":
			mods = _rise(id, 1.0, ROAD_LINES.hold) + [_tm(id + ".roll", "TRANSFORM_SCALE_Y", 0.25, 0.65, 0.1, 1.0)]
		(start if phase == "start" else loop).append(_sprite(id, "fx.solo_run_road_lines", ROAD_LINES.at,
			ROAD_LINES.size / Vector2(128.0, 512.0), 1, 1.0 if phase == "start" else ROAD_LINES.hold, mods, Vector2(0.0, -250.0)))
	end.append(_particle("end.road_lines", "fx.solo_run_road_lines", ROAD_LINES.at, 1, {"burst_count": 1.0, "lifetime_seconds": 0.45,
		"size_start": ROAD_LINES.size.y * 0.5, "size_end": ROAD_LINES.size.y * 0.5, "alpha_start": 0.9, "direction_degrees": 180.0, "speed_min": 400.0, "speed_max": 400.0}))
	end.append(_particle("end.glints", "fx.flow_glint", Vector2(0.0, 60.0), 5, {"burst_count": 4.0, "lifetime_seconds": 0.5,
		"emitter": {"shape": "BOX", "size": [300.0, 200.0]}, "direction_degrees": 180.0, "spread_degrees": 24.0, "speed_min": 700.0, "speed_max": 1100.0,
		"rotation_min_degrees": 180.0, "rotation_max_degrees": 180.0, "size_start": 120.0, "size_end": 70.0, "color_rgba": GOLD}))
	return _phases(START_SEC, start, loop, 0.5, end)


## The strands follow the corner just driven (like the Drift Master tails) and sway a little.
func _corner_bend(id: String, scale_x: float) -> Array:
	return [
		_mod(id + ".bend", _input("turn_rate_normalized"), -TURN_FULL, TURN_FULL, -STRAND_BEND / scale_x, STRAND_BEND / scale_x, "VISUAL_BEND_OFFSET_X"),
		_mod(id + ".sway", _src("sway"), -1.0, 1.0, -STRAND_SWAY / scale_x, STRAND_SWAY / scale_x, "VISUAL_BEND_OFFSET_X")]


func _bendable(layer: Dictionary, scale_x: float) -> void:
	var reach := (STRAND_BEND + STRAND_SWAY) / scale_x
	layer["visual_bend"] = {"axis": "LOCAL_Y_POSITIVE", "curve": "QUADRATIC", "start_ratio": 0.3, "span_source_px": 480.0}
	layer["modulation_clamps"] = [{"target": "VISUAL_BEND_OFFSET_X", "min_effective": -reach, "max_effective": reach}]


# --- Shockwave, the car that used it: blue rings on the road around it

func _shockwave() -> Dictionary:
	var wave := []
	for axis in ["X", "Y"]: # the real gameplay radius, reached in 0.65 s
		wave.append(_mod("start.wave.radius_" + axis.to_lower(), _input("effect_radius"), 0.0, WAVE_RADIUS_SOURCE, 0.0, 1.0, "TRANSFORM_SCALE_" + axis))
		wave.append(_tm("start.wave.expand_" + axis.to_lower(), "TRANSFORM_SCALE_" + axis, 0.0, 0.65, 0.15, 1.0))
	wave.append(_tm("start.wave.fade", "VISUAL_OPACITY_MULTIPLIER", 0.1, 0.7, 1.0, 0.0))
	var scale := Vector2.ONE * RINGS_SIZE / 512.0
	var rings := _rise("start.rings", 1.0, RINGS_HOLD)
	var hold := [_mod("loop.rings.pulse", _src("pulse"), -1.0, 1.0, 0.8, 1.0, "VISUAL_OPACITY_MULTIPLIER"),
		_mod("loop.rings.turn", _src("turn"), 0.0, 1.0, 0.0, 360.0, "TRANSFORM_ROTATION_DEGREES")]
	for axis in ["X", "Y"]:
		rings.append(_tm("start.rings.grow_" + axis.to_lower(), "TRANSFORM_SCALE_" + axis, 0.1, 0.55, 0.3, 1.0))
		hold.append(_mod("loop.rings.breathe_" + axis.to_lower(), _src("pulse"), -1.0, 1.0, 0.96, 1.04, "TRANSFORM_SCALE_" + axis))
	return _phases(START_SEC, [
		_sprite("start.wave", "fx.shockwave_ring", Vector2.ZERO, Vector2.ONE, 1, 1.0, wave),
		_sprite("start.rings", "fx.shockwave_ground_rings", Vector2.ZERO, scale, 2, 1.0, rings),
		_particle("start.core_flash", "fx.shockwave_ring", Vector2.ZERO, 2, {"burst_count": 1.0, "lifetime_seconds": 0.5,
			"size_start": 60.0, "size_end": 220.0, "alpha_start": 0.9, "color_rgba": BLUE})], [
		_sprite("loop.rings", "fx.shockwave_ground_rings", Vector2.ZERO, scale, 2, RINGS_HOLD, hold),
		# a new ring every 1.6 s, alive 2.4 s: two on the road most of the time
		_particle("loop.ripple", "fx.shockwave_ring", Vector2.ZERO, 1, {"emission_mode": "CONTINUOUS", "emission_rate_per_second": 0.625,
			"max_particles": 2.0, "lifetime_seconds": 2.4, "size_start": 130.0, "size_end": 430.0, "alpha_start": 1.0, "color_rgba": [0.6, 0.85, 1.0, 1.0]})], 0.45, [
		_particle("end.rings", "fx.shockwave_ground_rings", Vector2.ZERO, 2, {"burst_count": 1.0, "lifetime_seconds": 0.4,
			"size_start": RINGS_SIZE * 0.5, "size_end": RINGS_SIZE * 0.68, "alpha_start": 1.0}),
		_particle("end.wave", "fx.shockwave_ring", Vector2.ZERO, 1, {"burst_count": 1.0, "lifetime_seconds": 0.45,
			"size_start": 200.0, "size_end": 560.0, "alpha_start": 1.0, "color_rgba": BLUE})])


# --- Shockwave, the car that was hit: a blue ring broken in five pieces, white smoke dragging behind

func _impact() -> Dictionary:
	var scale := Vector2.ONE * BROKEN_SIZE / 512.0
	var slam := []
	for id in ["start.ring", "start.shade"]: # no common activation on this car, so it hits at once
		var mods := [_tm(id + ".in", "VISUAL_OPACITY_MULTIPLIER", 0.0, 0.05, 0.0, 1.0)]
		for axis in ["X", "Y"]:
			mods.append(_tm("%s.slam_%s" % [id, axis.to_lower()], "TRANSFORM_SCALE_" + axis, 0.0, 0.16, 1.7, 0.92))
			mods.append(_tm("%s.back_%s" % [id, axis.to_lower()], "TRANSFORM_SCALE_" + axis, 0.16, 0.4, 1.0, 1.0 / 0.92))
		slam.append(mods)
	var smoke := [
		_mod("loop.smoke.sway", _src("sway"), -1.0, 1.0, -7.0, 7.0, "TRANSFORM_ROTATION_DEGREES"),
		_mod("loop.smoke.puff", _src("sway"), -1.0, 1.0, 0.9, 1.12, "TRANSFORM_SCALE_X")]
	return _phases(0.5, [
		_sprite("start.shade", "fx.shockwave_broken_ring_shade", Vector2.ZERO, scale, 1, 0.9, slam[1], Vector2.ZERO, "ALPHA"),
		_sprite("start.ring", "fx.shockwave_broken_ring_a", Vector2.ZERO, scale, 2, 1.0, slam[0]),
		_shards("start.shards", 6.0, 0.5, 1.0)], [
		_sprite("loop.shade", "fx.shockwave_broken_ring_shade", Vector2.ZERO, scale, 1, 0.75, [], Vector2.ZERO, "ALPHA"),
		_sprite("loop.ring_a", "fx.shockwave_broken_ring_a", Vector2.ZERO, scale, 2, 0.75, [_mod("loop.ring_a.beat", _src("beat_a"), -0.3, 0.5, 0.05, 1.0, "VISUAL_OPACITY_MULTIPLIER")]),
		_sprite("loop.ring_b", "fx.shockwave_broken_ring_b", Vector2.ZERO, scale, 2, 0.75, [_mod("loop.ring_b.beat", _src("beat_b"), -0.3, 0.5, 0.05, 1.0, "VISUAL_OPACITY_MULTIPLIER")]),
		_sprite("loop.smoke", "fx.race_road_smoke_trail", SMOKE.at, SMOKE.size / Vector2(74.0, 256.0), 0, 0.85, smoke, Vector2(0.0, 120.0), "ALPHA", 180.0)], 0.45, [
		_particle("end.ring", "fx.shockwave_broken_ring_a", Vector2.ZERO, 2, {"burst_count": 1.0, "lifetime_seconds": 0.4,
			"size_start": BROKEN_SIZE * 0.5, "size_end": BROKEN_SIZE * 0.72, "alpha_start": 1.0}),
		_shards("end.shards", 6.0, 0.45, 0.9),
		_particle("end.smoke", "fx.race_road_smoke_trail", SMOKE.at, 0, {"burst_count": 1.0, "lifetime_seconds": 0.45,
			"size_start": SMOKE.size.y * 0.5, "size_end": SMOKE.size.y * 0.6, "alpha_start": 0.7, "rotation_min_degrees": 180.0, "rotation_max_degrees": 180.0, "direction_degrees": 180.0, "speed_min": 200.0, "speed_max": 200.0}, "ALPHA")])


func _shards(id: String, count: float, life: float, alpha: float) -> Dictionary:
	return _particle(id, "fx.flow_glint", Vector2.ZERO, 3, {"burst_count": count, "lifetime_seconds": life, "emitter": {"shape": "BOX", "size": [260.0, 400.0]},
		"size_start": 70.0, "size_end": 30.0, "alpha_start": alpha, "color_rgba": BLUE, "spread_degrees": 360.0, "speed_min": 250.0, "speed_max": 480.0,
		"rotation_min_degrees": 0.0, "rotation_max_degrees": 360.0})


# --- Sandwich Escape: two thick yellow beams open from under the car and run forward

func _sandwich() -> Dictionary:
	var start := []
	var loop := []
	var end := []
	for side in [["l", -1.0], ["r", 1.0]]:
		var tex: String = "fx.sandwich_escape_side_beam_" + side[0]
		var at := Vector2(BEAM.at.x * side[1], BEAM.at.y)
		var root := Vector2(-58.0 * side[1], 250.0) # the beam's foot under the car
		var id: String = "start.beam_" + side[0]
		start.append(_sprite(id, tex, at, BEAM.size / Vector2(128.0, 512.0), 2, 1.0, _rise(id, 1.0, BEAM.hold) + [
			_tm(id + ".open", "TRANSFORM_SCALE_X", 0.1, 0.4, 0.3, 1.0), _tm(id + ".run", "TRANSFORM_SCALE_Y", 0.1, 0.45, 0.2, 1.0)], root))
		id = "loop.beam_" + side[0]
		loop.append(_sprite(id, tex, at, BEAM.size / Vector2(128.0, 512.0), 2, BEAM.hold, [
			_mod(id + ".pulse", _src("pulse"), -1.0, 1.0, 0.8, 1.0, "VISUAL_OPACITY_MULTIPLIER"),
			_mod(id + ".reach", _src("pulse"), -1.0, 1.0, 0.95, 1.05, "TRANSFORM_SCALE_Y")], root))
		loop.append(_particle("loop.glint_" + side[0], "fx.flow_glint", Vector2(158.0 * side[1], 60.0), 4, {
			"emission_mode": "CONTINUOUS", "emission_rate_per_second": 1.8, "max_particles": 2.0, "lifetime_seconds": 0.5,
			"speed_min": 1000.0, "speed_max": 1000.0, "size_start": 150.0, "size_end": 120.0, "alpha_start": 1.0, "color_rgba": [1.0, 0.97, 0.8, 1.0]}))
		end.append(_particle("end.beam_" + side[0], tex, at, 2, {"burst_count": 1.0, "lifetime_seconds": 0.4,
			"size_start": BEAM.size.y * 0.5, "size_end": BEAM.size.y * 0.5, "alpha_start": 1.0, "speed_min": 650.0, "speed_max": 650.0}))
		end.append(_particle("end.glint_" + side[0], "fx.flow_glint", Vector2(158.0 * side[1], -60.0), 4, {"burst_count": 2.0, "lifetime_seconds": 0.4,
			"emitter": {"shape": "BOX", "size": [50.0, 260.0]}, "speed_min": 1100.0, "speed_max": 1400.0, "size_start": 150.0, "size_end": 90.0, "color_rgba": YELLOW}))
	start.append(_particle("start.under_glow", "fx.talent_impact_aura", Vector2(0.0, 60.0), 1, {"burst_count": 1.0, "lifetime_seconds": 0.7,
		"size_start": 110.0, "size_end": 300.0, "alpha_start": 0.9, "color_rgba": YELLOW}))
	start.append(_particle("start.path", "fx.sandwich_escape_path", Vector2(0.0, -300.0), 1, {"burst_count": 1.0, "lifetime_seconds": 0.7,
		"size_start": 250.0, "size_end": 330.0, "alpha_start": 1.0, "speed_min": 420.0, "speed_max": 420.0}))
	return _phases(START_SEC, start, loop, 0.45, end)


# --- helpers

func _phases(start_seconds: float, start: Array, loop: Array, end_seconds: float, end: Array) -> Dictionary:
	return {"start": {"duration_seconds": start_seconds, "layers": start}, "loop": {"layers": loop}, "end": {"duration_seconds": end_seconds, "layers": end}}


## START opacity: weak under the activation star, up at 0.3 s, settles to the LOOP level at the end of START.
func _rise(id: String, peak: float, hold: float) -> Array:
	return [_tm(id + ".in", "VISUAL_OPACITY_MULTIPLIER", 0.12, 0.32, 0.12, peak), _tm(id + ".settle", "VISUAL_OPACITY_MULTIPLIER", 0.65, START_SEC, 1.0, hold / peak)]


func _osc(id: String, hz: float, degrees := 0.0) -> Dictionary:
	return {"id": "source." + id, "type": "OSCILLATOR", "wave": "SINE", "frequency_hz": hz, "phase_degrees": degrees}


func _phase(id: String, hz: float) -> Dictionary:
	return {"id": "source." + id, "type": "LINEAR_PHASE", "frequency_hz": hz}


func _src(id: String) -> Dictionary:
	return {"type": "PRESET_SOURCE", "source_id": "source." + id}


func _input(input_name: String) -> Dictionary:
	return {"type": "RUNTIME_INPUT", "input": input_name}


## Over START time, seconds.
func _tm(id: String, target: String, from: float, until: float, a: float, b: float) -> Dictionary:
	return _mod(id, _src("t"), from / PERIOD, until / PERIOD, a, b, target)


func _mod(id: String, source: Dictionary, in_min: float, in_max: float, out_min: float, out_max: float, target: String) -> Dictionary:
	var add := target.begins_with("TRANSFORM_OFFSET") or target in ["TRANSFORM_ROTATION_DEGREES", "VISUAL_BEND_OFFSET_X"]
	return {"id": id, "operation": "ADD" if add else "MULTIPLY", "target": target, "source": source,
		"mapping": {"type": "LINEAR_RANGE", "input_min": in_min, "input_max": in_max, "output_min": out_min, "output_max": out_max}}


func _sprite(id: String, tex: String, at: Vector2, scale: Vector2, sort: int, opacity: float, mods: Array, pivot := Vector2.ZERO, blend := "ADDITIVE", rotation := 0.0) -> Dictionary:
	return {"id": id, "type": "TEXTURED_SPRITE", "enabled": true, "importance": "CORE", "anchors": ["CENTER"],
		"blend_mode": blend, "render_plane": "UNDER_VEHICLE", "sort_order": sort, "modulations": mods,
		"parameters": {"opacity": opacity, "texture_asset_ref": tex},
		"transform": {"offset": [at.x, at.y], "rotation_degrees": rotation, "scale": [scale.x, scale.y], "modulation_pivot_local": [pivot.x, pivot.y]}}


func _particle(id: String, tex: String, at: Vector2, sort: int, p: Dictionary, blend := "ADDITIVE") -> Dictionary:
	var params := {"acceleration": [0.0, 0.0], "alpha_start": 1.0, "alpha_end": 0.0, "angular_velocity_min_degrees_per_second": 0.0, "angular_velocity_max_degrees_per_second": 0.0,
		"color_rgba": [1.0, 1.0, 1.0, 1.0], "direction_degrees": 0.0, "emission_mode": "BURST", "emitter": {"shape": "POINT"},
		"rotation_min_degrees": 0.0, "rotation_max_degrees": 0.0, "size_multiplier_min": 1.0, "size_multiplier_max": 1.0,
		"speed_min": 0.0, "speed_max": 0.0, "spread_degrees": 0.0, "sprite_asset_ref": tex}
	params.merge(p, true)
	return {"id": id, "type": "PARTICLE", "enabled": true, "importance": "CORE", "anchors": ["CENTER"],
		"blend_mode": blend, "render_plane": "UNDER_VEHICLE", "sort_order": sort, "parameters": params,
		"transform": {"offset": [at.x, at.y], "rotation_degrees": 0.0, "scale": [1.0, 1.0]}}


func _write(id: String, display_name: String, phases: Dictionary, inputs: Array, sources: Array) -> bool:
	var preset := {"schema_version": 1, "preset_id": id, "display_name": display_name, "category": "RACE_TALENT",
		"default_space_mode": "VEHICLE_LOCAL", "lifecycle": {"mode": "START_LOOP_END"}, "runtime_inputs": inputs,
		"runtime_modulation_sources": [_phase("t", 1.0 / PERIOD)] + sources, "phases": phases}
	var f := FileAccess.open("res://presets/examples/%s.vfx.json" % id, FileAccess.WRITE)
	f.store_string(JSON.stringify(preset, "  ", true) + "\n")
	f.close()
	var result: VfxResult = preload("res://src/app/vfx_preset_pipeline.gd").new().build_document_from_value(preset)
	print("%s layers %d/%d/%d -> %s" % [id, phases.start.layers.size(), phases.loop.layers.size(), phases.end.layers.size(), "VALID" if result.success else "INVALID"])
	for issue in result.issues: print("  ", issue.code, " ", issue.message, " ", issue.json_pointer)
	return result.success
