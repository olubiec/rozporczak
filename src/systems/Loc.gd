class_name Loc
extends RefCounted
## Tlumaczenia. Teksty w kodzie sa po angielsku i sa zarazem kluczami; polski lezy w assets/i18n/pl.po.
## Labele i przyciski tlumacza sie same, a przez Loc.t ida zdania z liczbami i teksty rysowane recznie.

const LANGUAGES: Array[String] = ["en", "pl"]
const NAMES := {"en": "English", "pl": "Polski"}


static func t(text: String) -> String:
	return text if text == "" else String(TranslationServer.translate(text))


static func next() -> String:
	return LANGUAGES[(LANGUAGES.find(current()) + 1) % LANGUAGES.size()]


static func current() -> String:
	return "pl" if TranslationServer.get_locale().begins_with("pl") else "en"
