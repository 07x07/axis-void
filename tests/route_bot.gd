extends RefCounted
## Scripted pilot used by the tests. It follows one rule: when a hazard on the current
## surface is closer than LOOKAHEAD metres, switch to an adjacent surface that stays
## free of hazards until MARGIN metres past it. Handles both Stage 1 static features
## and Stage 2 dynamic hazards (including rotating_bar arrival timing).

const LOOKAHEAD: float = 11.0
const MARGIN: float = 8.0


static func surface_clear(track, surface: int, z_lo: float, z_hi: float) -> bool:
    for f in track.features:
        if int(f["surface"]) != surface:
            continue
        if float(f["z_min"]) < z_hi and float(f["z_max"]) > z_lo:
            return false
    for h in track.dynamic_hazards:
        if bool(h.get("destroyed", false)):
            continue
        if String(h["kind"]) == "rotating_bar":
            continue
        if int(h["surface"]) != surface:
            continue
        if float(h["z_min"]) < z_hi and float(h["z_max"]) > z_lo:
            return false
    return true


static func _bar_danger(surface: int, time_sec: float, phase: float) -> bool:
    var ang: float = fposmod(time_sec * 1.15 + phase, PI)
    if (surface == 0 or surface == 2) and (ang < 0.35 or ang > PI - 0.35):
        return true
    if (surface == 1 or surface == 3) and absf(ang - PI * 0.5) < 0.35:
        return true
    return false


## Returns -1 (gravity left), +1 (gravity right) or 0 (do nothing).
func decide(sim, track) -> int:
    var cur: int = posmod(sim.quarter, 4)
    var z: float = sim.pos.z
    for f in track.features:
        if int(f["surface"]) != cur:
            continue
        var dist: float = z - float(f["z_max"])
        if dist < 0.0 or dist > LOOKAHEAD:
            continue
        for d in [-1, 1]:
            var cand: int = posmod(cur + (1 if d < 0 else -1), 4)
            if surface_clear(track, cand, float(f["z_min"]) - MARGIN, z):
                return d
        return 0
    for h in track.dynamic_hazards:
        if bool(h.get("destroyed", false)):
            continue
        var dist: float = z - float(h["z_max"])
        if dist < 0.0 or dist > LOOKAHEAD:
            continue
        var kind: String = String(h["kind"])
        if kind == "rotating_bar":
            var t_arr: float = sim.elapsed + dist / 14.0
            var phase: float = float(h.get("phase", 0.0))
            if not _bar_danger(cur, t_arr, phase):
                continue
            for d in [-1, 1]:
                var cand: int = posmod(cur + (1 if d < 0 else -1), 4)
                if not _bar_danger(cand, t_arr, phase) and surface_clear(track, cand, float(h["z_min"]) - MARGIN, z):
                    return d
            return 0
        if int(h["surface"]) != cur:
            continue
        for d in [-1, 1]:
            var cand: int = posmod(cur + (1 if d < 0 else -1), 4)
            if surface_clear(track, cand, float(h["z_min"]) - MARGIN, z):
                return d
        return 0
    return 0
