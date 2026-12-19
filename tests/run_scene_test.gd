extends SceneTree
## Headless end-to-end test of the real main scene: scene setup, a full run flown
## through the public input entry point, persistence, restart, crash, pause, touch
## routing and localization.
##   godot --headless --path . --script res://tests/run_scene_test.gd

const Sim = preload("res://scripts/core/gravity_sim.gd")
const TrackData = preload("res://scripts/core/track_data.gd")
const SaveStore = preload("res://scripts/core/save_store.gd")
const RouteBot = preload("res://tests/route_bot.gd")

const DT: float = 1.0 / 60.0
const SAVE_PATH: String = "user://test_scene_save.cfg"

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    run()


func finish() -> void:
    print("RESULT: %d passed, %d failed" % [passed, failed])
    quit(1 if failed > 0 else 0)


func expect(cond: bool, label: String) -> void:
    if cond:
        passed += 1
        print("  ok   ", label)
    else:
        failed += 1
        print("  FAIL ", label)


func has_cyrillic(text: String) -> bool:
    for i in range(text.length()):
        var c: int = text.unicode_at(i)
        if c >= 0x0400 and c <= 0x04FF:
            return true
    return false


func touch(pos: Vector2) -> InputEventScreenTouch:
    var ev := InputEventScreenTouch.new()
    ev.pressed = true
    ev.position = pos
    return ev


func remove_save() -> void:
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func run() -> void:
    remove_save()

    var packed: PackedScene = load("res://scenes/main.tscn")
    expect(packed != null, "main scene loads")
    if packed == null:
        finish()
        return
    var main = packed.instantiate()
    main.save_path = SAVE_PATH
    root.add_child(main)
    # _ready() of nodes added during _initialize() runs on the first frame.
    await process_frame

    print("scene setup")
    expect(main.track != null, "main._ready() ran and built the track data")
    if main.track == null:
        finish()
        return
    main.set_language("en")
    expect(main.track.parts.size() > 20, "track geometry built (%d parts)" % main.track.parts.size())
    expect(main.player_view != null and main.player_view.placeholder_rig.get_child_count() >= 6, "player model built")
    expect(main.camera_rig != null and main.camera_rig.current, "chase camera is current")
    expect(main.hud != null and main.hud.info.text.contains("FLOOR"), "HUD shows the current surface")

    print("full run flown through request_gravity()")
    var bot = RouteBot.new()
    var frames: int = 0
    while main.sim.state == Sim.State.RUNNING and frames < 60 * 60:
        var a: int = bot.decide(main.sim, main.track)
        if a != 0:
            main.request_gravity(a)
        main.advance(DT)
        frames += 1
    expect(main.sim.state == Sim.State.FINISHED, "run finished (state=%d reason=%s)" % [main.sim.state, main.sim.death_reason])
    expect(main.hud.message.text.contains("COMPLETE"), "HUD announces track complete")
    expect(main.player_view.position.distance_to(main.sim.pos) < 0.001, "player model follows the simulation")

    for i in range(60):
        main.advance(DT)
    var target_roll: float = float(main.sim.quarter) * PI * 0.5
    expect(absf(main.roll - target_roll) < 0.05, "visual roll converged to gravity angle")
    var up_vec := Vector3(sin(main.roll), cos(main.roll), 0.0)
    expect(main.camera_rig.global_transform.basis.y.dot(up_vec) > 0.9, "camera up vector follows gravity")

    print("persistence")
    var s1 = SaveStore.new(SAVE_PATH)
    expect(s1.load_data() and s1.runs == 1 and s1.best_distance > main.track.length - 1.0, "best distance and run count saved to disk")

    print("restart after finish")
    for i in range(40):
        main.advance(DT)
    main.request_gravity(-1)
    expect(main.sim.state == Sim.State.RUNNING and main.sim.quarter == 0, "tap restarts the run")
    expect(main.sim.pos.distance_to(TrackData.start_position()) < 0.001, "restart returns to the start")
    expect(is_equal_approx(main.roll, 0.0), "camera roll resets with the run")

    print("crash and recovery")
    frames = 0
    while main.sim.state == Sim.State.RUNNING and frames < 60 * 30:
        main.advance(DT)
        frames += 1
    expect(main.sim.state == Sim.State.DEAD and main.sim.death_reason == "crash", "idle run crashes into a barrier")
    expect(main.hud.message.text.contains("CRASH"), "HUD announces the crash")
    var s2 = SaveStore.new(SAVE_PATH)
    expect(s2.load_data() and s2.runs == 2 and s2.best_distance > main.track.length - 1.0, "crash recorded, earlier best kept")
    main.request_gravity(1)
    expect(main.sim.state == Sim.State.DEAD, "restart is ignored during the short delay")
    for i in range(40):
        main.advance(DT)
    main.request_gravity(1)
    expect(main.sim.state == Sim.State.RUNNING, "game recovers after a crash")

    print("app pause")
    main.advance(DT)
    main.app_paused = true
    var before: Vector3 = main.sim.pos
    for i in range(60):
        main.advance(DT)
    expect(main.sim.pos == before, "simulation is frozen while the app is paused")
    main.request_gravity(1)
    expect((not main.app_paused) and main.sim.quarter == 0, "first tap resumes without switching gravity")
    main.request_gravity(-1)
    expect(main.sim.quarter == 1, "gravity input works again after resume")

    print("localization in the live scene")
    main.set_language("ru")
    main.advance(DT)
    var ru_surface: String = TranslationServer.translate(main.sim.surface_key())
    expect(TranslationServer.get_locale() == "ru", "locale switched to ru")
    expect(has_cyrillic(ru_surface) and main.hud.info.text.contains(ru_surface), "HUD status line is Russian: %s" % main.hud.info.text)
    expect(main.hud.hint_left.text == TranslationServer.translate("HUD_HINT_LEFT") and has_cyrillic(main.hud.hint_left.text), "control hints are Russian")
    expect(main.hud.lang_button.text.contains("Русский"), "language button shows the native name")
    main.app_paused = true
    main._update_hud()
    expect(main.hud.message.text == TranslationServer.translate("MSG_PAUSED") and has_cyrillic(main.hud.message.text), "messages are Russian")
    main.app_paused = false

    print("touch routing")
    var vp: Vector2 = main.hud.get_viewport().get_visible_rect().size
    expect(vp.x > 100.0, "viewport has a size (%s)" % str(vp))
    var q0: int = main.sim.quarter
    main.hud._input(touch(main.hud.lang_button.get_global_rect().get_center()))
    expect(TranslationServer.get_locale() == "en", "tap on the language button cycles ru -> en")
    expect(main.sim.quarter == q0, "language tap does not shift gravity")
    main.hud._input(touch(Vector2(vp.x * 0.25, vp.y * 0.6)))
    expect(main.sim.quarter == q0 + 1, "left-half tap shifts gravity left")
    main.hud._input(touch(Vector2(vp.x * 0.75, vp.y * 0.6)))
    expect(main.sim.quarter == q0, "right-half tap shifts gravity right")

    print("language survives a restart")
    main.set_language("ru")
    var s3 = SaveStore.new(SAVE_PATH)
    expect(s3.load_data() and s3.language == "ru", "language saved to disk")
    root.remove_child(main)
    main.free()
    TranslationServer.set_locale("en")
    var main2 = packed.instantiate()
    main2.save_path = SAVE_PATH
    root.add_child(main2)
    await process_frame
    expect(TranslationServer.get_locale() == "ru", "language restored after restart")
    expect(has_cyrillic(main2.hud.hint_right.text) and main2.hud.lang_button.text.contains("Русский"), "UI starts in the saved language")

    print("corrupted language value")
    root.remove_child(main2)
    main2.free()
    var cfg := ConfigFile.new()
    cfg.set_value("settings", "language", "xx")
    cfg.save(SAVE_PATH)
    var main3 = packed.instantiate()
    main3.save_path = SAVE_PATH
    root.add_child(main3)
    await process_frame
    expect(main3.locale.has_language(TranslationServer.get_locale()), "unknown saved language falls back to a supported one")
    expect(main3.hud.info.text != "", "game starts normally with a bad language value")
    root.remove_child(main3)
    main3.free()

    remove_save()
    finish()
