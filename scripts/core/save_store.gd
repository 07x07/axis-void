extends RefCounted
## Local progress storage (best distance, run counter, chosen language) with recovery
## from a missing or corrupted file: bad data never crashes the game, it falls back to defaults.

const DEFAULT_PATH: String = "user://gravity_shift_save.cfg"
const SECTION: String = "progress"
const SETTINGS: String = "settings"

var path: String = DEFAULT_PATH
var best_distance: float = 0.0
var runs: int = 0
var last_distance: float = 0.0
## Language code chosen by the player; "" means "follow the system language".
var language: String = ""


func _init(p_path: String = DEFAULT_PATH) -> void:
    path = p_path


## Returns true when a valid file was read; otherwise defaults are used.
func load_data() -> bool:
    best_distance = 0.0
    runs = 0
    last_distance = 0.0
    language = ""
    var cfg := ConfigFile.new()
    var err: int = cfg.load(path)
    if err != OK:
        return false
    var b: Variant = cfg.get_value(SECTION, "best_distance", 0.0)
    var r: Variant = cfg.get_value(SECTION, "runs", 0)
    var lang: Variant = cfg.get_value(SETTINGS, "language", "")
    if (typeof(b) == TYPE_FLOAT or typeof(b) == TYPE_INT) and float(b) >= 0.0 and float(b) < 10000000.0:
        best_distance = float(b)
    if typeof(r) == TYPE_INT and int(r) >= 0:
        runs = int(r)
    if typeof(lang) == TYPE_STRING and String(lang).length() > 0 and String(lang).length() <= 16:
        language = String(lang)
    return true


## Returns true when this run is a new personal best.
func record_run(distance: float) -> bool:
    runs += 1
    last_distance = distance
    if distance > best_distance:
        best_distance = distance
        return true
    return false


func save_data() -> bool:
    var cfg := ConfigFile.new()
    cfg.set_value(SECTION, "best_distance", best_distance)
    cfg.set_value(SECTION, "runs", runs)
    cfg.set_value(SETTINGS, "language", language)
    var err: int = cfg.save(path)
    return err == OK
