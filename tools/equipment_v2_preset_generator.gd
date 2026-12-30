extends "res://tools/talent_v2_preset_generator.gd"
# Special equipment of VFX batch 4-B (2026-12-16), built like the talents of 4-A v2 (see the parent script). Run:
#   godot --headless --path <studio> --script res://tools/equipment_v2_preset_generator.gd
# START = the 0.5 s in which the equipment unfolds, LOOP = it works, END = it folds. Natural flame, air and energy: no clean beams.
# Super Booster: Mk.I/II (one nozzle, smallest), Mk.III, Mk.IV (also worn by Mk.V). Same shape and flicker, other size, reach and number of rings.
#   START  energy from all around is sucked into the nozzles, which get brighter and brighter
#   LOOP   fire runs out of both nozzles; rings of energy are shot backwards one after another, left on the road, growing
#          and tearing; blue light on the road, sparks scattered behind
#   END    one last big ring, the fire dies down

const CHARGE_SEC := 0.5
const FIRE_WIDTH := 1.2 # the fire is this much thicker than its pictures, not longer
# k: size and reach, at: middle of the Game's flame sockets (source px from REAR_CENTER), nozzles: their x, rings / rings_big: a second
const BOOSTERS := {
	"equipment.super_booster": {"name": "Super Booster", "k": 0.72, "at": Vector2(0.0, 89.1), "nozzles": [0.0], "rings": 4.1, "rings_big": 0.7},
	"equipment.super_booster.dual": {"name": "Dual Super Booster", "k": 0.86, "at": Vector2(0.0, 80.67), "nozzles": [-74.66, 72.88], "rings": 5.1, "rings_big": 0.9},
	"equipment.super_booster.mk4": {"name": "Super Booster Mk.IV", "k": 1.0, "at": Vector2(0.0, 86.67), "nozzles": [-72.0, 70.22], "rings": 6.1, "rings_big": 1.3}}
# one nozzle gets all the power: against one fire of Mk.IV it is this thick and long, its rings this big
const SINGLE_WIDTH := 1.4
const SINGLE_LENGTH := 0.9
const SINGLE_RINGS := 0.9
const TWIN_RINGS := 0.75 # two nozzles: each shoots its own rings, this big against one ring around both
const SINGLE_DENSITY := 1.6 # tongues a second: the thicker fire stays as bright
const ICE := [0.6, 0.86, 1.0, 1.0]
const DEEP := [0.2, 0.5, 1.0, 1.0]
const WARM := [1.0, 0.66, 0.3, 1.0]


func _generate() -> bool:
	category = "SPECIAL_EQUIPMENT"
	var ok := true
	for id in BOOSTERS: ok = _write(id, BOOSTERS[id].name, _booster(BOOSTERS[id]), [], _breath()) and ok
	ok = _write("equipment.rotor_lift.downwash", "Rotor Lift Downwash", _rotor(), [], [_phase("spin", 1.7)] + _breath()) and ok
	ok = _write("equipment.downforce_wing.wind_streak", "Downforce Wing Grip", _wing(), ["turn_rate_normalized"], _breath()) and ok
	ok = _write_ribbon("equipment.downforce_wing.vortex", "Downforce Wing Vortex", _vortex_lanes()) and ok
	ok = _write("equipment.tire_barrier.grip_field", "Tire Barrier Grip Field", _barrier(), [], [_phase("spin", 0.9), _phase("spin_b", 1.3)] + _breath()) and ok
	ok = _write("equipment.tire_barrier.catch", "Tire Barrier Catch", _catch(), [], []) and ok
	return ok


func _booster(mark: Dictionary) -> Dictionary:
	var k: float = mark.k
	var at_nozzles: Vector2 = mark.at
	var single: bool = mark.nozzles.size() == 1
	var fire := SINGLE_LENGTH if single else k
	var width := SINGLE_WIDTH if single else k
	var back := SINGLE_LENGTH if single else 1.0
	var dense := SINGLE_DENSITY if single else 1.0
	var ring := SINGLE_RINGS if single else k * TWIN_RINGS
	var road := at_nozzles + Vector2(0.0, 330.0 * k)
	var start := [
		_glow("start.road", at_nozzles, Vector2(900, 900) * k, 0, 1.0, "fx.road_glow_blue", [_tm("start.road.in", "VISUAL_OPACITY_MULTIPLIER", 0.0, 0.5, 0.0, 1.0),
			_tm("start.road.x", "TRANSFORM_SCALE_X", 0.0, 0.5, 1.25, 0.8), _tm("start.road.y", "TRANSFORM_SCALE_Y", 0.0, 0.5, 1.25, 0.8)])]
	# light rays and grains from every side, faster and brighter the closer they get
	for row in [["side_l", 270.0, 560.0], ["side_r", 90.0, 560.0], ["rear_l", 222.0, 640.0], ["rear_r", 138.0, 640.0], ["rear", 180.0, 680.0]]:
		start.append(_inhale(at_nozzles, "start.ray_" + row[0], "fx.booster_flame_b", row[1], row[2] * k, 24.0, 0.3, 150.0 * k, 75.0, ICE))
	for row in [["l", 250.0, 520.0], ["r", 110.0, 520.0], ["front_l", 318.0, 560.0], ["front_r", 42.0, 560.0]]:
		start.append(_inhale(at_nozzles, "start.grain_" + row[0], "fx.talent_impact_ember", row[1], row[2] * k, 30.0, 0.32, 34.0, 16.0, ICE))
	start.append(_local("start.cloud", "fx.energy_mist_a", at_nozzles, 1, 22.0, 0.32, {"size_start": 560.0 * k, "size_end": 90.0, "alpha_start": 0.15, "alpha_end": 1.0, "color_rgba": DEEP,
		"rotation_max_degrees": 360.0, "angular_velocity_min_degrees_per_second": 120.0, "angular_velocity_max_degrees_per_second": 260.0}))
	# every nozzle shoots its own rings, one after another, and a few much bigger ones (together under 8 a second)
	var burst := []
	var rings := []
	var last := []
	for index in mark.nozzles.size():
		var tag: String = "" if single else ["_l", "_r"][index]
		var at := at_nozzles + Vector2(mark.nozzles[index], 0.0)
		burst.append(_once("loop.burst_ring" + tag, "fx.booster_blast_ring_a", at + Vector2(0.0, 40.0), 4, 1.0, 0.6, _blast(210.0 * ring, 720.0 * ring, 420.0)))
		rings.append(_world("loop.rings" + tag, "fx.booster_blast_ring_b", at + Vector2(0.0, 30.0), 4, mark.rings, 0.55, _blast(150.0 * ring, 480.0 * ring, 480.0)))
		rings.append(_world("loop.rings_big" + tag, "fx.booster_blast_ring_a", at + Vector2(0.0, 30.0), 4, mark.rings_big, 0.7, _blast(200.0 * ring, 680.0 * ring, 420.0)))
		last.append(_once("end.ring" + tag, "fx.booster_blast_ring_a", at + Vector2(0.0, 40.0), 4, 1.0, 0.7, _blast(200.0 * ring, 820.0 * ring, 350.0)))
	var loop := [
		_glow("loop.road", road, Vector2(720, 1250) * k, 0, 1.0, "fx.road_glow_blue", _breathe("loop.road", 0.68)),
		_glow("loop.body", at_nozzles, Vector2(760, 720) * (SINGLE_LENGTH if single else k), 0, 0.8, "fx.road_glow_blue", _breathe("loop.body", 0.6, true)),
		# ignition: a blast of light, sparks
		_once("loop.burst_flash", AURA, at_nozzles, 2, 1.0, 0.45, {"size_start": 240.0 * k, "size_end": 640.0 * k, "alpha_start": 1.0, "color_rgba": DEEP})] + burst + [
		_once("loop.burst_sparks", "fx.talent_impact_ember", at_nozzles, 5, 26.0, 0.8, _scatter(34.0, 300.0, 1700.0, 100.0, ICE))] + rings + [
		_world("loop.mist", "fx.energy_mist_b", at_nozzles + Vector2(0.0, 220.0), 1, 8.3, 0.8, _merged(_mist(DEEP, 0.5), {"emitter": {"shape": "BOX", "size": [150.0, 80.0]}, "size_start": 130.0 * k, "size_end": 330.0 * k})),
		_world("loop.sparks", "fx.talent_impact_ember", at_nozzles + Vector2(0.0, 60.0), 5, 34.0, 0.75, _scatter(30.0, 150.0, 1300.0, 80.0, ICE)),
		_world("loop.sparks_warm", "fx.talent_impact_ember", at_nozzles + Vector2(0.0, 60.0), 5, 8.3, 0.65, _scatter(26.0, 150.0, 900.0, 60.0, WARM))]
	var end := last + [
		_once("end.flash", AURA, at_nozzles, 2, 1.0, 0.5, {"size_start": 420.0 * k, "size_end": 620.0 * k, "alpha_start": 0.9, "color_rgba": DEEP}),
		_once("end.sparks", "fx.talent_impact_ember", at_nozzles, 5, 22.0, 0.9, _scatter(30.0, 100.0, 1200.0, 110.0, ICE))]
	for index in mark.nozzles.size():
		var nozzle: Array = [["l", 19.0, 11.9], ["r", 17.3, 13.1]][index]
		var at := at_nozzles + Vector2(mark.nozzles[index], 0.0)
		start.append(_glow("start.flare_" + nozzle[0], at, Vector2(230, 230) * width, 6, 1.0, "fx.super_booster_flare", _swell("start.flare_" + nozzle[0])))
		# fire: short white-hot tongues at the nozzle (the car's own light), long ones that stay on the road and bend with the path
		loop.append(_local("loop.core_" + nozzle[0], "fx.booster_flame_a", at + Vector2(0.0, 70.0), 6, nozzle[1] * dense, 0.2, _tongue(120.0 * fire, 165.0 * fire, 500.0, 900.0, 0.8)))
		loop.append(_world("loop.fire_" + nozzle[0], "fx.booster_flame_b", at + Vector2(0.0, 230.0 * back), 3, nozzle[1] * 1.2 * dense, 0.34, _tongue(190.0 * fire, 230.0 * fire, 0.0, 350.0, 0.5)))
		loop.append(_world("loop.tail_" + nozzle[0], "fx.energy_streak_b", at + Vector2(0.0, 330.0 * back), 2, nozzle[2] * dense, 0.55, _merged(_trail(DEEP, 0.42, 220.0), {"emitter": {"shape": "BOX", "size": [40.0, 80.0]}, "size_start": 260.0 * fire, "size_end": 340.0 * fire})))
		end.append(_particle("end.fire_" + nozzle[0], "fx.booster_flame_b", at + Vector2(0.0, 120.0), 6, _merged(_tongue(190.0 * fire, 45.0, -260.0, -160.0, 1.0), {"burst_count": 3.0, "lifetime_seconds": 0.5})))
	for layer in start + loop + end:
		layer["anchors"] = ["REAR_CENTER"]
		if ["loop.core_", "loop.fire_", "loop.tail_", "end.fire_"].any(func(part: String) -> bool: return str(layer.id).begins_with(part)): layer.transform.scale = [FIRE_WIDTH * width / fire, 1.0]
	return _phases(CHARGE_SEC, start, loop, 0.5, end)


func _merged(a: Dictionary, b: Dictionary) -> Dictionary:
	a.merge(b, true)
	return a


## Carried along with the car.
func _local(id: String, tex: String, at: Vector2, sort: int, rate: float, life: float, p: Dictionary) -> Dictionary:
	var layer := _world(id, tex, at, sort, rate, life, p)
	layer.erase("space_mode")
	return layer


## Pieces born `reach` away on the side `angle` (0 front, 90 right, 180 rear) that end in `to`.
func _inhale(to: Vector2, id: String, tex: String, angle: float, reach: float, rate: float, life: float, size: float, size_end: float, color: Array) -> Dictionary:
	var out := Vector2.from_angle(deg_to_rad(angle - 90.0))
	return _local(id, tex, to + out * reach, 5, rate, life, {"emitter": {"shape": "BOX", "size": [190.0, 190.0]}, "size_start": size, "size_end": size_end,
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


# --- Rotor Lift: the rotors press air onto the road; it hits the ground and runs out in rings of dust and air

const AIR_SIZE := 0.85 # Rotor Lift and Downforce Wing: the numbers below are the first draft, shown this big
const ROTORS := [["l", -187.5], ["r", 187.5]]
const DUST := [0.95, 0.92, 0.87, 1.0]
const AIR := [0.8, 0.9, 1.0, 1.0]


# rotor-wind-v1 (2026-12-30): the wind was too big, too thick and too bright. Numbers written "/ AIR_SIZE" are the size in the
# Game (source px). The Game starts this effect with particle_fade_in_seconds 0.07.
func _rotor() -> Dictionary:
	var start := [_glow("start.air", Vector2.ZERO, Vector2(980, 820), 0, 0.5, "fx.road_glow_white", [_tm("start.air.in", "VISUAL_OPACITY_MULTIPLIER", 0.1, 0.5, 0.0, 1.0)])]
	var loop := [_glow("loop.air", Vector2(0.0, 40.0), Vector2(980, 820), 0, 0.5, "fx.road_glow_white", _breathe("loop.air", 0.6))]
	var end := []
	for rotor in ROTORS:
		var side: String = rotor[0]
		var at := Vector2(rotor[1], 0.0)
		var turn := 1.0 if side == "l" else -1.0
		# light running around in the rotor
		for phase in [[start, "start", [_tm("start.spin_%s.in" % side, "VISUAL_OPACITY_MULTIPLIER", 0.0, 0.5, 0.0, 1.0)]], [loop, "loop", []]]:
			var id := "%s.spin_%s" % [phase[1], side]
			var spin := _sprite(id, "fx.rotor_lift_downwash_soft", at, Vector2.ONE * 0.36, 2, 0.28, phase[2] + [_mod(id + ".turn", _src("spin"), 0.0, 1.0, 0.0, 360.0 * turn, "TRANSFORM_ROTATION_DEGREES")])
			spin["render_plane"] = "OVER_VEHICLE"
			phase[0].append(spin)
		start.append(_local("start.dust_" + side, "fx.race_road_smoke_puff", at, 3, 26.0, 0.36, _downwash(60.0, 140.0, 250.0, 620.0, 0.45)))
		start.append(_local("start.ring_" + side, "fx.rotor_lift_air_ring", at, 4, 4.0, 0.4, _ring_out(90.0, 240.0 / AIR_SIZE, 0.7)))
		# the air that hits the road under the rotor: rings and dust thrown out all around, falling behind the car
		loop.append(_local("loop.ring_" + side, "fx.rotor_lift_air_ring", at, 4, 2.3 if side == "l" else 2.7, 0.47, _ring_out(90.0 / AIR_SIZE, 300.0 / AIR_SIZE, 0.7)))
		loop.append(_local("loop.dust_" + side, "fx.race_road_smoke_puff", at, 3, 23.0, 0.38, _downwash(48.0 / AIR_SIZE, 125.0 / AIR_SIZE, 280.0 / AIR_SIZE, 620.0 / AIR_SIZE, 0.45)))
		# what stays on the road: rings that grow and tear, dust
		loop.append(_world("loop.road_ring_" + side, "fx.rotor_lift_air_ring", at, 2, 2.7 if side == "l" else 2.3, 0.68, _ring_out(150.0 / AIR_SIZE, 320.0 / AIR_SIZE, 0.65)))
		loop.append(_world("loop.road_dust_" + side, "fx.race_road_smoke_puff", at, 1, 11.0, 0.7, _downwash(65.0 / AIR_SIZE, 155.0 / AIR_SIZE, 90.0 / AIR_SIZE, 350.0 / AIR_SIZE, 0.4)))
		end.append(_once("end.ring_" + side, "fx.rotor_lift_air_ring", at, 4, 1.0, 0.7, _ring_out(120.0 / AIR_SIZE, 400.0 / AIR_SIZE, 0.75)))
		end.append(_once("end.dust_" + side, "fx.race_road_smoke_puff", at, 3, 7.0, 0.9, _downwash(90.0, 155.0 / AIR_SIZE, 200.0, 900.0, 0.6)))
	_shrink(start + loop + end, {"_l": Vector2(-187.5, 0.0), "_r": Vector2(187.5, 0.0)})
	for layer in start + loop + end:
		if str(layer.id).contains("dust") or str(layer.id).contains("ring_"): layer["blend_mode"] = "ALPHA"
	return _phases(CHARGE_SEC, start, loop, 0.5, end)


## Everything AIR_SIZE as big around its rotor or wing tip (centres: id ending -> point); number, life and light stay.
func _shrink(layers: Array, centres: Dictionary) -> void:
	for layer in layers:
		var centre: Vector2 = centres.get(str(layer.id).right(2), Vector2.ZERO)
		if str(layer.id).contains("corner"): centre = Vector2.ZERO # light on the road under the car
		var at := centre + (Vector2(layer.transform.offset[0], layer.transform.offset[1]) - centre) * AIR_SIZE
		layer.transform.offset = [at.x, at.y]
		if layer.type == "TEXTURED_SPRITE":
			layer.transform.scale = layer.transform.scale.map(func(v: float) -> float: return v * AIR_SIZE)
			continue
		var p: Dictionary = layer.parameters
		for key in ["size_start", "size_end", "speed_min", "speed_max"]:
			if p.has(key): p[key] = snappedf(p[key] * AIR_SIZE, 0.001)
		if p.has("acceleration"): p["acceleration"] = p["acceleration"].map(func(v: float) -> float: return v * AIR_SIZE)
		if p.has("emitter"):
			var emitter: Dictionary = p["emitter"].duplicate()
			if emitter.has("radius"): emitter["radius"] *= AIR_SIZE
			if emitter.has("size"): emitter["size"] = emitter["size"].map(func(v: float) -> float: return v * AIR_SIZE)
			p["emitter"] = emitter


## Thrown out in every direction along the road, slowed down by it.
func _downwash(size: float, size_end: float, slow: float, fast: float, alpha: float) -> Dictionary:
	return {"emitter": {"shape": "CIRCLE", "radius": 70.0}, "size_start": size, "size_end": size_end, "size_multiplier_min": 0.6, "size_multiplier_max": 1.4, "alpha_start": alpha, "color_rgba": DUST,
		"spread_degrees": 360.0, "speed_min": slow, "speed_max": fast, "rotation_max_degrees": 360.0, "angular_velocity_min_degrees_per_second": -70.0, "angular_velocity_max_degrees_per_second": 70.0,
		"acceleration": [0.0, 700.0]}


func _ring_out(size: float, size_end: float, alpha: float) -> Dictionary:
	return {"size_start": size, "size_end": size_end, "size_multiplier_min": 0.85, "size_multiplier_max": 1.15, "alpha_start": alpha, "color_rgba": DUST, "rotation_max_degrees": 360.0,
		"angular_velocity_min_degrees_per_second": -40.0, "angular_velocity_max_degrees_per_second": 40.0, "acceleration": [0.0, 900.0]}


# --- Downforce Wing: a whirl winds off each wing tip, the car is pressed onto the road

const TIPS := [["l", -1.0], ["r", 1.0]]
const TIP := Vector2(286.0, 30.0)
const COIL := 330.0 # source px for one turn of the whirl


func _wing() -> Dictionary:
	var grip := Vector2(0.0, 30.0)
	var start := [_glow("start.grip", grip, Vector2(760, 900), 0, 0.5, "fx.road_glow_blue", [_tm("start.grip.in", "VISUAL_OPACITY_MULTIPLIER", 0.0, 0.5, 0.0, 1.0)])]
	var loop := [_glow("loop.grip", grip, Vector2(760, 900), 0, 0.5, "fx.road_glow_blue", _breathe("loop.grip", 0.75))]
	var end := []
	for tip in TIPS:
		var side: String = tip[0]
		var at := Vector2(TIP.x * tip[1], TIP.y)
		# the outer side of a corner carries the car: the light on the road there comes up with the turn rate
		var id := "loop.corner_" + side
		var corner := _glow(id, Vector2(95.0 * tip[1], 60.0), Vector2(620, 980), 1, 1.0, "fx.road_glow_blue", _breathe(id, 0.85, side == "r"))
		corner["modulations"].append(_mod(id + ".turn", _input("turn_rate_normalized"), 0.02, 0.12, 0.0, 1.0, "VISUAL_OPACITY_MULTIPLIER") if side == "l"
			else _mod(id + ".turn", _input("turn_rate_normalized"), -0.12, -0.02, 1.0, 0.0, "VISUAL_OPACITY_MULTIPLIER"))
		loop.append(corner)
		# air pulled onto the wing from ahead and outside
		start.append(_inhale(at, "start.air_" + side, "fx.energy_streak_a", 24.0 * tip[1], 300.0, 20.0, 0.3, 120.0, 60.0, AIR))
		start.append(_world("start.coil_" + side, "fx.energy_streak_b", at + Vector2(0.0, 120.0), 2, 14.0, 0.4, _coil(1.0, 130.0, 190.0, 0.7)))
		# the whirl goes on over the road: twisted strands crossing each other, opening up as they fade
		loop.append(_world("loop.coil_a_" + side, "fx.energy_streak_a", at + Vector2(0.0, 430.0), 3, 13.1, 0.55, _coil(1.0, 190.0, 290.0, 0.75)))
		loop.append(_world("loop.coil_b_" + side, "fx.energy_streak_c", at + Vector2(0.0, 430.0), 3, 12.3, 0.6, _coil(-1.0, 190.0, 310.0, 0.75)))
		loop.append(_world("loop.mist_" + side, "fx.energy_mist_a", at + Vector2(0.0, 200.0), 1, 8.3, 0.8, _merged(_mist(AIR, 0.28), {"emitter": {"shape": "BOX", "size": [60.0, 80.0]}, "size_start": 90.0, "size_end": 230.0})))
		end.append(_once("end.coil_" + side, "fx.energy_streak_a", at + Vector2(0.0, 180.0), 2, 4.0, 0.7, _merged(_coil(1.0, 170.0, 280.0, 0.9), {"rotation_min_degrees": -26.0})))
		end.append(_once("end.mist_" + side, "fx.energy_mist_b", at, 1, 3.0, 0.8, _merged(_mist(AIR, 0.35), {"size_start": 110.0, "size_end": 260.0})))
	_shrink(start + loop + end, {"_l": Vector2(-TIP.x, TIP.y), "_r": TIP})
	return _phases(CHARGE_SEC, start, loop, 0.5, end)


## A piece of twisted air lying slantwise, `lean` to one side: pieces leaning both ways wind around each other.
func _coil(lean: float, size: float, size_end: float, alpha: float) -> Dictionary:
	return {"emitter": {"shape": "BOX", "size": [24.0, 50.0]}, "size_start": size, "size_end": size_end, "size_multiplier_min": 0.85, "size_multiplier_max": 1.15, "alpha_start": alpha, "color_rgba": AIR,
		"direction_degrees": 180.0, "spread_degrees": 360.0, "speed_min": 10.0, "speed_max": 60.0,
		"rotation_min_degrees": 10.0 if lean > 0.0 else -26.0, "rotation_max_degrees": 26.0 if lean > 0.0 else -10.0}


## Two strands a side, half a turn apart, winding around the line behind the wing tip and opening up.
func _vortex_lanes() -> Array:
	var lanes := []
	for tip in TIPS:
		for strand in [["a", 1.0, 0.0, 1.0], ["b", -1.0, 0.07, 0.6]]:
			var points := []
			for i in 11: points.append(TIP + Vector2(sin(i * PI / 2.0) * strand[1] * (18.0 + i * 4.6), i * COIL / 4.0) * AIR_SIZE)
			var lane := _lane("%s_%s" % [tip[0], strand[0]], points, tip[1], "UNDER_VEHICLE", false, strand[3], 36.0 * AIR_SIZE, 460.0 * AIR_SIZE, 1500.0 * AIR_SIZE, 0.21, strand[2] + (0.03 if tip[1] > 0.0 else 0.0))
			lane["parameters"].merge({"core_rgb": [0.92, 0.97, 1.0], "halo_rgb": [0.45, 0.7, 1.0]})
			lanes.append(lane)
	return lanes


# --- Tire Barrier: energy running around each wheel, short light where the wheels ran

const WHEELS := [["fl", Vector2(-155, -125), 1.0], ["fr", Vector2(155, -125), -1.0], ["rl", Vector2(-155, 125), 1.0], ["rr", Vector2(155, 125), -1.0]]


func _barrier() -> Dictionary:
	var start := [_glow("start.body", Vector2.ZERO, Vector2(900, 940), 0, 0.6, "fx.road_glow_blue", [_tm("start.body.in", "VISUAL_OPACITY_MULTIPLIER", 0.0, 0.5, 0.0, 1.0)])]
	var loop := [_glow("loop.body", Vector2.ZERO, Vector2(900, 940), 0, 0.6, "fx.road_glow_blue", _breathe("loop.body", 0.65))]
	var end := []
	for wheel in WHEELS:
		var id: String = wheel[0]
		var at: Vector2 = wheel[1]
		var turn: float = wheel[2]
		var source := "spin" if id in ["fl", "rr"] else "spin_b"
		for phase in [[start, "start", [_tm("start.field_%s.in" % id, "VISUAL_OPACITY_MULTIPLIER", 0.0, 0.5, 0.0, 1.0), _tm("start.field_%s.x" % id, "TRANSFORM_SCALE_X", 0.0, 0.5, 1.6, 1.0), _tm("start.field_%s.y" % id, "TRANSFORM_SCALE_Y", 0.0, 0.5, 1.6, 1.0)]],
				[loop, "loop", _breathe("loop.field_" + id, 0.7, turn > 0.0)]]:
			var field := "%s.field_%s" % [phase[1], id]
			phase[0].append(_sprite(field, "fx.energy_conversion_swirl", at, Vector2.ONE * 0.66, 2, 0.55, phase[2] + [_mod(field + ".turn", _src(source), 0.0, 1.0, 0.0, 360.0 * turn, "TRANSFORM_ROTATION_DEGREES")]))
			phase[0][-1]["render_plane"] = "OVER_VEHICLE" # over the barrier plates
		start.append(_local("start.grain_" + id, "fx.talent_impact_ember", at, 5, 16.0, 0.4, _merged(_orbit(turn), {"size_start": 26.0})))
		end.append(_once("end.field_" + id, "fx.energy_conversion_swirl", at, 2, 1.0, 0.45, {"size_start": 130.0, "size_end": 230.0, "alpha_start": 0.8, "angular_velocity_min_degrees_per_second": 300.0 * turn, "angular_velocity_max_degrees_per_second": 300.0 * turn}))
	for side in [["l", -155.0, 13.7], ["r", 155.0, 14.9]]:
		var at := Vector2(side[1], 230.0)
		loop.append(_world("loop.track_" + side[0], "fx.energy_streak_a", at, 1, side[2], 0.5, _merged(_trail(ICE, 0.8, 0.0), {"emitter": {"shape": "BOX", "size": [34.0, 60.0]}, "size_start": 230.0, "size_end": 250.0})))
		loop.append(_world("loop.track_glow_" + side[0], AURA, at, 0, 13.0, 0.4, {"emitter": {"shape": "BOX", "size": [20.0, 120.0]}, "size_start": 150.0, "size_end": 110.0, "alpha_start": 0.45, "color_rgba": DEEP}))
		loop.append(_world("loop.sparks_" + side[0], "fx.talent_impact_ember", at, 5, 13.0, 0.6, _merged(_scatter(26.0, 80.0, 700.0, 150.0, ICE), {"emitter": {"shape": "BOX", "size": [80.0, 80.0]}})))
	return _phases(CHARGE_SEC, start, loop, 0.5, end)


## Grains drawn in to a wheel from all around.
func _orbit(turn: float) -> Dictionary:
	return {"emitter": {"shape": "CIRCLE", "radius": 150.0}, "size_end": 8.0, "size_multiplier_min": 0.6, "size_multiplier_max": 1.5, "alpha_start": 0.9, "color_rgba": ICE,
		"direction_degrees": 90.0 * turn, "spread_degrees": 360.0, "speed_min": 40.0, "speed_max": 260.0, "rotation_max_degrees": 360.0}


## A sliding car is caught: all four fields flash at once and bite into the road.
func _catch() -> Dictionary:
	var start := [_once("start.flash", AURA, Vector2.ZERO, 1, 1.0, 0.45, {"size_start": 460.0, "size_end": 620.0, "alpha_start": 0.9, "color_rgba": DEEP})]
	for wheel in WHEELS:
		start.append(_once("start.light_" + wheel[0], "fx.super_booster_flare", wheel[1], 4, 1.0, 0.35, {"size_start": 150.0, "size_end": 210.0, "rotation_max_degrees": 360.0}))
		start.append(_once("start.field_" + wheel[0], "fx.energy_conversion_swirl", wheel[1], 3, 1.0, 0.55, {"size_start": 110.0, "size_end": 300.0,
			"angular_velocity_min_degrees_per_second": 420.0 * wheel[2], "angular_velocity_max_degrees_per_second": 420.0 * wheel[2]}))
	for layer in start: layer["space_mode"] = "VEHICLE_LOCAL"
	start.append(_once("start.sparks", "fx.talent_impact_ember", Vector2.ZERO, 5, 34.0, 0.8, {"emitter": {"shape": "BOX", "size": [340.0, 300.0]}, "size_start": 34.0, "size_end": 8.0, "size_multiplier_min": 0.5,
		"size_multiplier_max": 1.6, "color_rgba": ICE, "spread_degrees": 360.0, "speed_min": 200.0, "speed_max": 1200.0, "rotation_max_degrees": 360.0}))
	return _phases(0.6, start, [], 0.05, [])
