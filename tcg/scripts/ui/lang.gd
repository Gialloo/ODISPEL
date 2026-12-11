class_name Lang
## Lingua del gioco: italiano o inglese (richiesta dell'autore, 11/12/2026).
## Il testo sorgente è misto (schermate nuove in inglese, vecchie in italiano), quindi ci sono due tabelle:
## data/lang/it.json traduce l'inglese in italiano, data/lang/en.json l'italiano in inglese.
## Una frase che manca nella tabella resta com'è scritta nel codice.

const CODES := ["it", "en"]
const NAMES := {"it": "Italiano", "en": "English"}
static var _loaded := false


static func default_code() -> String:
	return "it" if OS.get_locale_language() == "it" else "en"


static func setup() -> void:
	if _loaded:
		return
	_loaded = true
	var tables := {}
	for code in CODES:
		var path := "res://data/lang/%s.json" % code
		var d = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		tables[code] = d if typeof(d) == TYPE_DICTIONARY else {}
	for code in CODES:
		var t := Translation.new()
		t.locale = code
		# Le frasi dell'altra tabella restano come sono: senza questo Godot userebbe la lingua di riserva (inglese)
		# e in italiano le schermate scritte in italiano uscirebbero tradotte in inglese.
		for other in CODES:
			if other != code:
				for k in tables[other]:
					t.add_message(k, k)
		for k in tables[code]:
			if not String(k).begins_with("_"):
				t.add_message(k, tables[code][k])
		TranslationServer.add_translation(t)


static func apply(code: String) -> void:
	setup()
	TranslationServer.set_locale(code if code in CODES else default_code())
