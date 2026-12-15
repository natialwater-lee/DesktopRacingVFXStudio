extends "res://tools/talent_v2_preset_generator.gd"
# Special equipment of VFX batch 4-B (2026-12-16), built like the talents of 4-A v2 (see the parent script). Run:
#   godot --headless --path <studio> --script res://tools/equipment_v2_preset_generator.gd
# Super Booster Mk.IV (also worn by Mk.V). START = the 0.5 s in which the machine unfolds, LOOP = thrust, END = it folds.
#   START  energy from all around is sucked into the nozzles; in the last 0.08 s all light is pulled together into them
#   LOOP   both jets burst out to more than full length at once, then settle. RING_HZ times a second a ring is shot backwards;
#          each one flashes at the nozzles and kicks the jets a little longer. Jets leave the nozzles straight, only the tail
#          swings with the turn (late: TURN_LAG_SECONDS in the Game's VfxEffectInstance). Glowing lines stay on the road under
#          the jets and cool down; blue light on the road, sparks scattered behind
#   END    one last big ring, the jets shrink back into the nozzles

const CHARGE_SEC := 0.5
const GATHER_SEC := 0.08
const RING_HZ := 6.0 # CHARGE_SEC * RING_HZ is whole, so the "beat" source starts anew with every ring
const JET_LENGTH := 1060.0
const JET_WIDTH := 138.0
const JET_SWING := 42.0 # px of the picture at the tail end, in a full turn
const NOZZLES := Vector2(0.0, 86.67) # source px from REAR_CENTER: between the Game's two flame sockets
const NOZZLE_L := -72.0
const NOZZLE_R := 70.22
const ICE := [0.6, 0.86, 1.0, 1.0]
const DEEP := [0.2, 0.5, 1.0, 1.0]
const WARM := [1.0, 0.66, 0.3, 1.0]


func _generate() -> bool:
	category = "SPECIAL_EQUIPMENT"
	return _write("equipment.super_booster.mk4", "Super Booster Mk.IV", _booster(1.0), ["turn_rate_normalized"], [_phase("clock", 0.05), _phase("beat", RING_HZ)] + _breath())


## k: size of everything that grows with the mark.
func _booster(k: float) -> Dictionary:
	var road := NOZZLES + Vector2(0.0, 330.0 * k)
	var start := [
		_glow("start.road", NOZZLES, Vector2(900, 900) * k, 0, 1.0, "fx.road_glow_blue", [_tm("start.road.in", "VISUAL_OPACITY_MULTIPLIER", 0.0, 0.5, 0.0, 1.0),
			_tm("start.road.x", "TRANSFORM_SCALE_X", 0.0, 0.5, 1.25, 0.8), _tm("start.road.y", "TRANSFORM_SCALE_Y", 0.0, 0.5, 1.25, 0.8)] + _gather("start.road", 1.0, 0.3)),
		# the light pulled together: falls from wide onto the nozzles
		_glow("start.gather", NOZZLES, Vector2(1150, 1150) * k, 5, 1.0, "fx.road_glow_blue", [_tm("start.gather.in", "VISUAL_OPACITY_MULTIPLIER", CHARGE_SEC - GATHER_SEC - 0.03, CHARGE_SEC - 0.04, 0.0, 1.0)] + _gather("start.gather", 1.0, 0.16))]
	# light rays and grains from every side, faster and brighter the closer they get
	for row in [["side_l", 270.0, 560.0], ["side_r", 90.0, 560.0], ["rear_l", 222.0, 640.0], ["rear_r", 138.0, 640.0], ["rear", 180.0, 680.0]]:
		start.append(_inhale("start.ray_" + row[0], "fx.booster_flame_b", row[1], row[2] * k, 24.0, 0.3, 150.0 * k, 75.0, ICE))
	for row in [["l", 250.0, 520.0], ["r", 110.0, 520.0], ["front_l", 318.0, 560.0], ["front_r", 42.0, 560.0]]:
		start.append(_inhale("start.grain_" + row[0], "fx.talent_impact_ember", row[1], row[2] * k, 30.0, 0.32, 34.0, 16.0, ICE))
	start.append(_local("start.cloud", "fx.energy_mist_a", NOZZLES, 1, 22.0, 0.32, {"size_start": 560.0 * k, "size_end": 90.0, "alpha_start": 0.15, "alpha_end": 1.0, "color_rgba": DEEP,
		"rotation_max_degrees": 360.0, "angular_velocity_min_degrees_per_second": 120.0, "angular_velocity_max_degrees_per_second": 260.0}))
	var loop := [
		_glow("loop.road", road, Vector2(620, 1350) * k, 0, 1.0, "fx.road_glow_blue", _breathe("loop.road", 0.85)),
		_glow("loop.body", NOZZLES, Vector2(760, 720) * k, 0, 0.8, "fx.road_glow_blue", _breathe("loop.body", 0.6, true)),
		# ignition: two rings at once, a blast of light, sparks
		_once("loop.burst_flash", AURA, NOZZLES, 2, 1.0, 0.45, {"size_start": 240.0 * k, "size_end": 640.0 * k, "alpha_start": 1.0, "color_rgba": DEEP}),
		_once("loop.burst_ring", "fx.booster_blast_ring_a", NOZZLES + Vector2(0.0, 40.0), 4, 1.0, 0.6, _blast(210.0 * k, 720.0 * k, 420.0)),
		_once("loop.burst_sparks", "fx.talent_impact_ember", NOZZLES, 5, 26.0, 0.8, _scatter(34.0, 300.0, 1700.0, 100.0, ICE)),
		# the pulse: a ring on every beat, with every fourth a much bigger one
		_world("loop.rings", "fx.booster_blast_ring_b", NOZZLES + Vector2(0.0, 30.0), 4, RING_HZ, 0.5, _blast(170.0 * k, 480.0 * k, 480.0)),
		_world("loop.rings_big", "fx.booster_blast_ring_a", NOZZLES + Vector2(0.0, 30.0), 4, RING_HZ / 4.0, 0.6, _blast(200.0 * k, 680.0 * k, 420.0)),
		_world("loop.mist", "fx.energy_mist_b", NOZZLES + Vector2(0.0, 220.0), 1, 5.0, 0.7, _merged(_mist(DEEP, 0.22), {"emitter": {"shape": "BOX", "size": [150.0, 80.0]}, "size_start": 130.0 * k, "size_end": 330.0 * k})),
		_world("loop.sparks", "fx.talent_impact_ember", NOZZLES + Vector2(0.0, 60.0), 5, 34.0, 0.75, _scatter(30.0, 150.0, 1300.0, 80.0, ICE)),
		_world("loop.sparks_warm", "fx.talent_impact_ember", NOZZLES + Vector2(0.0, 60.0), 5, 8.3, 0.65, _scatter(26.0, 150.0, 900.0, 60.0, WARM))]
	var end := [
		_once("end.ring", "fx.booster_blast_ring_a", NOZZLES + Vector2(0.0, 40.0), 4, 1.0, 0.7, _blast(200.0 * k, 820.0 * k, 350.0)),
		_once("end.flash", AURA, NOZZLES, 2, 1.0, 0.5, {"size_start": 420.0 * k, "size_end": 620.0 * k, "alpha_start": 0.9, "color_rgba": DEEP}),
		_once("end.sparks", "fx.talent_impact_ember", NOZZLES, 5, 22.0, 0.9, _scatter(30.0, 100.0, 1200.0, 110.0, ICE))]
	for nozzle in [["l", NOZZLE_L, 19.0, 11.9], ["r", NOZZLE_R, 17.3, 13.1]]:
		var at := NOZZLES + Vector2(nozzle[1], 0.0)
		start.append(_glow("start.flare_" + nozzle[0], at, Vector2(230, 230) * k, 6, 1.0, "fx.super_booster_flare", _swell("start.flare_" + nozzle[0])))
		loop.append(_jet("loop.jet_" + nozzle[0], at, k))
		loop.append(_glow("loop.flash_" + nozzle[0], at + Vector2(0.0, 10.0), Vector2(250, 250) * k, 7, 1.0, "fx.super_booster_flare", [_kick("loop.flash_%s.o" % nozzle[0], "VISUAL_OPACITY_MULTIPLIER", 0.4, 1.0, 0.45),
			_kick("loop.flash_%s.x" % nozzle[0], "TRANSFORM_SCALE_X", 0.4, 1.0, 0.6), _kick("loop.flash_%s.y" % nozzle[0], "TRANSFORM_SCALE_Y", 0.4, 1.0, 0.6)]))
		# fire running through the jet, faint and straight
		loop.append(_local("loop.core_" + nozzle[0], "fx.booster_flame_a", at + Vector2(0.0, 80.0), 6, nozzle[2], 0.2, _tongue(130.0 * k, 165.0 * k, 1500.0, 1800.0, 0.65)))
		# the road under the jet glows and cools: short white-blue line, longer lasting blue one
		loop.append(_world("loop.heat_" + nozzle[0], "fx.booster_heat_mark", at + Vector2(0.0, 120.0), 1, 20.0, 0.5, _mark(235.0, ICE, 0.7)))
		loop.append(_world("loop.heat_cool_" + nozzle[0], "fx.booster_heat_mark", at + Vector2(0.0, 120.0), 1, 14.0, 0.9, _mark(336.0, DEEP, 0.8)))
		# pulled back into the nozzle: the middle moves forward as fast as half the length shrinks
		end.append(_particle("end.fire_" + nozzle[0], "fx.booster_jet_long", at + Vector2(0.0, JET_LENGTH * 0.5 * k), 4, {"burst_count": 1.0, "lifetime_seconds": 0.22, "size_start": JET_LENGTH * 0.5 * k, "size_end": 40.0,
			"alpha_start": 1.0, "alpha_end": 0.8, "direction_degrees": 0.0, "speed_min": (JET_LENGTH * 0.5 * k - 40.0) / 0.22, "speed_max": (JET_LENGTH * 0.5 * k - 40.0) / 0.22}, "ALPHA"))
	for layer in start + loop + end: layer["anchors"] = ["REAR_CENTER"]
	return _phases(CHARGE_SEC, start, loop, 0.5, end)


func _merged(a: Dictionary, b: Dictionary) -> Dictionary:
	a.merge(b, true)
	return a


## The jet of one nozzle: bursts out, settles, kicks with every ring; straight at the nozzle, the tail swings.
func _jet(id: String, at: Vector2, k: float) -> Dictionary:
	var scale := Vector2(JET_WIDTH / 34.0, JET_LENGTH / 256.0) * k
	var pivot := Vector2(0.0, -124.0)
	var layer := _sprite(id, "fx.booster_jet_long", at - pivot * scale, scale, 3, 1.0, [_at(id + ".out", "TRANSFORM_SCALE_Y", 0.5, 0.55, 0.12, 1.35), _at(id + ".settle", "TRANSFORM_SCALE_Y", 0.62, 0.9, 1.0, 0.74),
		_at(id + ".out_x", "TRANSFORM_SCALE_X", 0.5, 0.85, 1.35, 1.0), _kick(id + ".kick", "TRANSFORM_SCALE_Y", 0.55, 1.14, 1.0), _kick(id + ".kick_x", "TRANSFORM_SCALE_X", 0.55, 1.08, 1.0),
		_mod(id + ".turn", {"type": "RUNTIME_INPUT", "input": "turn_rate_normalized"}, -0.2, 0.2, -JET_SWING, JET_SWING, "VISUAL_BEND_OFFSET_X")], pivot, "ALPHA")
	layer["visual_bend"] = {"axis": "LOCAL_Y_POSITIVE", "start_ratio": 0.3, "curve": "QUADRATIC", "span_source_px": 250.0}
	layer["modulation_clamps"] = [{"target": "VISUAL_BEND_OFFSET_X", "min_effective": -JET_SWING, "max_effective": JET_SWING}]
	return layer


## Like _tm for things that happen once in LOOP ("t" starts again every PERIOD, this clock after 20 s).
func _at(id: String, target: String, from: float, until: float, a: float, b: float) -> Dictionary:
	return _mod(id, _src("clock"), from * 0.05, until * 0.05, a, b, target)


## Jumps to `high` with every ring, back at `low` after `part` of the beat.
func _kick(id: String, target: String, part: float, high: float, low: float) -> Dictionary:
	return _mod(id, _src("beat"), 0.0, part, high, low, target)


## The last GATHER_SEC of the charge: everything shrinks onto the nozzles.
func _gather(id: String, from: float, to: float) -> Array:
	return ["X", "Y"].map(func(axis: String) -> Dictionary: return _tm("%s.gather_%s" % [id, axis.to_lower()], "TRANSFORM_SCALE_" + axis, CHARGE_SEC - GATHER_SEC, CHARGE_SEC - 0.015, from, to))


func _mark(half_length: float, color: Array, alpha: float) -> Dictionary:
	return {"size_start": half_length, "size_end": half_length, "alpha_start": alpha, "color_rgba": color}


## Carried along with the car.
func _local(id: String, tex: String, at: Vector2, sort: int, rate: float, life: float, p: Dictionary) -> Dictionary:
	var layer := _world(id, tex, at, sort, rate, life, p)
	layer.erase("space_mode")
	return layer


## Pieces born `reach` away on the side `angle` (0 front, 90 right, 180 rear) that end in the nozzles.
func _inhale(id: String, tex: String, angle: float, reach: float, rate: float, life: float, size: float, size_end: float, color: Array) -> Dictionary:
	var out := Vector2.from_angle(deg_to_rad(angle - 90.0))
	return _local(id, tex, NOZZLES + out * reach, 5, rate, life, {"emitter": {"shape": "BOX", "size": [190.0, 190.0]}, "size_start": size, "size_end": size_end,
		"size_multiplier_min": 0.6, "size_multiplier_max": 1.35, "alpha_start": 0.25, "alpha_end": 1.0, "color_rgba": color, "direction_degrees": fposmod(angle + 180.0, 360.0),
		"spread_degrees": 10.0, "speed_min": reach / life * 0.8, "speed_max": reach / life, "rotation_min_degrees": angle + 168.0, "rotation_max_degrees": angle + 192.0})


## A ring thrown backwards over the road.
func _blast(size: float, size_end: float, speed: float) -> Dictionary:
	return {"size_start": size, "size_end": size_end, "size_multiplier_min": 0.85, "size_multiplier_max": 1.15, "alpha_start": 1.0, "direction_degrees": 180.0,
		"speed_min": speed * 0.85, "speed_max": speed * 1.15, "rotation_min_degrees": -7.0, "rotation_max_degrees": 7.0}


func _tongue(size: float, size_end: float, slow: float, fast: float, alpha: float) -> Dictionary:
	return {"emitter": {"shape": "BOX", "size": [24.0, 40.0]}, "size_start": size, "size_end": size_end, "size_multiplier_min": 0.8, "size_multiplier_max": 1.2, "alpha_start": alpha,
		"direction_degrees": 180.0 if fast > 0.0 else 0.0, "spread_degrees": 8.0, "speed_min": minf(absf(slow), absf(fast)), "speed_max": maxf(absf(slow), absf(fast)), "rotation_min_degrees": -5.0, "rotation_max_degrees": 5.0}


func _scatter(size: float, slow: float, fast: float, spread: float, color: Array) -> Dictionary:
	return {"emitter": {"shape": "BOX", "size": [190.0, 60.0]}, "size_start": size, "size_end": 6.0, "size_multiplier_min": 0.5, "size_multiplier_max": 1.7, "color_rgba": color,
		"direction_degrees": 180.0, "spread_degrees": spread, "speed_min": slow, "speed_max": fast, "rotation_max_degrees": 360.0}


## A nozzle filling with light over START.
func _swell(id: String) -> Array:
	var mods := [_tm(id + ".in", "VISUAL_OPACITY_MULTIPLIER", 0.0, 0.5, 0.1, 1.0)]
	for axis in ["X", "Y"]: mods.append(_tm(id + ".size_" + axis.to_lower(), "TRANSFORM_SCALE_" + axis, 0.05, 0.5, 0.35, 1.3))
	return mods
