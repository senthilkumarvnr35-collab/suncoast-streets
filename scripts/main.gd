extends Node3D

## Main world bootstrap for Suncoast Streets.
## Instantiates City, FX Pool, Player, Vehicles, AI Traffic, Police Cruisers, NPCs, Pickups, Missions, and HUD.

var fx_pool: FxPool
var city: CityBuilder
var player: PlayerController
var missions: MissionManager
var hud: HudController

func _ready() -> void:
	# 1. FX Pool & 3D Coastal City
	fx_pool = FxPool.new()
	fx_pool.name = "FxPool"
	add_child(fx_pool)

	city = CityBuilder.new()
	city.name = "CityBuilder"
	add_child(city)

	# 2. Player Character (spawn facing Downtown / Marina avenue!)
	player = PlayerController.new()
	player.name = "Player"
	player.fx_pool = fx_pool
	player.spawn_pos = Vector3(50.0, 1.0, 26.0)
	add_child(player)

	# 3. Parked Hero Vehicles right near spawn & Marina Beach
	_spawn_vehicle("APEX GT", Color(0.92, 0.14, 0.22), Vector3(52.0, 0.5, 16.0), false, false, "parked", Vector3.FORWARD)
	_spawn_vehicle("COASTAL SUV", Color(0.98, 0.72, 0.10), Vector3(44.0, 0.5, 36.0), false, true, "parked", Vector3.BACK)
	_spawn_vehicle("AZURE DRIFT", Color(0.10, 0.54, 0.94), Vector3(122.0, 0.5, 4.0), false, false, "parked", Vector3.FORWARD)
	_spawn_vehicle("HARBOR 4x4", Color(0.14, 0.68, 0.42), Vector3(-52.0, 0.5, -52.0), false, true, "parked", Vector3.RIGHT)

	# 4. Ambient AI Traffic Cars cruising the 5x5 road grid
	var traffic_spawns := [
		["CITY SEDAN", Color(0.88, 0.88, 0.90), Vector3(0.0, 0.5, -24.0), Vector3(0, 0, -1)],
		["SUNSET TAXI", Color(0.96, 0.78, 0.12), Vector3(100.0, 0.5, -40.0), Vector3(0, 0, 1)],
		["CORAL COUPE", Color(0.94, 0.36, 0.32), Vector3(-50.0, 0.5, 22.0), Vector3(0, 0, 1)],
		["TEAL RUNNER", Color(0.12, 0.72, 0.72), Vector3(-28.0, 0.5, 50.0), Vector3(1, 0, 0)],
		["METRO VAN", Color(0.32, 0.48, 0.76), Vector3(32.0, 0.5, -100.0), Vector3(-1, 0, 0)],
		["GOLD GT", Color(0.92, 0.56, 0.12), Vector3(50.0, 0.5, 86.0), Vector3(0, 0, -1)],
		["NIGHT SEDAN", Color(0.24, 0.28, 0.36), Vector3(-100.0, 0.5, -10.0), Vector3(0, 0, 1)],
	]
	for ts in traffic_spawns:
		_spawn_vehicle(ts[0], ts[1], ts[2], false, false, "traffic", ts[3])

	# 5. Police Cruisers patrolling the city (chase player when Wanted >= 1!)
	_spawn_vehicle("POLICE CRUISER", Color(0.12, 0.16, 0.24), Vector3(0.0, 0.5, 50.0), true, false, "police", Vector3(1, 0, 0))
	_spawn_vehicle("POLICE CRUISER", Color(0.12, 0.16, 0.24), Vector3(100.0, 0.5, 72.0), true, false, "police", Vector3(0, 0, -1))

	# 6. Sidewalk Pedestrians (NPCs)
	var npc_root := Node3D.new()
	npc_root.name = "Pedestrians"
	add_child(npc_root)
	var npc_positions := [
		Vector3(41.0, 0.3, 24.0), Vector3(35.0, 0.3, 14.0), Vector3(16.0, 0.3, 38.0),
		Vector3(128.0, 0.3, -18.0), Vector3(128.0, 0.3, 24.0), Vector3(134.0, 0.3, 52.0),
		Vector3(-14.0, 0.3, -12.0), Vector3(-40.0, 0.3, 14.0), Vector3(12.0, 0.3, -38.0),
		Vector3(64.0, 0.3, -12.0), Vector3(-64.0, 0.3, 40.0), Vector3(84.0, 0.3, 62.0),
		Vector3(12.0, 0.3, 84.0), Vector3(-84.0, 0.3, -24.0), Vector3(144.0, 0.3, 10.0),
		Vector3(144.0, 0.3, -34.0),
	]
	for pos in npc_positions:
		var npc := PedestrianNPC.new()
		npc.position = pos
		npc_root.add_child(npc)

	# 7. Glowing Pickups (Cash, Medkits, Armor, Nitro/Ammo)
	var pickup_root := Node3D.new()
	pickup_root.name = "Pickups"
	add_child(pickup_root)
	var pickup_defs := [
		["cash", Vector3(39.0, 1.0, 26.0)],
		["cash", Vector3(100.0, 1.0, 0.0)],
		["cash", Vector3(-50.0, 1.0, 0.0)],
		["cash", Vector3(0.0, 1.0, -50.0)],
		["cash", Vector3(152.0, 1.0, 32.0)],
		["cash", Vector3(25.0, 1.0, -82.0)],
		["medkit", Vector3(25.0, 1.0, 38.0)],
		["medkit", Vector3(-75.0, 1.0, 58.0)],
		["medkit", Vector3(132.0, 1.0, -68.0)],
		["armor", Vector3(0.0, 1.0, 0.0)],
		["armor", Vector3(68.0, 1.0, -50.0)],
		["nitro", Vector3(50.0, 1.0, 12.0)],
		["nitro", Vector3(100.0, 1.0, 28.0)],
		["nitro", Vector3(-50.0, 1.0, -24.0)],
	]
	for pd in pickup_defs:
		var pk := CityPickup.new()
		pk.kind = pd[0]
		pk.position = pd[1]
		pickup_root.add_child(pk)

	# 8. Mission Manager & UI HUD
	missions = MissionManager.new()
	missions.name = "MissionManager"
	add_child(missions)

	hud = HudController.new()
	hud.name = "HUD"
	add_child(hud)

func _spawn_vehicle(vname: String, col: Color, pos: Vector3, is_cop: bool, is_suv: bool, mode: String, dir: Vector3) -> VehicleController:
	var v := VehicleController.new()
	v.display_name = vname
	v.body_color = col
	v.is_police = is_cop
	v.is_suv = is_suv
	v.ai_mode = mode
	v.fx_pool = fx_pool
	v.position = pos
	add_child(v)
	if mode != "parked":
		v.set_traffic_direction(dir)
	else:
		v.rotation.y = atan2(-dir.x, -dir.z)
	return v
