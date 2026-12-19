extends Node3D
## Stage 2 root: preserves Stage 1's pure GravitySim, TrackData, SaveStore, LocaleManager,
## and touch controls, adding THE NULL pursuer, destruction wave, crystals, and NULL BREAKER.

const Sim = preload("res://scripts/core/gravity_sim.gd")
const TheNullSim = preload("res://scripts/core/the_null_sim.gd")
const TrackData = preload("res://scripts/core/track_data.gd")
const SaveStore = preload("res://scripts/core/save_store.gd")
const LocaleManager = preload("res://scripts/core/locale_manager.gd")
const TrackView = preload("res://scripts/view/track_view.gd")
const PlayerView = preload("res://scripts/view/player_view.gd")
const TheNullView = preload("res://scripts/view/the_null_view.gd")
const CameraRig = preload("res://scripts/view/camera_rig.gd")
const Hud = preload("res://scripts/ui/hud.gd")

const RESTART_DELAY: float = 0.45
const ROLL_RATE: float = 10.0

var save_path: String = SaveStore.DEFAULT_PATH
var track
var sim
var null_sim
var save
var locale
var track_view
var player_view
var null_view
var camera_rig
var hud
var roll: float = 0.0
var accumulator: float = 0.0
var since_end: float = 0.0
var app_paused: bool = false
var recorded: bool = false
var status_flash: String = ""
var status_flash_timer: float = 0.0
var _hazard_time: float = 0.0


func _ready() -> void:
	track = TrackData.new()
	track.build(24, TrackData.stage2_spec())
	sim = Sim.new(track.solids, TrackData.start_position(), -track.length)
	null_sim = TheNullSim.new()
	null_sim.reset(sim.pos.z)
	save = SaveStore.new(save_path)
	save.load_data()

	# Localization first, so every node created below starts in the right language.
	locale = LocaleManager.new()
	locale.load_manifest()
	locale.register_translations()
	locale.apply(locale.pick_initial(save.language, OS.get_locale_language()))

	_build_environment()
	track_view = TrackView.new()
	add_child(track_view)
	track_view.build(track)
	player_view = PlayerView.new()
	add_child(player_view)
	null_view = TheNullView.new()
	add_child(null_view)
	camera_rig = CameraRig.new()
	add_child(camera_rig)
	hud = Hud.new()
	add_child(hud)
	hud.gravity_requested.connect(request_gravity)
	hud.language_requested.connect(_on_language_requested)
	hud.pulse_requested.connect(request_pulse)
	hud.set_language_name(locale.native_name(locale.current))
	hud.set_energy(null_sim.pulse_energy, null_sim.pulse_charges)
	hud.refresh()
	_sync_view(0.0, true)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.01, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.38, 0.55)
	env.ambient_light_energy = 0.8
	env.fog_enabled = true
	env.fog_light_color = Color(0.06, 0.04, 0.14)
	env.fog_density = 0.008
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_bloom = 0.14
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 20.0, 0.0)
	sun.light_energy = 0.72
	add_child(sun)


func _process(delta: float) -> void:
	advance(delta)


## Advances the game by delta seconds. Public so tests can drive it frame by frame.
func advance(delta: float) -> void:
	if app_paused:
		return
	if status_flash_timer > 0.0:
		status_flash_timer = maxf(0.0, status_flash_timer - delta)
		if status_flash_timer <= 0.0:
			status_flash = ""
	accumulator += minf(delta, 0.1)
	var guard: int = 0
	while accumulator >= Sim.FIXED_DT and guard < 16:
		_hazard_time += Sim.FIXED_DT
		sim.step(Sim.FIXED_DT)
		if sim.state == Sim.State.RUNNING:
			sim.check_dynamic_hazards(track.dynamic_hazards, _hazard_time, Sim.FIXED_DT)
			var caught: bool = null_sim.step(Sim.FIXED_DT, sim.pos.z, absf(sim.vel.z), Sim.FORWARD_SPEED)
			if caught:
				sim.state = Sim.State.DEAD
				sim.death_reason = "caught"
		accumulator -= Sim.FIXED_DT
		guard += 1
	if sim.state != Sim.State.RUNNING:
		since_end += delta
		_record_run_once()
	_sync_view(delta, false)


## Single entry point for the left / right buttons (touch, keyboard and tests).
func request_gravity(direction: int) -> void:
	if app_paused:
		app_paused = false
		return
	if sim.state == Sim.State.RUNNING:
		sim.switch_gravity(direction)
	elif since_end >= RESTART_DELAY:
		restart()


func request_pulse() -> void:
	if app_paused or sim.state != Sim.State.RUNNING:
		return
	if null_sim.fire_pulse():
		player_view.trigger_shockwave()
		camera_rig.add_shake(0.55)
		track_view.clear_barriers_near(sim.pos.z, 26.0)
		status_flash = "MSG_PULSE_FIRED"
		status_flash_timer = 1.2
		hud.set_energy(null_sim.pulse_energy, null_sim.pulse_charges)


## Activates a language, stores the choice on disk and refreshes the interface.
func set_language(code: String) -> void:
	var applied: String = locale.apply(code)
	save.language = applied
	save.save_data()
	hud.set_language_name(locale.native_name(applied))
	hud.refresh()
	_update_hud()


func _on_language_requested() -> void:
	set_language(locale.next_code(locale.current))


func restart() -> void:
	sim.reset()
	null_sim.reset(sim.pos.z)
	track_view.reset_visuals()
	accumulator = 0.0
	since_end = 0.0
	recorded = false
	status_flash = ""
	status_flash_timer = 0.0
	_hazard_time = 0.0
	hud.set_energy(null_sim.pulse_energy, null_sim.pulse_charges)
	_sync_view(0.0, true)


func _record_run_once() -> void:
	if recorded:
		return
	recorded = true
	save.record_run(sim.distance)
	save.save_data()


func _sync_view(dt: float, snap: bool) -> void:
	var target_roll: float = float(sim.quarter) * PI * 0.5
	if snap:
		roll = target_roll
	else:
		roll += (target_roll - roll) * (1.0 - exp(-ROLL_RATE * dt))
	player_view.position = sim.pos
	player_view.rotation = Vector3(0.0, 0.0, -roll)
	player_view.visible = sim.state != Sim.State.DEAD

	null_view.update_null(sim.pos.z + 4.6, null_sim.danger_ratio(), dt)
	var picked: int = track_view.update_world(null_sim.destruction_z(), sim.pos, dt)
	if picked > 0:
		var got_charge: bool = null_sim.add_energy(float(picked) * 35.0)
		hud.set_energy(null_sim.pulse_energy, null_sim.pulse_charges)
		if got_charge:
			status_flash = "MSG_PULSE_READY"
			status_flash_timer = 1.2

	if snap:
		camera_rig.snap(sim.pos, roll)
	else:
		camera_rig.follow(sim.pos, roll, dt)
	_update_hud()


func _update_hud() -> void:
	hud.set_info(tr("HUD_INFO").format({
		"surface": tr(sim.surface_key()),
		"distance": int(sim.distance),
		"best": int(save.best_distance),
	}))
	hud.set_null_danger(null_sim.danger_ratio())
	var key: String = ""
	if app_paused:
		key = "MSG_PAUSED"
	elif sim.state == Sim.State.DEAD:
		if sim.death_reason == "void":
			key = "MSG_VOID"
		elif sim.death_reason == "caught":
			key = "MSG_CAUGHT"
		else:
			key = "MSG_CRASHED"
	elif sim.state == Sim.State.FINISHED:
		key = "MSG_COMPLETE"
	elif status_flash != "":
		key = status_flash
	elif null_sim.danger_ratio() > 0.72:
		key = "MSG_NULL_CLOSE"
	hud.set_message(tr(key) if key != "" else "")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if save != null:
			save.save_data()
		if what == NOTIFICATION_APPLICATION_PAUSED:
			app_paused = true
