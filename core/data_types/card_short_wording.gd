@tool
class_name CardShortWording
extends Resource
## Shorter ways to say what a rules text says, for a spell page whose text does not fit ([CardView]; ADR
## dreams-cards-are-white-spell-pages-and-a-symbol-names-the-kind). Texts are generated from the effects, live numbers
## included, so a rule replaces a phrase, not a card's text. A card that fits keeps its full text; a shortened one shows
## the full text in its tooltip.

## A phrase of the full text (a regular expression: [code](\d+)[/code] is a number, [code]$1[/code] puts it back) and
## its short form. Every one that matches is used, first to last.
@export var phrases: Dictionary[String, String] = {}
## Also used on a card that says "Sweep" itself: its effects need not say that they hit every enemy.
@export var sweep_phrases: Dictionary[String, String] = {}


## [param text] in its short form.
func shorten(text: String, sweep: bool) -> String:
	var out: String = _apply(sweep_phrases, text) if sweep else text
	return _apply(phrases, out)


static func _apply(rules: Dictionary[String, String], text: String) -> String:
	for phrase: String in rules:
		var regex: RegEx = RegEx.create_from_string(phrase)
		if regex.is_valid():
			text = regex.sub(text, rules[phrase], true)
	return text
