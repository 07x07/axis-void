extends SceneTree
## Headless localization tests (see LOCALIZATION_SPEC.md):
##   godot --headless --path . --script res://tests/run_locale_test.gd

const LocaleManager = preload("res://scripts/core/locale_manager.gd")
const SaveStore = preload("res://scripts/core/save_store.gd")

## Maximum text length (characters) per key prefix, placeholders counted as 8 characters.
## Extend this table whenever a new kind of UI string is added.
const BUDGETS: Dictionary = {
    "MSG_": 48,
    "HUD_HINT_": 26,
    "HUD_SURFACE_": 16,
    "HUD_INFO": 60,
    "SETTINGS_": 30,
}

var passed: int = 0
var failed: int = 0
var lm


func _initialize() -> void:
    lm = LocaleManager.new()
    test_manifest()
    test_completeness_and_quality()
    test_length_budgets()
    test_translation_lookup()
    test_language_selection()
    test_no_hardcoded_ui_text()
    test_saved_language()
    print("RESULT: %d passed, %d failed" % [passed, failed])
    quit(1 if failed > 0 else 0)


func expect(cond: bool, label: String) -> void:
    if cond:
        passed += 1
        print("  ok   ", label)
    else:
        failed += 1
        print("  FAIL ", label)


func load_translation(code: String) -> Translation:
    var res: Resource = load(lm.file_for(code))
    return res as Translation


func has_cyrillic(text: String) -> bool:
    for i in range(text.length()):
        var c: int = text.unicode_at(i)
        if c >= 0x0400 and c <= 0x04FF:
            return true
    return false


func placeholders(text: String) -> Array:
    var re := RegEx.new()
    re.compile("\\{[a-z_]+\\}")
    var out: Array = []
    for m in re.search_all(text):
        out.append(m.get_string())
    out.sort()
    return out


func test_manifest() -> void:
    print("test_manifest")
    expect(lm.load_manifest(), "manifest loads and contains the fallback language")
    expect(lm.has_language("en") and lm.has_language("ru"), "English and Russian are listed")
    expect(String(lm.languages[0]["code"]) == "en", "English is the first language")
    expect(lm.native_name("ru") == "Русский", "native names come from the manifest")
    expect(lm.register_translations() == lm.languages.size(), "every language file loads as a Translation")
    var bad = LocaleManager.new()
    expect(not bad.load_manifest("res://localization/does_not_exist.json"), "missing manifest is reported, not fatal")


func test_completeness_and_quality() -> void:
    print("test_completeness_and_quality")
    var base: Translation = load_translation("en")
    expect(base != null, "English file loads")
    if base == null:
        return
    var base_keys: Array = Array(base.get_message_list())
    expect(base_keys.size() >= 12, "English defines %d keys" % base_keys.size())
    for entry in lm.languages:
        var code: String = String(entry["code"])
        var res: Translation = load_translation(code)
        if res == null:
            expect(false, "%s: file loads" % code)
            continue
        expect(res.locale == code, "%s: header declares locale %s (got %s)" % [code, code, res.locale])
        var keys: Array = Array(res.get_message_list())
        var missing: Array = []
        var extra: Array = []
        for k in base_keys:
            if not keys.has(k):
                missing.append(k)
        for k in keys:
            if not base_keys.has(k):
                extra.append(k)
        expect(missing.is_empty(), "%s: no missing keys %s" % [code, str(missing)])
        expect(extra.is_empty(), "%s: no extra keys %s" % [code, str(extra)])
        var empty: Array = []
        var untranslated: Array = []
        var bad_placeholders: Array = []
        var no_cyrillic: Array = []
        for k in base_keys:
            if not keys.has(k):
                continue
            var text: String = String(res.get_message(k))
            var en_text: String = String(base.get_message(k))
            if text.strip_edges() == "":
                empty.append(k)
            if text == String(k) or (code != "en" and text == en_text):
                untranslated.append(k)
            if placeholders(text) != placeholders(en_text):
                bad_placeholders.append(k)
            if code == "ru" and not has_cyrillic(text):
                no_cyrillic.append(k)
        expect(empty.is_empty(), "%s: no empty strings %s" % [code, str(empty)])
        expect(untranslated.is_empty(), "%s: nothing left untranslated %s" % [code, str(untranslated)])
        expect(bad_placeholders.is_empty(), "%s: placeholders match English %s" % [code, str(bad_placeholders)])
        if code == "ru":
            expect(no_cyrillic.is_empty(), "ru: every string contains Cyrillic %s" % str(no_cyrillic))


func test_length_budgets() -> void:
    print("test_length_budgets")
    var re := RegEx.new()
    re.compile("\\{[a-z_]+\\}")
    for entry in lm.languages:
        var code: String = String(entry["code"])
        var res: Translation = load_translation(code)
        if res == null:
            continue
        var too_long: Array = []
        for k in Array(res.get_message_list()):
            var key: String = String(k)
            for prefix in BUDGETS:
                if key.begins_with(String(prefix)):
                    var sample: String = re.sub(String(res.get_message(k)), "WWWWWWWW", true)
                    if sample.length() > int(BUDGETS[prefix]):
                        too_long.append("%s=%d" % [key, sample.length()])
        expect(too_long.is_empty(), "%s: strings fit their length budgets %s" % [code, str(too_long)])


func test_translation_lookup() -> void:
    print("test_translation_lookup")
    lm.register_translations()
    lm.apply("en")
    var en_text: String = TranslationServer.translate("MSG_CRASHED")
    lm.apply("ru")
    var ru_text: String = TranslationServer.translate("MSG_CRASHED")
    expect(en_text != "MSG_CRASHED" and ru_text != "MSG_CRASHED", "tr() resolves keys in both languages")
    expect(en_text != ru_text and has_cyrillic(ru_text) and not has_cyrillic(en_text), "en and ru return different scripts")
    expect(ru_text == String(load_translation("ru").get_message("MSG_CRASHED")), "ru lookup matches the file")
    var formatted: String = TranslationServer.translate("HUD_INFO").format({"surface": "X", "distance": 42, "best": 99})
    expect(formatted.contains("42") and formatted.contains("99") and not formatted.contains("{"), "named placeholders are filled")
    lm.apply("en")


func test_language_selection() -> void:
    print("test_language_selection")
    expect(lm.pick_initial("ru", "en_US") == "ru", "saved language wins over the system language")
    expect(lm.pick_initial("", "ru_RU") == "ru", "system language is used when nothing is saved")
    expect(lm.pick_initial("", "ru") == "ru", "bare system code works")
    expect(lm.pick_initial("", "de_DE") == "en", "unsupported system language falls back to English")
    expect(lm.pick_initial("xx", "ru_RU") == "ru", "unknown saved value is ignored")
    expect(lm.pick_initial("", "") == "en", "empty system locale falls back to English")
    expect(lm.apply("zz") == "en" and TranslationServer.get_locale() == "en", "unknown language code applies English")
    expect(lm.next_code("en") == String(lm.languages[1]["code"]), "switcher moves to the next language")
    var last: String = String(lm.languages[lm.languages.size() - 1]["code"])
    expect(lm.next_code(last) == "en", "switcher wraps around to the first language")


func collect_scripts(path: String, out: Array) -> void:
    for f in DirAccess.get_files_at(path):
        if f.ends_with(".gd"):
            out.append(path.path_join(f))
    for d in DirAccess.get_directories_at(path):
        collect_scripts(path.path_join(d), out)


## Gameplay and UI scripts must not assign text literals; they use tr() keys instead.
func test_no_hardcoded_ui_text() -> void:
    print("test_no_hardcoded_ui_text")
    var files: Array = []
    collect_scripts("res://scripts", files)
    expect(files.size() >= 8, "scanned %d scripts" % files.size())
    var rules: Array = []
    for pattern in ["\\.text\\s*=\\s*\"", "(set_message|set_info)\\(\\s*\""]:
        var re := RegEx.new()
        re.compile(pattern)
        rules.append(re)
    var violations: Array = []
    for path in files:
        var f := FileAccess.open(String(path), FileAccess.READ)
        if f == null:
            continue
        var line_no: int = 0
        while not f.eof_reached():
            var line: String = f.get_line()
            line_no += 1
            if line.contains("# loc-ok"):
                continue
            for re in rules:
                if re.search(line) != null:
                    violations.append("%s:%d" % [path, line_no])
        f.close()
    expect(violations.is_empty(), "no user-facing literals in scripts %s" % str(violations))


func test_saved_language() -> void:
    print("test_saved_language")
    var path: String = "user://test_gravity_shift_locale.cfg"
    _remove(path)
    var s1 = SaveStore.new(path)
    expect(not s1.load_data() and s1.language == "", "no file: language is empty (follow system)")
    s1.language = "ru"
    expect(s1.save_data(), "language is saved")
    var s2 = SaveStore.new(path)
    expect(s2.load_data() and s2.language == "ru", "language survives a restart")
    _write(path, "[settings]\nlanguage=123\n")
    var s3 = SaveStore.new(path)
    s3.load_data()
    expect(s3.language == "", "non-string language value is ignored")
    _write(path, "<<<garbage [[[ = ")
    var s4 = SaveStore.new(path)
    expect(not s4.load_data() and s4.language == "", "corrupted file recovers to the default language")
    _remove(path)


func _write(path: String, text: String) -> void:
    var f := FileAccess.open(path, FileAccess.WRITE)
    if f != null:
        f.store_string(text)
        f.close()


func _remove(path: String) -> void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
