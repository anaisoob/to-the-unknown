extends Node
## The game's language (autoload Lang; horizons/i18n): English, or German from gen/lang/de.json
## (the fork's po/uh/de.po and the port's own lang/de.po, tools/convert_lang.py). The setting
## "Language" is a code ("": the system's language, as the fork's "System default").
## Godot translates the texts of labels, buttons and tooltips by itself when they are a whole
## English text of the catalogue; texts made of parts go through t() / tn() before they are
## put together. The English texts are the fork's msgids, with {name} for what is filled in.

const LANGS := {"de": "Deutsch", "en": "English"}  # LANGUAGENAMES of the languages the port has
const SETTINGS := "user://settings.cfg"

var code := "en"           # the language in use
var _catalogues := {}      # code -> {msgid: msgstr or [forms]}


func _ready() -> void:
	var choice := setting()
	for a in OS.get_cmdline_user_args():  # --lang=de: this run in that language (tests, previews)
		if a.begins_with("--lang="):
			choice = a.trim_prefix("--lang=")
	apply(choice)


## The saved choice: "" (the system's), "de" or "en".
static func setting() -> String:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	return str(cfg.get_value("uh", "Language", ""))


static func save_setting(value: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("uh", "Language", value)
	cfg.save(SETTINGS)


## The system's language if the port has it, else English (change_language with no language).
static func system_code() -> String:
	var lang := OS.get_locale_language()
	return lang if LANGS.has(lang) else "en"


## change_language: the texts shown change at once (Godot retranslates what it translated).
func apply(choice: String) -> void:
	code = choice if LANGS.has(choice) else system_code()
	for tr in _translations:
		TranslationServer.remove_translation(tr)
	_translations.clear()
	if code != "en":
		var t := Translation.new()
		t.locale = code
		for msgid in _catalogue(code):
			var v = _catalogues[code][msgid]
			if v is Array:
				t.add_plural_message(msgid, PackedStringArray(v))
			else:
				t.add_message(msgid, str(v))
		TranslationServer.add_translation(t)
		_translations.append(t)
	TranslationServer.set_locale(code)


var _translations: Array = []


func _catalogue(lang: String) -> Dictionary:
	if not _catalogues.has(lang):
		var path := "res://gen/lang/%s.json" % lang
		var d = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_catalogues[lang] = d if d is Dictionary else {}
	return _catalogues[lang]


## T(): the text in the game's language, with {name} filled in from values.
func t(msgid: String, values := {}) -> String:
	var s := String(TranslationServer.translate(msgid))
	return s.format(values) if not values.is_empty() else s


## NT(): one or more (German and English: n == 1 is the singular).
func tn(singular: String, plural: String, n: int, values := {}) -> String:
	var forms = _catalogue(code).get(singular) if code != "en" else null
	var s: String
	if forms is Array and forms.size() >= 2:
		s = str(forms[0] if n == 1 else forms[1])
	else:
		s = singular if n == 1 else plural
	return s.format(values) if not values.is_empty() else s


## Share of the fork's texts the language has (get_language_translation_stats), 0..100.
func completed(lang: String) -> int:
	if lang == "en" or not LANGS.has(lang):
		return 100
	var stats = JSON.parse_string(FileAccess.get_file_as_string("res://gen/lang/stats.json"))
	return int(stats.get(lang, 0)) if stats is Dictionary else 0


## The game's data in the language (objecttranslations): the names and tooltips of buildings,
## goods, ships, the tiers, the messages, the build menu. Made when a game starts, so a
## changed language shows there from the next game on (or a loaded one).
func localize_world(w: Dictionary) -> void:
	if code == "en":
		return
	for b in w.get("buildings", {}).values():
		for k in ["name", "tooltip"]:
			if b.get(k) is String and b[k] != "":
				b[k] = t(b[k])
		if b.get("names") is Array:
			b.names = b.names.map(func(n): return t(str(n)))
	for group in ["resources", "ship_units", "units"]:
		for e in w.get(group, {}).values():
			if e is Dictionary and e.get("name") is String:
				e.name = t(e.name)
	if w.get("ship") is Dictionary and w.ship.get("name") is String:
		w.ship.name = t(w.ship.name)
	for k in ["tier_names", "trail_names"]:
		if w.get(k) is Array:
			w[k] = w[k].map(func(n): return t(str(n)))
	if w.get("trail_tooltip") is String:
		w.trail_tooltip = t(w.trail_tooltip)
	for m in w.get("messages", {}).values():
		m.text = t(str(m.text))
	for menu in [w.get("build_menu", []), w.get("build_menu_classes", [])]:
		for tab in menu:
			for k in ["headline", "help"]:
				if tab.get(k) is String:
					tab[k] = t(tab[k])
			for row in tab.get("rows", []):
				row.label = t(str(row.label))
