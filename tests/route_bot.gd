extends RefCounted
## Scripted pilot used by the tests. It follows one rule: when a hazard on the current
## surface is closer than LOOKAHEAD metres, switch to an adjacent surface that stays
## free of hazards until MARGIN metres past it. The same rule doubles as a simple
## passability check of a track (prototype of the Stage 3 validator).

const LOOKAHEAD: float = 11.0
const MARGIN: float = 8.0


static func surface_clear(track, surface: int, z_lo: float, z_hi: float) -> bool:
    for f in track.features:
        if int(f["surface"]) != surface:
            continue
        if float(f["z_min"]) < z_hi and float(f["z_max"]) > z_lo:
            return false
    return true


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
    return 0
