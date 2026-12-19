extends RefCounted
## Hand-authored Stage 1 test track: a four-sided corridor built from 12 m segments,
## with full-width barriers and missing panels (holes). Procedural generation with a
## passability validator is Stage 3; the escape rule used by the test bot lives in
## tests/route_bot.gd.
##
## Surface ids are the same as the simulation's "quarter":
##   0 = floor, 1 = left wall, 2 = ceiling, 3 = right wall

const SEG_LEN: float = 12.0
const HALF_W: float = 4.0
const THICK: float = 1.0
const BARRIER_H: float = 2.5
const BARRIER_LEN: float = 2.0
const DEFAULT_SEGMENTS: int = 18

## Collision boxes (AABB) used by the simulation.
var solids: Array = []
## Visual parts: {aabb, kind ("panel"|"barrier"), surface, z}.
var parts: Array = []
## Hazards: {surface, kind ("barrier"|"hole"), z_min, z_max, seg}.
var features: Array = []
## Stage 2 dynamic hazards: {kind, surface, z_min, z_max, seg, phase, speed, destroyed, crumble_timer}
var dynamic_hazards: Array = []
var segment_count: int = 0
var length: float = 0.0


static func start_position() -> Vector3:
    return Vector3(0.0, -HALF_W + 0.451, 0.0)


static func default_spec() -> Array:
    return [
        ["barrier", 4, 0],
        ["hole", 5, 0],
        ["hole", 6, 0],
        ["barrier", 8, 1],
        ["barrier", 9, 2],
        ["barrier", 10, 3],
        ["hole", 12, 0],
        ["hole", 13, 0],
        ["barrier", 15, 2],
    ]



static func stage2_spec() -> Array:
    return [
        ["barrier", 3, 0],
        ["crumbling", 5, 0],
        ["moving_block", 6, 1],
        ["laser", 8, 2],
        ["hole", 9, 0],
        ["energy_wall", 11, 3],
        ["rotating_bar", 13, 0],
        ["moving_block", 15, 2],
        ["laser", 17, 1],
        ["crumbling", 18, 3],
        ["energy_wall", 20, 0],
        ["rotating_bar", 22, 0],
    ]

static func panel_aabb(surface: int, z_min: float, z_len: float) -> AABB:
    var w: float = HALF_W
    var t: float = THICK
    match surface:
        0:
            return AABB(Vector3(-w, -w - t, z_min), Vector3(2.0 * w, t, z_len))
        1:
            return AABB(Vector3(-w - t, -w - t, z_min), Vector3(t, 2.0 * (w + t), z_len))
        2:
            return AABB(Vector3(-w, w, z_min), Vector3(2.0 * w, t, z_len))
        _:
            return AABB(Vector3(w, -w - t, z_min), Vector3(t, 2.0 * (w + t), z_len))


static func barrier_aabb(surface: int, z_min: float, z_len: float) -> AABB:
    var w: float = HALF_W
    var h: float = BARRIER_H
    match surface:
        0:
            return AABB(Vector3(-w, -w, z_min), Vector3(2.0 * w, h, z_len))
        1:
            return AABB(Vector3(-w, -w, z_min), Vector3(h, 2.0 * w, z_len))
        2:
            return AABB(Vector3(-w, w - h, z_min), Vector3(2.0 * w, h, z_len))
        _:
            return AABB(Vector3(w - h, -w, z_min), Vector3(h, 2.0 * w, z_len))


## spec entries: ["barrier" | "hole", segment_index, surface_id]
func build(seg_count: int, spec: Array) -> void:
    solids.clear()
    parts.clear()
    features.clear()
    dynamic_hazards.clear()
    segment_count = seg_count
    length = float(seg_count) * SEG_LEN

    var holes: Dictionary = {}
    var barriers: Dictionary = {}
    for entry in spec:
        var kind: String = String(entry[0])
        var seg_idx: int = int(entry[1])
        var surf_idx: int = int(entry[2])
        var spec_key: String = "%d:%d" % [seg_idx, surf_idx]
        if kind == "hole":
            holes[spec_key] = true
        elif kind == "barrier":
            barriers[spec_key] = true
        elif kind in ["moving_block", "laser", "crumbling", "energy_wall", "rotating_bar"]:
            var z_top_h: float = -float(seg_idx) * SEG_LEN
            var z_center: float = z_top_h - SEG_LEN * 0.5
            dynamic_hazards.append({
                "kind": kind,
                "surface": surf_idx,
                "seg": seg_idx,
                "z_min": z_center - 1.3,
                "z_max": z_center + 1.3,
                "phase": float(seg_idx) * 1.15,
                "speed": 1.65,
                "destroyed": false,
                "crumble_timer": -1.0,
            })

    var open_holes: Dictionary = {}
    for seg in range(seg_count):
        var z_top: float = -float(seg) * SEG_LEN
        var z_bottom: float = z_top - SEG_LEN
        for surface in range(4):
            var key: String = "%d:%d" % [seg, surface]
            if holes.has(key):
                if open_holes.has(surface) and int(open_holes[surface]["seg"]) == seg - 1:
                    open_holes[surface]["z_min"] = z_bottom
                    open_holes[surface]["seg"] = seg
                else:
                    var hole: Dictionary = {"surface": surface, "kind": "hole", "z_min": z_bottom, "z_max": z_top, "seg": seg}
                    features.append(hole)
                    open_holes[surface] = hole
            else:
                var panel: AABB = panel_aabb(surface, z_bottom, SEG_LEN)
                solids.append(panel)
                parts.append({"aabb": panel, "kind": "panel", "surface": surface, "z": z_bottom})
            if barriers.has(key):
                var b_z: float = z_top - (SEG_LEN + BARRIER_LEN) * 0.5
                var barrier: AABB = barrier_aabb(surface, b_z, BARRIER_LEN)
                solids.append(barrier)
                parts.append({"aabb": barrier, "kind": "barrier", "surface": surface, "z": b_z})
                features.append({"surface": surface, "kind": "barrier", "z_min": b_z, "z_max": b_z + BARRIER_LEN, "seg": seg})
