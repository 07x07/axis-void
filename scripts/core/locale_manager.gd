extends RefCounted
## Central language registry on top of Godot's TranslationServer.
## Languages are described by localization/languages.json, so adding a language
## needs a .po file and one manifest entry, never a change to game logic.

const MANIFEST_PATH: String = "res://localization/languages.json"
const FALLBACK: String = "en"

## Array of Dictionary {code, name, file}; the order is the order of the language switcher.
var languages: Array = []
var current: String = FALLBACK


## Returns true when the manifest was read and contains the fallback language.
func load_manifest(path: String = MANIFEST_PATH) -> bool:
    languages.clear()
    var f := FileAccess.open(path, FileAccess.READ)
    if f == null:
        return false
    var parsed: Variant = JSON.parse_string(f.get_as_text())
    f.close()
    if typeof(parsed) != TYPE_ARRAY:
        return false
    for entry in parsed:
        if typeof(entry) != TYPE_DICTIONARY:
            continue
        var d: Dictionary = entry
        var code: String = str(d.get("code", ""))
        var lang_name: String = str(d.get("name", ""))
        var file: String = str(d.get("file", ""))
        if code == "" or lang_name == "" or file == "" or has_language(code):
            continue
        languages.append({"code": code, "name": lang_name, "file": file})
    return has_language(FALLBACK)


## Loads every language file and registers it with TranslationServer.
## Returns how many translations were registered.
func register_translations() -> int:
    var count: int = 0
    for lang in languages:
        var res: Resource = load(str(lang["file"]))
        if res is Translation:
            TranslationServer.add_translation(res)
            count += 1
        else:
            push_warning("Language file could not be loaded: %s" % str(lang["file"]))
    return count


func has_language(code: String) -> bool:
    for lang in languages:
        if str(lang["code"]) == code:
            return true
    return false


func file_for(code: String) -> String:
    for lang in languages:
        if str(lang["code"]) == code:
            return str(lang["file"])
    return ""


func native_name(code: String) -> String:
    for lang in languages:
        if str(lang["code"]) == code:
            return str(lang["name"])
    return code


## Saved choice first, then the system language, then English.
func pick_initial(saved: String, system_locale: String) -> String:
    if has_language(saved):
        return saved
    var sys_code: String = system_locale.replace("-", "_").split("_")[0].to_lower()
    if has_language(sys_code):
        return sys_code
    return FALLBACK


## Activates a language; unknown codes fall back to English. Returns the code in effect.
func apply(code: String) -> String:
    var target: String = code if has_language(code) else FALLBACK
    current = target
    TranslationServer.set_locale(target)
    return target


## The language that follows `code` in the manifest (wraps around).
func next_code(code: String) -> String:
    if languages.is_empty():
        return FALLBACK
    for i in range(languages.size()):
        if str(languages[i]["code"]) == code:
            return str(languages[(i + 1) % languages.size()]["code"])
    return str(languages[0]["code"])
