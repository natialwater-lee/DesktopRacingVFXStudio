extends SceneTree
# Talents of VFX batch 4-A v2 (2026-12-16): Solo Run, Furious Overtake, Wheel to Wheel, Sandwich Escape, Shockwave. Run:
#   godot --headless --path <studio> --script res://tools/talent_v2_preset_generator.gd
# Every talent is built from four parts:
#   1 core shape   energy that flows backwards: CURVE_FLOW ribbons near the car, streaks left on the road behind it
#   2 mood light   wide soft glow around the car and on the road, breathing irregularly (two slow waves multiplied)
#   3 particles    embers, sparks and mist that stay on the road (VEHICLE_FOLLOW_WORLD_TRAIL), random size / speed / turn
#   4 variety      several pictures and layers with different rates, so no pattern repeats
# Each talent moves in its own way: Solo Run / Furious Overtake flow, Wheel to Wheel pushes air sideways, Sandwich Escape
# shoots straight lines, Shockwave spreads rings once on the road, the car it hit flickers with blue electricity.
# CURVE_FLOW packages hold LOOP ribbons only, so each talent is two packages started and ended together by the Game:
#   talent.solo_run.static_ribbon (ribbons) + talent.solo_run_aura        (everything else, START and END)
#   talent.furious_overtake (everything else, START and END)       + talent.furious_overtake_flow (ribbons, red)
# END: particles only (a sprite cannot ramp in END: effect-local time is unknown there).
# Units: source px, 11 = 1 screen px, front -Y; car body about +-100 x +-230. Particle size = half the long side.
const START_SEC := 1.0
const PERIOD := 1.25 # "t" never wraps inside START
const AURA := "fx.talent_impact_aura"
const AURA_PX := 256.0
const WORLD := "VEHICLE_FOLLOW_WORLD_TRAIL"
# Solo Run: sunlight of the cut-in
const GOLD := [1.0, 0.72, 0.28, 1.0]
const PALE_GOLD := [1.0, 0.88, 0.58, 1.0]
# Furious Overtake: red light streaks on the wet night road of the cut-in
const RED := [1.0, 0.11, 0.07, 1.0]
const HOT_RED := [1.0, 0.25, 0.12, 1.0]
const FLOW_CORE := [1.0, 0.5, 0.36]
const FLOW_HALO := [1.0, 0.1, 0.06]


func _init() -> void:
	var ok := _write_ribbon("talent.solo_run.static_ribbon", "Solo Run Static Ribbon", _solo_lanes())
	ok = _write("talent.solo_run_aura", "Solo Run Aura", _solo_aura(), [], _breath()) and ok
	ok = _write_ribbon("talent.furious_overtake_flow", "Furious Overtake Flow", _furious_lanes()) and ok
	ok = _write("talent.furious_overtake", "Furious Overtake", _furious(), [], _breath()) and ok
	ok = _write("talent.wheel_to_wheel", "Wheel to Wheel", _wheel(), [], _breath()) and ok
	for side in [["left", -1.0], ["right", 1.0]]:
		ok = _write("talent.wheel_to_wheel_grind_" + side[0], "Wheel to Wheel Grind " + side[0].capitalize(), _grind(side[1]), [], []) and ok
	ok = _write("talent.sandwich_escape", "Sandwich Escape", _sandwich(), [], _breath()) and ok
	ok = _write("talent.shockwave", "Shockwave", _shockwave(), [], []) and ok
	ok = _write("talent.shockwave_impact", "Shockwave Impact", _impact(), [], [_osc("slow", 1.7), _osc("flutter", 4.3, 40.0), _osc("shiver", 2.9, 200.0)]) and ok
	quit(0 if ok else 1)


# --- Solo Run

## Points of the right side (x, y); the left side is mirrored. Wavy on purpose: the strands snake while they run back.
func _solo_lanes() -> Array:
	var main := [Vector2(62, -262), Vector2(132, -150), Vector2(112, 20), Vector2(152, 190), Vector2(112, 370), Vector2(150, 560), Vector2(128, 690)]
	var outer := [Vector2(84, -250), Vector2(158, -110), Vector2(186, 70), Vector2(142, 240), Vector2(190, 420), Vector2(158, 620)]
	var inner := [Vector2(90, -220), Vector2(118, -60), Vector2(160, 110), Vector2(118, 290), Vector2(96, 470), Vector2(136, 640)]
	var top := [Vector2(24, -225), Vector2(52, -90), Vector2(34, 80), Vector2(62, 260), Vector2(34, 450), Vector2(70, 660)]
	var lanes := []
	for side in [["left", -1.0, 0.0], ["right", 1.0, 0.13]]:
		lanes.append(_lane("side_%s_0" % side[0], main, side[1], "UNDER_VEHICLE", true, 1.0, 100.0, 640.0, 1080.0 + side[2] * 150.0, 0.30, 0.02 + side[2]))
		lanes.append(_lane("side_%s_1" % side[0], outer, side[1], "UNDER_VEHICLE", true, 0.8, 78.0, 520.0, 1190.0 + side[2] * 150.0, 0.41, 0.17 + side[2]))
		lanes.append(_lane("side_%s_2" % side[0], inner, side[1], "UNDER_VEHICLE", false, 0.75, 46.0, 460.0, 1290.0 + side[2] * 150.0, 0.37, 0.09 + side[2]))
		lanes.append(_lane("top_%s" % side[0], top, side[1], "OVER_VEHICLE", false, 0.4, 30.0, 430.0, 1020.0 + side[2] * 150.0, 0.69, 0.26 + side[2] * 2.0))
	return lanes


func _solo_aura() -> Dictionary:
	var road_back := Vector2(0.0, 330.0)
	var glow_in := func(id: String) -> Array: return [_tm(id + ".in", "VISUAL_OPACITY_MULTIPLIER", 0.1, 0.5, 0.0, 1.0)]
	var start := [
		_glow("start.body", Vector2.ZERO, Vector2(760, 1020), 0, 1.0, "fx.road_glow_gold", glow_in.call("start.body")),
		_glow("start.road", road_back, Vector2(620, 1300), 0, 0.7, "fx.road_glow_gold", glow_in.call("start.road") + [_tm("start.road.roll", "TRANSFORM_SCALE_Y", 0.1, 0.8, 0.25, 1.0)], Vector2(0.0, -100.0)),
		# the flow opens backwards: streaks shot along both sides, light swelling from the rear wheels
		_particle("start.unfurl", "fx.energy_streak_a", Vector2(0.0, 60.0), 3, {"burst_count": 5.0, "lifetime_seconds": 0.75, "emitter": {"shape": "BOX", "size": [270.0, 160.0]},
			"size_start": 190.0, "size_end": 420.0, "size_multiplier_min": 0.7, "size_multiplier_max": 1.25, "alpha_start": 0.85, "color_rgba": GOLD,
			"direction_degrees": 180.0, "spread_degrees": 14.0, "speed_min": 350.0, "speed_max": 750.0, "rotation_min_degrees": -6.0, "rotation_max_degrees": 6.0}),
		_particle("start.swell", AURA, Vector2(0.0, 120.0), 1, {"burst_count": 1.0, "lifetime_seconds": 0.85, "size_start": 200.0, "size_end": 520.0, "alpha_start": 0.75, "color_rgba": GOLD}),
		_flecks("start.flecks", 14.0, 0.9, 260.0, 950.0)]
	var loop := [
		_glow("loop.body", Vector2.ZERO, Vector2(760, 1020), 0, 1.0, "fx.road_glow_gold", _breathe("loop.body", 0.62)),
		_glow("loop.road", road_back, Vector2(620, 1300), 0, 0.7, "fx.road_glow_gold", _breathe("loop.road", 0.5, true)),
		# the thick soft body of the flow: golden energy drifting off both sides and left on the road
		_world("loop.body_l", "fx.energy_streak_b", Vector2(-112.0, 190.0), 2, 5.9, 0.8, _solo_body()),
		_world("loop.body_r", "fx.energy_streak_c", Vector2(112.0, 190.0), 2, 5.3, 0.8, _solo_body()),
		_world("loop.mist_a", "fx.energy_mist_a", Vector2(0.0, 250.0), 1, 4.5, 1.1, _mist(GOLD, 0.5)),
		_world("loop.mist_b", "fx.energy_mist_b", Vector2(0.0, 250.0), 1, 3.7, 1.3, _mist(PALE_GOLD, 0.36)),
		_world("loop.flecks", "fx.talent_impact_ember", Vector2(0.0, 120.0), 4, 20.0, 0.95, _fleck(GOLD, 32.0, 9.0)),
		_world("loop.flecks_pale", "fx.talent_impact_ember", Vector2(0.0, 60.0), 4, 8.3, 1.15, _fleck(PALE_GOLD, 24.0, 6.0)),
		_world("loop.glints", "fx.energy_spark", Vector2(0.0, 160.0), 5, 5.3, 0.6, _fleck(PALE_GOLD, 52.0, 16.0))]
	var end := [
		_particle("end.glow", AURA, Vector2(0.0, 60.0), 0, {"burst_count": 1.0, "lifetime_seconds": 0.9, "size_start": 430.0, "size_end": 520.0, "alpha_start": 0.6, "color_rgba": GOLD}),
		_particle("end.unravel", "fx.energy_streak_b", Vector2(0.0, 160.0), 3, {"burst_count": 6.0, "lifetime_seconds": 0.6, "emitter": {"shape": "BOX", "size": [280.0, 420.0]},
			"size_start": 260.0, "size_end": 340.0, "size_multiplier_min": 0.6, "size_multiplier_max": 1.2, "alpha_start": 0.7, "color_rgba": GOLD,
			"direction_degrees": 180.0, "spread_degrees": 60.0, "speed_min": 300.0, "speed_max": 700.0, "rotation_min_degrees": -22.0, "rotation_max_degrees": 22.0,
			"angular_velocity_min_degrees_per_second": -40.0, "angular_velocity_max_degrees_per_second": 40.0}),
		_flecks("end.flecks", 18.0, 1.1, 120.0, 700.0)]
	return _phases(START_SEC, start, loop, 1.1, end)


func _solo_body() -> Dictionary:
	var p := _trail(GOLD, 0.6, 170.0)
	p.merge({"emitter": {"shape": "BOX", "size": [50.0, 160.0]}, "size_start": 250.0, "size_end": 330.0}, true)
	return p


func _flecks(id: String, count: float, life: float, slow: float, fast: float) -> Dictionary:
	var p := _fleck(PALE_GOLD, 26.0, 7.0)
	p.merge({"burst_count": count, "emission_mode": "BURST", "lifetime_seconds": life, "speed_min": slow, "speed_max": fast, "spread_degrees": 110.0}, true)
	var layer := _particle(id, "fx.talent_impact_ember", Vector2(0.0, 40.0), 4, p)
	layer["space_mode"] = WORLD
	return layer


# --- Furious Overtake

func _furious_lanes() -> Array:
	var main := [Vector2(98, -60), Vector2(128, 80), Vector2(92, 230), Vector2(132, 400), Vector2(88, 580), Vector2(112, 720)]
	var inner := [Vector2(60, 60), Vector2(34, 210), Vector2(74, 370), Vector2(26, 540), Vector2(58, 700)]
	var cross := [Vector2(112, -130), Vector2(140, 40), Vector2(104, 200), Vector2(30, 380), Vector2(-28, 560), Vector2(22, 720)]
	var lanes := []
	for side in [["left", -1.0, 0.0], ["right", 1.0, 0.11]]:
		lanes.append(_lane("side_%s" % side[0], main, side[1], "UNDER_VEHICLE", true, 1.0, 112.0, 620.0, 1350.0 + side[2] * 150.0, 0.26, 0.02 + side[2], true))
		lanes.append(_lane("inner_%s" % side[0], inner, side[1], "UNDER_VEHICLE", false, 0.85, 52.0, 470.0, 1500.0 + side[2] * 150.0, 0.31, 0.08 + side[2], true))
		lanes.append(_lane("cross_%s" % side[0], cross, side[1], "UNDER_VEHICLE", true, 0.7, 80.0, 540.0, 1260.0 + side[2] * 150.0, 0.43, 0.19 + side[2], true))
	return lanes


func _furious() -> Dictionary:
	var back := Vector2(0.0, 400.0)
	var ramp := func(id: String) -> Array: return [_tm(id + ".in", "VISUAL_OPACITY_MULTIPLIER", 0.05, 0.3, 0.0, 1.0)]
	var start := [
		_glow("start.body", Vector2.ZERO, Vector2(740, 980), 0, 0.95, "fx.road_glow_red", ramp.call("start.body")),
		_glow("start.road", back, Vector2(660, 1500), 0, 0.6, "fx.road_glow_red", ramp.call("start.road") + [_tm("start.road.roll", "TRANSFORM_SCALE_Y", 0.05, 0.6, 0.2, 1.0)], Vector2(0.0, -100.0)),
		_world("start.trail", "fx.energy_streak_a", Vector2(0.0, 380.0), 2, 22.0, 1.1, _trail(HOT_RED, 0.8, 130.0)),
		# the burst: a red blast out of the rear, arcs thrown over the car, embers across the road
		_particle("start.blast", "fx.energy_streak_c", Vector2(0.0, 330.0), 3, {"burst_count": 5.0, "lifetime_seconds": 0.6, "emitter": {"shape": "BOX", "size": [170.0, 60.0]},
			"size_start": 240.0, "size_end": 560.0, "size_multiplier_min": 0.7, "size_multiplier_max": 1.2, "alpha_start": 1.0, "color_rgba": HOT_RED,
			"direction_degrees": 180.0, "spread_degrees": 20.0, "speed_min": 300.0, "speed_max": 900.0, "rotation_min_degrees": -9.0, "rotation_max_degrees": 9.0}),
		_particle("start.flash", AURA, Vector2(0.0, 180.0), 1, {"burst_count": 1.0, "lifetime_seconds": 0.6, "size_start": 260.0, "size_end": 560.0, "alpha_start": 0.9, "color_rgba": RED}),
		_bolts("start.bolts", "b", 4.0, 0.4), _bolts("start.bolts_2", "a", 3.0, 0.28),
		_embers("start.embers", 18.0, 1.0, 300.0, 1300.0)]
	var loop := [
		_glow("loop.body", Vector2.ZERO, Vector2(740, 980), 0, 0.85, "fx.road_glow_red", _breathe("loop.body", 0.6)),
		_glow("loop.road", back, Vector2(660, 1500), 0, 0.6, "fx.road_glow_red", _breathe("loop.road", 0.55, true)),
		# light streaks left on the road: three pictures at different rates, each a little turned and drifting
		_world("loop.trail_a", "fx.energy_streak_a", Vector2(0.0, 380.0), 2, 9.1, 1.1, _trail(HOT_RED, 0.68, 130.0)),
		_world("loop.trail_b", "fx.energy_streak_b", Vector2(0.0, 380.0), 2, 7.7, 1.25, _trail(RED, 0.6, 150.0)),
		_world("loop.trail_c", "fx.energy_streak_c", Vector2(0.0, 380.0), 2, 6.3, 0.95, _trail([1.0, 0.5, 0.3, 1.0], 0.6, 90.0)),
		_world("loop.mist", "fx.energy_mist_a", Vector2(0.0, 330.0), 1, 6.1, 1.35, _mist(RED, 0.26)),
		_world("loop.embers", "fx.talent_impact_ember", Vector2(0.0, 200.0), 4, 21.0, 0.95, _fleck([1.0, 0.5, 0.2, 1.0], 30.0, 6.0)),
		_world("loop.road_arcs", "fx.bolt_red_a", Vector2(0.0, 290.0), 4, 4.3, 0.28, {"emitter": {"shape": "BOX", "size": [230.0, 120.0]}, "size_start": 85.0, "size_end": 60.0,
			"size_multiplier_min": 0.5, "size_multiplier_max": 1.3, "direction_degrees": 180.0, "spread_degrees": 160.0, "speed_min": 200.0, "speed_max": 700.0, "rotation_max_degrees": 360.0})]
	# Arcs over the car: five pictures, random place, turn and size, rates with no common beat. Two of them light the surroundings
	# (a glow layer with the same rate flashes on the same tick).
	for row in [["b", 2.3], ["c", 1.7], ["d", 1.45], ["e", 1.95], ["a", 1.1]]:
		loop.append(_arcs("loop.arc_" + row[0], row[0], row[1]))
	for row in [["b", 2.3], ["d", 1.45]]:
		loop.append(_particle("loop.arc_light_" + row[0], AURA, Vector2.ZERO, 1, {"emission_mode": "CONTINUOUS", "emission_rate_per_second": row[1], "max_particles": 1.0,
			"lifetime_seconds": 0.26, "size_start": 420.0, "size_end": 470.0, "alpha_start": 0.6, "color_rgba": HOT_RED}))
	var end := [
		_particle("end.flash", AURA, Vector2(0.0, 120.0), 0, {"burst_count": 1.0, "lifetime_seconds": 0.75, "size_start": 440.0, "size_end": 540.0, "alpha_start": 0.75, "color_rgba": RED}),
		_bolts("end.bolts", "c", 3.0, 0.35), _bolts("end.bolts_2", "e", 2.0, 0.22),
		_embers("end.embers", 20.0, 1.1, 150.0, 800.0)]
	var last := _particle("end.trail", "fx.energy_streak_b", Vector2(0.0, 330.0), 2, {"burst_count": 3.0})
	last["parameters"].merge(_trail(HOT_RED, 0.9, 260.0), true)
	last["parameters"].merge({"emission_mode": "BURST", "burst_count": 3.0, "lifetime_seconds": 0.7}, true)
	last["space_mode"] = WORLD
	end.append(last)
	return _phases(START_SEC, start, loop, 1.1, end)


func _arc_box() -> Dictionary:
	return {"shape": "BOX", "size": [190.0, 380.0]}


func _arcs(id: String, picture: String, rate: float) -> Dictionary:
	var layer := _particle(id, "fx.bolt_red_" + picture, Vector2.ZERO, 6, {"emission_mode": "CONTINUOUS", "emission_rate_per_second": rate, "max_particles": 1.0,
		"lifetime_seconds": 0.2, "emitter": _arc_box(), "size_start": 150.0, "size_end": 165.0, "size_multiplier_min": 0.6, "size_multiplier_max": 1.35, "alpha_end": 0.25,
		"rotation_max_degrees": 360.0})
	layer["render_plane"] = "OVER_VEHICLE"
	return layer


func _bolts(id: String, picture: String, count: float, life: float) -> Dictionary:
	var layer := _particle(id, "fx.bolt_red_" + picture, Vector2.ZERO, 6, {"burst_count": count, "lifetime_seconds": life, "emitter": {"shape": "BOX", "size": [240.0, 440.0]},
		"size_start": 150.0, "size_end": 190.0, "size_multiplier_min": 0.6, "size_multiplier_max": 1.3, "rotation_max_degrees": 360.0})
	layer["render_plane"] = "OVER_VEHICLE"
	return layer


func _embers(id: String, count: float, life: float, slow: float, fast: float) -> Dictionary:
	var p := _fleck([1.0, 0.5, 0.25, 1.0], 26.0, 6.0)
	p.merge({"burst_count": count, "emission_mode": "BURST", "lifetime_seconds": life, "speed_min": slow, "speed_max": fast, "spread_degrees": 170.0}, true)
	var layer := _particle(id, "fx.talent_impact_ember", Vector2(0.0, 140.0), 4, p)
	layer["space_mode"] = WORLD
	return layer


# --- Wheel to Wheel: air pushed out of both flanks, wave after wave, left on the road where it spreads and thins

func _wheel() -> Dictionary:
	var start := [
		_glow("start.body", Vector2.ZERO, Vector2(780, 1020), 0, 1.0, "fx.road_glow_white", [_tm("start.body.in", "VISUAL_OPACITY_MULTIPLIER", 0.05, 0.3, 0.0, 1.0)]),
		_once("start.puffs", "fx.race_road_smoke_puff", Vector2(0.0, 60.0), 1, 8.0, 1.2, _puff(0.5, [330.0, 420.0]), "ALPHA")]
	var loop := [_glow("loop.body", Vector2.ZERO, Vector2(780, 1020), 0, 1.0, "fx.road_glow_white", _breathe("loop.body", 0.55))]
	var end := [_once("end.puffs", "fx.race_road_smoke_puff", Vector2(0.0, 120.0), 1, 6.0, 1.0, _puff(0.45, [320.0, 380.0]), "ALPHA")]
	for side in [["l", -1.0, 4.3, 3.1, 5.3], ["r", 1.0, 3.7, 3.4, 4.9]]:
		var at := Vector2(80.0 * side[1], -130.0) # front wheels: the car drives past each wave
		start.append(_once("start.wave_" + side[0], "fx.air_wave_a", at, 3, 3.0, 0.75, _air(side[1], 1.0, 210.0, 520.0, 380.0, 950.0)))
		for phase in [["start", start], ["loop", loop]]: # wave after wave from the first moment on
			phase[1].append(_world("%s.wave_%s_a" % [phase[0], side[0]], "fx.air_wave_a", at, 3, side[2], 0.85, _air(side[1], 1.0, 190.0, 400.0, 330.0, 560.0)))
			phase[1].append(_world("%s.wave_%s_b" % [phase[0], side[0]], "fx.air_wave_b", at, 3, side[3], 1.0, _air(side[1], 0.9, 150.0, 440.0, 260.0, 480.0)))
		var puff := _world("loop.puff_" + side[0], "fx.race_road_smoke_puff", Vector2(120.0 * side[1], 190.0), 1, side[4], 1.1, _puff(0.6, [80.0, 220.0]))
		puff["blend_mode"] = "ALPHA"
		loop.append(puff)
		end.append(_once("end.wave_" + side[0], "fx.air_wave_b", at, 3, 2.0, 0.8, _air(side[1], 0.8, 160.0, 440.0, 300.0, 700.0)))
	return _phases(START_SEC, start, loop, 1.0, end)


## Contact: sparks burst between the two cars and fall on the road, the air is slapped out on that side.
func _grind(side: float) -> Dictionary:
	var at := Vector2(112.0 * side, -70.0)
	var hot := [1.0, 0.62, 0.2, 1.0]
	var outward := fposmod(130.0 * side, 360.0) # out and backwards
	var spray := {"size_start": 46.0, "size_end": 11.0, "size_multiplier_min": 0.5, "size_multiplier_max": 1.7, "color_rgba": hot, "emitter": {"shape": "BOX", "size": [40.0, 200.0]},
		"direction_degrees": outward, "spread_degrees": 110.0, "speed_min": 150.0, "speed_max": 1300.0, "rotation_max_degrees": 360.0}
	var flash := _particle("one_shot.flash", "fx.wheel_to_wheel_contact_flash", at, 7, {"burst_count": 1.0, "lifetime_seconds": 0.3, "size_start": 280.0, "size_end": 380.0, "color_rgba": [1.0, 0.6, 0.22, 1.0], "rotation_max_degrees": 360.0})
	flash["render_plane"] = "OVER_VEHICLE"
	var over := _particle("one_shot.sparks_over", "fx.talent_impact_ember", at, 6, {"burst_count": 9.0, "lifetime_seconds": 0.45})
	over["parameters"].merge(spray, true)
	over["render_plane"] = "OVER_VEHICLE"
	var rain := _world("one_shot.sparks", "fx.talent_impact_ember", at, 5, 55.0, 0.8, spray)
	rain["parameters"]["max_particles"] = 45.0
	return _phases(0.9, [flash, over, rain,
		_once("one_shot.burst", "fx.talent_impact_ember", at, 5, 24.0, 1.2, spray),
		_once("one_shot.glow", AURA, at, 2, 1.0, 0.8, {"size_start": 260.0, "size_end": 380.0, "alpha_start": 0.75, "color_rgba": [1.0, 0.42, 0.06, 1.0]}),
		_once("one_shot.wave", "fx.air_wave_a", Vector2(95.0 * side, -40.0), 3, 3.0, 0.7, _air(side, 1.0, 180.0, 480.0, 420.0, 1050.0)),
		_once("one_shot.puff", "fx.race_road_smoke_puff", at, 1, 4.0, 1.0, _puff(0.35, [70.0, 240.0]), "ALPHA")], [], 0.05, [])


## A crescent of air leaving the flank on `side`, growing and thinning.
func _air(side: float, alpha: float, size: float, size_end: float, slow: float, fast: float) -> Dictionary:
	var turn := 0.0 if side < 0.0 else 180.0
	return {"emitter": {"shape": "BOX", "size": [20.0, 190.0]}, "size_start": size, "size_end": size_end, "size_multiplier_min": 0.75, "size_multiplier_max": 1.2,
		"alpha_start": alpha, "color_rgba": [0.94, 0.97, 1.0, 1.0], "direction_degrees": fposmod(90.0 * side, 360.0), "spread_degrees": 30.0, "speed_min": slow, "speed_max": fast,
		"rotation_min_degrees": turn - 14.0, "rotation_max_degrees": turn + 14.0}


func _puff(alpha: float, box: Array) -> Dictionary:
	return {"emitter": {"shape": "BOX", "size": box}, "size_start": 95.0, "size_end": 250.0, "size_multiplier_min": 0.7, "size_multiplier_max": 1.35, "alpha_start": alpha,
		"direction_degrees": 180.0, "spread_degrees": 360.0, "speed_min": 20.0, "speed_max": 190.0, "rotation_max_degrees": 360.0,
		"angular_velocity_min_degrees_per_second": -40.0, "angular_velocity_max_degrees_per_second": 40.0}


# --- Sandwich Escape: shot out of a narrow gap. Straight lines only, left on the road; nothing in front of the car

const YELLOW := [1.0, 0.8, 0.12, 1.0]
const PALE_YELLOW := [1.0, 0.94, 0.45, 1.0]

func _sandwich() -> Dictionary:
	var start := [
		_glow("start.body", Vector2.ZERO, Vector2(700, 940), 0, 0.85, "fx.road_glow_yellow", [_tm("start.body.in", "VISUAL_OPACITY_MULTIPLIER", 0.05, 0.3, 0.0, 1.0)]),
		_glow("start.road", Vector2(0.0, 420.0), Vector2(480, 1500), 0, 0.7, "fx.road_glow_yellow", [_tm("start.road.in", "VISUAL_OPACITY_MULTIPLIER", 0.05, 0.4, 0.0, 1.0)]),
		_once("start.flash", AURA, Vector2.ZERO, 1, 1.0, 0.55, {"size_start": 260.0, "size_end": 620.0, "alpha_start": 0.9, "color_rgba": YELLOW})]
	var loop := [
		_glow("loop.body", Vector2.ZERO, Vector2(700, 940), 0, 0.85, "fx.road_glow_yellow", _breathe("loop.body", 0.6)),
		_glow("loop.road", Vector2(0.0, 420.0), Vector2(480, 1500), 0, 0.7, "fx.road_glow_yellow", _breathe("loop.road", 0.5, true)),
		_dart("loop.dart_a", YELLOW, 5.3, 105.0), _dart("loop.dart_b", PALE_YELLOW, 4.1, 70.0),
		_world("loop.sparks", "fx.talent_impact_ember", Vector2(0.0, 260.0), 5, 12.0, 0.7, _shot_spark())]
	var end := [_once("end.flash", AURA, Vector2(0.0, 100.0), 1, 1.0, 0.7, {"size_start": 420.0, "size_end": 520.0, "alpha_start": 0.7, "color_rgba": YELLOW}),
		_once("end.sparks", "fx.talent_impact_ember", Vector2(0.0, 200.0), 5, 14.0, 0.9, _shot_spark())]
	for line in [["l", -98.0, 6.1, YELLOW, 0.95], ["c", 0.0, 5.3, PALE_YELLOW, 0.8], ["r", 98.0, 6.7, YELLOW, 0.95]]:
		var at := Vector2(line[1], 330.0)
		start.append(_world("start.beam_" + line[0], "fx.light_beam", at, 3, line[2], 1.1, _line(line[3], line[4])))
		loop.append(_world("loop.beam_" + line[0], "fx.light_beam", at, 3, line[2], 1.1, _line(line[3], line[4])))
		var last := _line(line[3], line[4])
		last.merge({"size_start": 420.0, "size_end": 560.0}, true)
		end.append(_once("end.beam_" + line[0], "fx.light_beam", at, 3, 1.0, 0.8, last))
	for side in [["l", -1.0], ["r", 1.0]]:
		# the neighbours are pushed away: two fast yellow walls and sparks thrown straight sideways
		var wall := _air(side[1], 1.0, 210.0, 560.0, 500.0, 1250.0)
		wall.merge({"color_rgba": YELLOW, "spread_degrees": 8.0, "emitter": {"shape": "BOX", "size": [20.0, 70.0]}}, true)
		start.append(_once("start.push_" + side[0], "fx.air_wave_a", Vector2(90.0 * side[1], 0.0), 4, 4.0, 0.6, wall))
		var thrown := _shot_spark()
		thrown.merge({"direction_degrees": fposmod(90.0 * side[1], 360.0), "spread_degrees": 50.0, "emitter": {"shape": "BOX", "size": [40.0, 380.0]}, "speed_min": 300.0, "speed_max": 1500.0}, true)
		start.append(_once("start.sparks_" + side[0], "fx.talent_impact_ember", Vector2(90.0 * side[1], 0.0), 5, 10.0, 0.7, thrown))
	return _phases(START_SEC, start, loop, 0.9, end)


## A straight line of light lying on the road: no drift, no turn.
func _line(color: Array, alpha: float) -> Dictionary:
	return {"emitter": {"shape": "BOX", "size": [10.0, 30.0]}, "size_start": 330.0, "size_end": 330.0, "size_multiplier_min": 0.9, "size_multiplier_max": 1.15,
		"alpha_start": alpha, "color_rgba": color}


## A short bolt of light shot straight back along the lines.
func _dart(id: String, color: Array, rate: float, half_width: float) -> Dictionary:
	return _particle(id, "fx.light_beam", Vector2(0.0, 180.0), 4, {"emission_mode": "CONTINUOUS", "emission_rate_per_second": rate, "max_particles": 3.0, "lifetime_seconds": 0.36,
		"emitter": {"shape": "BOX", "size": [half_width * 2.0, 20.0]}, "size_start": 150.0, "size_end": 260.0, "size_multiplier_min": 0.7, "size_multiplier_max": 1.3, "color_rgba": color,
		"direction_degrees": 180.0, "speed_min": 1900.0, "speed_max": 2500.0})


func _shot_spark() -> Dictionary:
	return {"emitter": {"shape": "BOX", "size": [230.0, 60.0]}, "size_start": 30.0, "size_end": 7.0, "size_multiplier_min": 0.5, "size_multiplier_max": 1.5, "color_rgba": PALE_YELLOW,
		"direction_degrees": 180.0, "spread_degrees": 14.0, "speed_min": 250.0, "speed_max": 1200.0, "rotation_max_degrees": 360.0}


# --- Shockwave, the car that fires it: one big set of blue rings on the road where it fired. No LOOP, no END

const BLUE := [0.3, 0.62, 1.0, 1.0]
const PALE_BLUE := [0.65, 0.88, 1.0, 1.0]
const REACH := 1250.0 # gameplay radius 100 on the road, in source px (the ring line of fx.shockwave_ring is at 231 / 256)

func _shockwave() -> Dictionary:
	var edge := REACH * 256.0 / 231.0
	var layers := [
		_ring("start.reach", "fx.shockwave_ring", 200.0, edge, 0.95, 1.0, BLUE),
		_ring("start.reach_glow", "fx.shockwave_ground_rings", 180.0, REACH, 1.15, 1.0, PALE_BLUE),
		_ring("start.second", "fx.shockwave_ring", 120.0, edge * 0.62, 1.35, 0.9, BLUE),
		_ring("start.rings", "fx.shockwave_ground_rings", 140.0, 760.0, 1.6, 1.0, PALE_BLUE),
		_ring("start.inner", "fx.shockwave_ground_rings", 60.0, 420.0, 1.9, 1.0, PALE_BLUE),
		_once("start.glow", AURA, Vector2.ZERO, 0, 1.0, 1.1, {"size_start": 420.0, "size_end": 1150.0, "alpha_start": 0.5, "color_rgba": [0.15, 0.4, 1.0, 1.0]}),
		_once("start.mist", "fx.energy_mist_a", Vector2.ZERO, 1, 4.0, 1.5, {"emitter": {"shape": "BOX", "size": [500.0, 500.0]}, "size_start": 190.0, "size_end": 460.0, "alpha_start": 0.3, "color_rgba": BLUE,
			"spread_degrees": 360.0, "speed_min": 100.0, "speed_max": 420.0, "rotation_max_degrees": 360.0, "size_multiplier_min": 0.7, "size_multiplier_max": 1.3}),
		_once("start.embers", "fx.talent_impact_ember", Vector2.ZERO, 5, 22.0, 1.2, _blue_spark(250.0, 1300.0))]
	for picture in ["b", "d"]:
		layers.append(_once("start.arc_" + picture, "fx.bolt_blue_" + picture, Vector2.ZERO, 4, 2.0, 0.4, {"emitter": {"shape": "BOX", "size": [760.0, 760.0]}, "size_start": 150.0, "size_end": 190.0,
			"size_multiplier_min": 0.6, "size_multiplier_max": 1.4, "spread_degrees": 360.0, "speed_min": 200.0, "speed_max": 700.0, "rotation_max_degrees": 360.0}))
	return _phases(0.7, layers, [], 0.05, [])


func _ring(id: String, tex: String, size: float, size_end: float, life: float, alpha: float, color: Array) -> Dictionary:
	return _once(id, tex, Vector2.ZERO, 3, 1.0, life, {"size_start": size, "size_end": size_end, "alpha_start": alpha, "color_rgba": color, "rotation_max_degrees": 360.0,
		"angular_velocity_min_degrees_per_second": -12.0, "angular_velocity_max_degrees_per_second": 12.0})


func _blue_spark(slow: float, fast: float) -> Dictionary:
	return {"emitter": {"shape": "BOX", "size": [220.0, 400.0]}, "size_start": 34.0, "size_end": 8.0, "size_multiplier_min": 0.5, "size_multiplier_max": 1.6, "color_rgba": PALE_BLUE,
		"spread_degrees": 360.0, "speed_min": slow, "speed_max": fast, "rotation_max_degrees": 360.0}


# --- Shockwave, the car that was hit: blue electricity inside the car, unstable glow, smoke left where it was hit

func _impact() -> Dictionary:
	var start := [
		_glow("start.body", Vector2.ZERO, Vector2(720, 960), 0, 1.0, "fx.road_glow_blue", []),
		_once("start.flash", AURA, Vector2.ZERO, 1, 1.0, 0.5, {"size_start": 280.0, "size_end": 480.0, "alpha_start": 0.6, "color_rgba": BLUE}),
		_once("start.smoke", "fx.race_road_smoke_puff", Vector2(0.0, 40.0), 2, 6.0, 1.5, _smoke_lump(), "ALPHA"),
		_once("start.embers", "fx.talent_impact_ember", Vector2.ZERO, 5, 18.0, 1.0, _blue_spark(200.0, 1200.0)),
		_hit_arcs("start.bolts_a", "a", 2.0, 0.3), _hit_arcs("start.bolts_d", "d", 2.0, 0.6)]
	var flicker := [_mod("loop.body.slow", _src("slow"), -1.0, 1.0, 0.45, 1.0, "VISUAL_OPACITY_MULTIPLIER"), _mod("loop.body.flutter", _src("flutter"), -1.0, 1.0, 0.5, 1.0, "VISUAL_OPACITY_MULTIPLIER"),
		_mod("loop.body.shiver", _src("shiver"), -1.0, 1.0, 0.65, 1.0, "VISUAL_OPACITY_MULTIPLIER"), _mod("loop.body.swell", _src("shiver"), -1.0, 1.0, 0.92, 1.08, "TRANSFORM_SCALE_X")]
	var loop := [
		_glow("loop.body", Vector2.ZERO, Vector2(720, 960), 0, 1.0, "fx.road_glow_blue", flicker),
		_world("loop.embers", "fx.talent_impact_ember", Vector2.ZERO, 5, 9.0, 0.8, _blue_spark(60.0, 500.0))]
	for row in [["a", 1.3], ["b", 1.9], ["c", 1.7], ["d", 1.6], ["e", 1.3]]: # together under 8 flashes a second
		var arc := _arcs("loop.arc_" + row[0], row[0], row[1])
		arc["parameters"].merge({"sprite_asset_ref": "fx.bolt_blue_" + row[0], "size_start": 200.0, "size_end": 215.0, "lifetime_seconds": 0.22, "emitter": {"shape": "BOX", "size": [130.0, 300.0]}}, true)
		loop.append(arc)
	for row in [["b", 1.9], ["d", 1.6]]:
		loop.append(_particle("loop.arc_light_" + row[0], AURA, Vector2.ZERO, 1, {"emission_mode": "CONTINUOUS", "emission_rate_per_second": row[1], "max_particles": 1.0,
			"lifetime_seconds": 0.26, "size_start": 440.0, "size_end": 500.0, "alpha_start": 0.7, "color_rgba": BLUE}))
	var end := [
		_once("end.flash", AURA, Vector2.ZERO, 1, 1.0, 0.6, {"size_start": 420.0, "size_end": 520.0, "alpha_start": 0.6, "color_rgba": BLUE}),
		_hit_arcs("end.bolts", "c", 2.0, 0.3), _once("end.embers", "fx.talent_impact_ember", Vector2.ZERO, 5, 12.0, 0.9, _blue_spark(100.0, 700.0))]
	return _phases(0.25, start, loop, 0.9, end)


func _smoke_lump() -> Dictionary:
	return {"emitter": {"shape": "BOX", "size": [330.0, 420.0]}, "size_start": 85.0, "size_end": 210.0, "size_multiplier_min": 0.65, "size_multiplier_max": 1.35, "alpha_start": 0.6,
		"color_rgba": [0.86, 0.93, 1.0, 1.0], "spread_degrees": 360.0, "speed_min": 30.0, "speed_max": 260.0, "rotation_max_degrees": 360.0,
		"angular_velocity_min_degrees_per_second": -30.0, "angular_velocity_max_degrees_per_second": 30.0}


func _hit_arcs(id: String, picture: String, count: float, life: float) -> Dictionary:
	var layer := _bolts(id, picture, count, life)
	layer["parameters"].merge({"sprite_asset_ref": "fx.bolt_blue_" + picture, "size_start": 175.0, "size_end": 210.0}, true)
	return layer


# --- Shared parts

## One burst left on the road.
func _once(id: String, tex: String, at: Vector2, sort: int, count: float, life: float, p: Dictionary, blend := "ADDITIVE") -> Dictionary:
	var params := p.duplicate()
	params.merge({"burst_count": count, "emission_mode": "BURST", "lifetime_seconds": life}, true)
	var layer := _particle(id, tex, at, sort, params, blend)
	layer["space_mode"] = WORLD
	return layer


## A streak of light lying on the road along the car's path.
func _trail(color: Array, alpha: float, drift: float) -> Dictionary:
	return {"emitter": {"shape": "BOX", "size": [130.0, 60.0]}, "size_start": 330.0, "size_end": 300.0, "size_multiplier_min": 0.75, "size_multiplier_max": 1.25,
		"alpha_start": alpha, "color_rgba": color, "direction_degrees": 180.0, "spread_degrees": 150.0, "speed_min": 0.0, "speed_max": drift,
		"rotation_min_degrees": -7.0, "rotation_max_degrees": 7.0, "angular_velocity_min_degrees_per_second": -8.0, "angular_velocity_max_degrees_per_second": 8.0}


func _mist(color: Array, alpha: float) -> Dictionary:
	return {"emitter": {"shape": "BOX", "size": [200.0, 80.0]}, "size_start": 150.0, "size_end": 320.0, "size_multiplier_min": 0.7, "size_multiplier_max": 1.3,
		"alpha_start": alpha, "color_rgba": color, "direction_degrees": 180.0, "spread_degrees": 120.0, "speed_min": 20.0, "speed_max": 160.0,
		"rotation_max_degrees": 360.0, "angular_velocity_min_degrees_per_second": -35.0, "angular_velocity_max_degrees_per_second": 35.0}


func _fleck(color: Array, size: float, size_end: float) -> Dictionary:
	return {"emitter": {"shape": "BOX", "size": [270.0, 300.0]}, "size_start": size, "size_end": size_end, "size_multiplier_min": 0.5, "size_multiplier_max": 1.7,
		"color_rgba": color, "direction_degrees": 180.0, "spread_degrees": 130.0, "speed_min": 60.0, "speed_max": 520.0,
		"rotation_max_degrees": 360.0, "angular_velocity_min_degrees_per_second": -120.0, "angular_velocity_max_degrees_per_second": 120.0}


func _world(id: String, tex: String, at: Vector2, sort: int, rate: float, life: float, p: Dictionary) -> Dictionary:
	var params := {"emission_mode": "CONTINUOUS", "emission_rate_per_second": rate, "lifetime_seconds": life, "max_particles": float(ceili(rate * life) + 1)}
	params.merge(p, true)
	var layer := _particle(id, tex, at, sort, params)
	layer["space_mode"] = WORLD
	return layer


## Soft light of size (width, length) lying on the road under the car.
func _glow(id: String, at: Vector2, size: Vector2, sort: int, opacity: float, tex: String, mods: Array, pivot := Vector2.ZERO) -> Dictionary:
	return _sprite(id, tex, at, size / AURA_PX, sort, opacity, mods, pivot)


func _breath() -> Array:
	return [_osc("slow", 0.43), _osc("slower", 0.29, 110.0), _osc("flutter", 1.31, 40.0)]


## Irregular brightness: waves without a common period multiplied.
func _breathe(id: String, low: float, other := false) -> Array:
	var pair := ["slower", "flutter"] if other else ["slow", "flutter"]
	return [_mod(id + ".breath", _src(pair[0]), -1.0, 1.0, low, 1.0, "VISUAL_OPACITY_MULTIPLIER"),
		_mod(id + ".flutter", _src(pair[1]), -1.0, 1.0, 0.82, 1.0, "VISUAL_OPACITY_MULTIPLIER"),
		_mod(id + ".swell", _src(pair[0]), -1.0, 1.0, 0.94, 1.06, "TRANSFORM_SCALE_X")]


## One ribbon lane through the points (mirrored for side -1). Cubics with C1 joins; a strand starts every `interval` seconds.
func _lane(id: String, points: Array, side: float, plane: String, native: bool, brightness: float, half_width: float, length: float, speed: float, interval: float, delay: float, red := false) -> Dictionary:
	var p := []
	for point in points: p.append(Vector2(point.x * side, point.y))
	var tangents := []
	for i in p.size():
		tangents.append((p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]) * (0.5 if i > 0 and i < p.size() - 1 else 1.0) / 3.0)
	var curves := []
	var travel := 0.0
	for i in p.size() - 1:
		travel += p[i].distance_to(p[i + 1])
		var cubic := []
		for v in [p[i], p[i] + tangents[i], p[i + 1] - tangents[i + 1], p[i + 1]]: cubic.append([v.x, v.y])
		curves.append(cubic)
	var params := {"profile_version": 2, "curves": curves, "delay": delay, "interval": interval, "length": length, "speed": speed,
		"cap": ceili((travel * 1.05 + length) / speed / interval) + 1, "brightness": brightness, "half_width": half_width, "seed": 0,
		"texture_mode": "NATIVE_STRAND" if native else "PROCEDURAL_RG", "texture_phase": fmod(delay * 2.7, 1.0),
		"texture_asset_ref": "fx.solo_run_flow_strand_v1" if native else "fx.curve_flow_filaments_v1"}
	if red: params.merge({"core_rgb": FLOW_CORE, "halo_rgb": FLOW_HALO})
	return {"id": "loop." + id, "type": "CURVE_FLOW", "enabled": true, "importance": "CORE", "anchors": ["CENTER"], "blend_mode": "ADDITIVE",
		"render_plane": plane, "sort_order": 0, "space_mode": "VEHICLE_LOCAL", "parameters": params,
		"transform": {"offset": [0.0, 0.0], "rotation_degrees": 0.0, "scale": [1.0, 1.0]}}


func _write_ribbon(id: String, display_name: String, lanes: Array) -> bool:
	return _save({"schema_version": 1, "preset_id": id, "display_name": display_name, "category": "RACE_TALENT", "default_space_mode": "VEHICLE_LOCAL",
		"lifecycle": {"mode": "START_LOOP_END"}, "runtime_inputs": [],
		"phases": {"start": {"duration_seconds": 0.0, "layers": []}, "loop": {"layers": lanes}, "end": {"duration_seconds": 0.001, "layers": []}}})


func _write(id: String, display_name: String, phases: Dictionary, inputs: Array, sources: Array) -> bool:
	return _save({"schema_version": 1, "preset_id": id, "display_name": display_name, "category": "RACE_TALENT",
		"default_space_mode": "VEHICLE_LOCAL", "lifecycle": {"mode": "START_LOOP_END"}, "runtime_inputs": inputs,
		"runtime_modulation_sources": [_phase("t", 1.0 / PERIOD)] + sources, "phases": phases})


func _save(preset: Dictionary) -> bool:
	var f := FileAccess.open("res://presets/examples/%s.vfx.json" % preset.preset_id, FileAccess.WRITE)
	f.store_string(JSON.stringify(preset, "  ", true) + "\n")
	f.close()
	var result: VfxResult = preload("res://src/app/vfx_preset_pipeline.gd").new().build_document_from_value(preset)
	var phases: Dictionary = preset.phases
	print("%s layers %d/%d/%d -> %s" % [preset.preset_id, phases.start.layers.size(), phases.loop.layers.size(), phases.end.layers.size(), "VALID" if result.success else "INVALID"])
	for issue in result.issues: print("  ", issue.code, " ", issue.message, " ", issue.json_pointer)
	return result.success


func _phases(start_seconds: float, start: Array, loop: Array, end_seconds: float, end: Array) -> Dictionary:
	return {"start": {"duration_seconds": start_seconds, "layers": start}, "loop": {"layers": loop}, "end": {"duration_seconds": end_seconds, "layers": end}}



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


