class_name KeywordEntry
extends Resource
## One game term explained in the card keyword tooltip ([KeywordGlossary]).

## The word as it appears in card text (matched case-insensitively, whole words), e.g. "Rude Awakening".
@export var keyword: String = ""
## Short player-facing explanation, one or two lines.
@export_multiline var description: String = ""
