extends SceneTree
## Headless tests of the simulation, geometry, save store and the test track.
##   godot --headless --path . --script res://tests/run_tests.gd

const Sim = preload("res://scripts/core/gravity_sim.gd")
const TrackData = preload("res://scripts/core/track_data.gd")
const SaveStore = preload("res://scripts/core/save_store.gd")
const RouteBot = preload("res://tests/route_bot.gd")

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
    test_idle_on_floor()
    test_gravity_switch_is_physical()
    test_right_switch()
    test_full_gravity_cycle()
    test_barrier_kills()
    test_hole_is_void_death()
    test_dodging_a_barrier()
    test_reset()
    test_default_track_is_deadly_without_input()
    test_default_track_escape_rule()
    test_bot_finishes_default_track()
    test_save_store()
    print("RESULT: %d passed, %d failed" % [passed, failed])
    quit(1 if failed > 0 else 0)


func expect(cond: bool, label: String) -> void:
    if cond:
        passed += 1
        print("  ok   ", label)
    else:
        failed += 1
        print("  FAIL ", label)


func make_world(seg_count: int, spec: Array) -> Array:
    var track = TrackData.new()
    track.build(seg_count, spec)
    var sim = Sim.new(track.solids, TrackData.start_position(), -track.length)
    return [sim, track]


func run_for(sim, seconds: float) -> void:
    var n: int = int(seconds / Sim.FIXED_DT)
    for i in range(n):
        sim.step(Sim.FIXED_DT)


func test_idle_on_floor() -> void:
    print("test_idle_on_floor")
    var sim = make_world(12, [])[0]
    run_for(sim, 1.0)
    expect(sim.state == Sim.State.RUNNING, "still running")
    expect(sim.grounded, "grounded on the floor")
    expect(absf(sim.pos.y - (-4.0 + Sim.HALF + Sim.EPS)) < 0.01, "rests on the floor surface")
    expect(absf(sim.pos.x) < 0.01, "centred on the floor")
    expect(sim.pos.z < -10.0, "moves forward automatically")


func test_gravity_switch_is_physical() -> void:
    print("test_gravity_switch_is_physical")
    var sim = make_world(12, [])[0]
    run_for(sim, 0.5)
    sim.switch_gravity(-1)
    expect(sim.quarter == 1, "quarter is 1 after one left press")
    var prev: Vector3 = sim.pos
    var max_jump: float = 0.0
    var mid_air_seen: bool = false
    for i in range(int(1.5 / Sim.FIXED_DT)):
        sim.step(Sim.FIXED_DT)
        max_jump = maxf(max_jump, sim.pos.distance_to(prev))
        prev = sim.pos
        if (not sim.grounded) and sim.pos.x < -0.5 and sim.pos.x > -3.0:
            mid_air_seen = true
    expect(mid_air_seen, "body is seen in mid-air between floor and wall")
    expect(max_jump < 0.5, "no teleport: max per-step move %.3f" % max_jump)
    expect(absf(sim.pos.x - (-3.549)) < 0.02, "landed on the left wall x=%.3f" % sim.pos.x)
    expect(absf(sim.pos.y) < 0.05, "centred on the left wall y=%.3f" % sim.pos.y)
    expect(sim.grounded and sim.state == Sim.State.RUNNING, "grounded and alive on the wall")


func test_right_switch() -> void:
    print("test_right_switch")
    var sim = make_world(12, [])[0]
    sim.switch_gravity(1)
    run_for(sim, 1.3)
    expect(posmod(sim.quarter, 4) == 3, "right press selects the right wall")
    expect(absf(sim.pos.x - 3.549) < 0.02 and sim.grounded, "landed on the right wall x=%.3f" % sim.pos.x)


func test_full_gravity_cycle() -> void:
    print("test_full_gravity_cycle")
    var sim = make_world(12, [])[0]
    var expected: Array = [Vector2(-3.549, 0.0), Vector2(0.0, 3.549), Vector2(3.549, 0.0), Vector2(0.0, -3.549)]
    for i in range(4):
        sim.switch_gravity(-1)
        run_for(sim, 1.3)
        var e: Vector2 = expected[i]
        var ok: bool = absf(sim.pos.x - e.x) < 0.05 and absf(sim.pos.y - e.y) < 0.05 and sim.grounded
        expect(ok, "left press %d lands at (%.2f, %.2f), got (%.2f, %.2f)" % [i + 1, e.x, e.y, sim.pos.x, sim.pos.y])
    expect(sim.state == Sim.State.RUNNING, "alive after a full lap of surfaces")
    expect(posmod(sim.quarter, 4) == 0, "back on the floor")


func test_barrier_kills() -> void:
    print("test_barrier_kills")
    var sim = make_world(8, [["barrier", 3, 0]])[0]
    run_for(sim, 6.0)
    expect(sim.state == Sim.State.DEAD and sim.death_reason == "crash", "floor barrier kills a runner who stays on the floor")
    expect(absf(sim.pos.z - (-41.0 + 0.451)) < 0.1, "stopped at the barrier face z=%.3f" % sim.pos.z)


func test_hole_is_void_death() -> void:
    print("test_hole_is_void_death")
    var sim = make_world(8, [["hole", 2, 0]])[0]
    run_for(sim, 6.0)
    expect(sim.state == Sim.State.DEAD and sim.death_reason == "void", "floor hole drops a runner into the void")


func test_dodging_a_barrier() -> void:
    print("test_dodging_a_barrier")
    var sim = make_world(8, [["barrier", 3, 0]])[0]
    sim.switch_gravity(-1)
    run_for(sim, 4.5)
    expect(sim.state == Sim.State.RUNNING and sim.pos.z < -50.0, "switching to the wall passes the barrier (z=%.1f)" % sim.pos.z)


func test_reset() -> void:
    print("test_reset")
    var sim = make_world(8, [["barrier", 3, 0]])[0]
    run_for(sim, 6.0)
    sim.reset()
    expect(sim.state == Sim.State.RUNNING and sim.quarter == 0 and sim.pos == TrackData.start_position(), "reset restores the start state")
    run_for(sim, 0.5)
    expect(sim.state == Sim.State.RUNNING and sim.grounded, "runs normally after reset")


func test_default_track_is_deadly_without_input() -> void:
    print("test_default_track_is_deadly_without_input")
    var track = TrackData.new()
    track.build(TrackData.DEFAULT_SEGMENTS, TrackData.default_spec())
    var sim = Sim.new(track.solids, TrackData.start_position(), -track.length)
    run_for(sim, 10.0)
    expect(sim.state == Sim.State.DEAD, "obstacles on the default track are real (no input = death)")
    expect(track.features.size() == 7, "default track has 7 hazards, got %d" % track.features.size())


func test_default_track_escape_rule() -> void:
    print("test_default_track_escape_rule")
    var track = TrackData.new()
    track.build(TrackData.DEFAULT_SEGMENTS, TrackData.default_spec())
    var all_escapable: bool = true
    for f in track.features:
        var found: bool = false
        for step_q in [1, -1]:
            var cand: int = posmod(int(f["surface"]) + step_q, 4)
            if RouteBot.surface_clear(track, cand, float(f["z_min"]) - RouteBot.MARGIN, float(f["z_max"]) + RouteBot.LOOKAHEAD):
                found = true
        if not found:
            all_escapable = false
            print("    no escape for hazard on surface %d z=[%.1f, %.1f]" % [int(f["surface"]), float(f["z_min"]), float(f["z_max"])])
    expect(all_escapable, "every hazard has a guaranteed free neighbouring surface")


func test_bot_finishes_default_track() -> void:
    print("test_bot_finishes_default_track")
    var track = TrackData.new()
    track.build(TrackData.DEFAULT_SEGMENTS, TrackData.default_spec())
    var sim = Sim.new(track.solids, TrackData.start_position(), -track.length)
    var bot = RouteBot.new()
    var visited: Dictionary = {}
    var steps: int = 0
    while sim.state == Sim.State.RUNNING and steps < 120 * 60:
        var a: int = bot.decide(sim, track)
        if a != 0:
            sim.switch_gravity(a)
        sim.step(Sim.FIXED_DT)
        visited[posmod(sim.quarter, 4)] = true
        steps += 1
    expect(sim.state == Sim.State.FINISHED, "bot reaches the finish (state=%d reason=%s z=%.1f)" % [sim.state, sim.death_reason, sim.pos.z])
    expect(visited.size() == 4, "bot used all 4 surfaces (%d)" % visited.size())
    expect(sim.switch_count >= 5, "bot switched gravity %d times" % sim.switch_count)


func test_save_store() -> void:
    print("test_save_store")
    var path: String = "user://test_gravity_shift_save.cfg"
    _remove(path)
    var s1 = SaveStore.new(path)
    expect(not s1.load_data() and s1.best_distance == 0.0, "missing file falls back to defaults")
    s1.record_run(120.0)
    s1.record_run(80.0)
    expect(s1.save_data(), "save succeeds")
    var s2 = SaveStore.new(path)
    expect(s2.load_data(), "file loads in a fresh instance (simulated restart)")
    expect(is_equal_approx(s2.best_distance, 120.0) and s2.runs == 2, "best=120 runs=2 survive restart")
    _write(path, "<<<garbage [[[ = ")
    var s3 = SaveStore.new(path)
    expect(not s3.load_data() and s3.best_distance == 0.0 and s3.runs == 0, "corrupted file recovers to defaults")
    _write(path, "[progress]\nbest_distance=\"abc\"\nruns=-5\n")
    var s4 = SaveStore.new(path)
    s4.load_data()
    expect(s4.best_distance == 0.0 and s4.runs == 0, "wrong types and values are ignored")
    s4.record_run(50.0)
    expect(s4.save_data(), "game can save again after recovery")
    var s5 = SaveStore.new(path)
    s5.load_data()
    expect(is_equal_approx(s5.best_distance, 50.0), "recovered file holds new data")
    _remove(path)


func _write(path: String, text: String) -> void:
    var f := FileAccess.open(path, FileAccess.WRITE)
    if f != null:
        f.store_string(text)
        f.close()


func _remove(path: String) -> void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
