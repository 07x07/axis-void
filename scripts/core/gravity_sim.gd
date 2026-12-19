extends RefCounted
## Deterministic kinematic model of the runner inside a four-sided corridor.
##
## Pure logic with no scene-tree dependency: main.gd drives it at runtime and the
## headless tests in tests/ drive it in CI. It contains no user-facing text: it hands
## out translation keys (see LOCALIZATION_SPEC.md).
##
## The player always runs towards -Z. The corridor cross-section is the X/Y plane.
## "quarter" counts 90-degree gravity rotations about the Z axis:
##   0 = floor (up +Y), 1 = left wall (up +X), 2 = ceiling (up -Y), 3 = right wall (up -X)
## Pressing LEFT adds one quarter, pressing RIGHT subtracts one. The character is NOT
## teleported and the camera is not simply rotated: the gravity vector changes and the
## body falls across the corridor to the neighbouring surface, colliding with real geometry.

const FIXED_DT: float = 1.0 / 120.0
const HALF: float = 0.45
const EPS: float = 0.001
const FORWARD_SPEED: float = 14.0
const GRAVITY: float = 45.0
const SWITCH_IMPULSE: float = 9.0
const LATERAL_PULL: float = 8.0
const LATERAL_MAX: float = 12.0
const MAX_FALL_SPEED: float = 40.0
const VOID_DISTANCE: float = 9.0

enum State { RUNNING, DEAD, FINISHED }

var boxes: Array = []
var start_pos: Vector3 = Vector3.ZERO
var finish_z: float = -1000.0

var pos: Vector3 = Vector3.ZERO
var vel: Vector3 = Vector3.ZERO
var quarter: int = 0
var state: int = State.RUNNING
var death_reason: String = ""
var grounded: bool = false
var distance: float = 0.0
var switch_count: int = 0
var elapsed: float = 0.0


func _init(p_boxes: Array = [], p_start: Vector3 = Vector3.ZERO, p_finish_z: float = -1000.0) -> void:
    boxes = p_boxes
    start_pos = p_start
    finish_z = p_finish_z
    reset()


func reset() -> void:
    pos = start_pos
    vel = Vector3.ZERO
    quarter = 0
    state = State.RUNNING
    death_reason = ""
    grounded = false
    distance = 0.0
    switch_count = 0
    elapsed = 0.0


static func up_for_quarter(q: int) -> Vector3:
    match posmod(q, 4):
        0:
            return Vector3(0.0, 1.0, 0.0)
        1:
            return Vector3(1.0, 0.0, 0.0)
        2:
            return Vector3(0.0, -1.0, 0.0)
        _:
            return Vector3(-1.0, 0.0, 0.0)


func up() -> Vector3:
    return up_for_quarter(quarter)


func surface_index() -> int:
    return posmod(quarter, 4)


## Translation key of the surface the player currently stands on.
func surface_key() -> String:
    match surface_index():
        0:
            return "HUD_SURFACE_FLOOR"
        1:
            return "HUD_SURFACE_LEFT_WALL"
        2:
            return "HUD_SURFACE_CEILING"
        _:
            return "HUD_SURFACE_RIGHT_WALL"


## direction: -1 = gravity left, +1 = gravity right.
func switch_gravity(direction: int) -> void:
    if state != State.RUNNING:
        return
    quarter += (1 if direction < 0 else -1)
    switch_count += 1
    vel += -up() * SWITCH_IMPULSE


func step(dt: float) -> void:
    if state != State.RUNNING:
        return
    dt = minf(dt, 1.0 / 30.0)
    elapsed += dt
    var u: Vector3 = up()
    var g_axis: int = 0 if absf(u.x) > 0.5 else 1
    var l_axis: int = 1 - g_axis
    var g_sign: float = -(u.x + u.y)
    vel[g_axis] = clampf(vel[g_axis] + g_sign * GRAVITY * dt, -MAX_FALL_SPEED, MAX_FALL_SPEED)
    vel[l_axis] = clampf(-pos[l_axis] * LATERAL_PULL, -LATERAL_MAX, LATERAL_MAX)
    vel.z = -FORWARD_SPEED

    var vg: float = vel[g_axis]
    var hit_g: bool = _move_axis(g_axis, dt)
    grounded = hit_g and vg * g_sign > 0.0
    _move_axis(l_axis, dt)
    if _move_axis(2, dt):
        _die("crash")
        return

    distance = start_pos.z - pos.z
    if absf(pos.x) > VOID_DISTANCE or absf(pos.y) > VOID_DISTANCE:
        _die("void")
        return
    if pos.z <= finish_z:
        state = State.FINISHED


func _die(reason: String) -> void:
    state = State.DEAD
    death_reason = reason
    distance = start_pos.z - pos.z


func _player_box() -> AABB:
    return AABB(pos - Vector3(HALF, HALF, HALF), Vector3(HALF * 2.0, HALF * 2.0, HALF * 2.0))


## Moves along one axis and pushes the body out of any solid it overlaps.
## Returns true when a collision happened.
func _move_axis(axis: int, dt: float) -> bool:
    var delta: float = vel[axis] * dt
    if delta == 0.0:
        return false
    pos[axis] += delta
    var hit: bool = false
    var pbox: AABB = _player_box()
    for b in boxes:
        var bb: AABB = b
        if not pbox.intersects(bb):
            continue
        hit = true
        if delta > 0.0:
            pos[axis] = bb.position[axis] - HALF - EPS
        else:
            pos[axis] = bb.position[axis] + bb.size[axis] + HALF + EPS
        pbox = _player_box()
    if hit:
        vel[axis] = 0.0
    return hit


## Evaluates Stage 2 dynamic obstacles (moving_block, laser, crumbling, energy_wall, rotating_bar).
## Kept separate from step() so all Stage 1 deterministic tests remain unchanged.
func check_dynamic_hazards(hazards: Array, time_sec: float, dt: float) -> void:
    if state != State.RUNNING:
        return
    var p_surf: int = surface_index()
    for h in hazards:
        if bool(h.get("destroyed", false)):
            continue
        var z_min: float = float(h["z_min"])
        var z_max: float = float(h["z_max"])
        var in_z: bool = pos.z + HALF >= z_min and pos.z - HALF <= z_max
        if not in_z:
            continue
        var kind: String = String(h["kind"])
        var h_surf: int = int(h["surface"])
        var phase: float = float(h.get("phase", 0.0))
        var spd: float = float(h.get("speed", 1.65))
        match kind:
            "energy_wall":
                if p_surf == h_surf:
                    _die("crash")
                    return
            "moving_block":
                if p_surf == h_surf:
                    var block_offset: float = sin(time_sec * spd + phase) * 2.4
                    var player_lat: float = pos.x if (h_surf == 0 or h_surf == 2) else pos.y
                    if absf(player_lat - block_offset) < 1.35:
                        _die("crash")
                        return
            "laser":
                if p_surf == h_surf:
                    var active: bool = sin(time_sec * 2.1 + phase) > 0.15
                    if active:
                        _die("crash")
                        return
            "crumbling":
                if p_surf == h_surf:
                    var ct: float = float(h.get("crumble_timer", -1.0))
                    if ct < 0.0:
                        h["crumble_timer"] = 0.65
                    else:
                        ct -= dt
                        h["crumble_timer"] = ct
                        if ct <= 0.0:
                            h["destroyed"] = true
                            _die("void")
                            return
            "rotating_bar":
                var ang: float = fposmod(time_sec * 1.15 + phase, PI)
                # Safe when bar is roughly perpendicular to player's surface
                var danger_ang: bool = (p_surf == 0 or p_surf == 2) and (ang < 0.35 or ang > PI - 0.35)
                if (p_surf == 1 or p_surf == 3) and absf(ang - PI * 0.5) < 0.35:
                    danger_ang = true
                if danger_ang:
                    _die("crash")
                    return
