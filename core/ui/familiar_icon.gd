class_name FamiliarIcon
extends ArtView
## The witch's familiar as a small icon: its medallion portrait, or its placeholder block with its name. Says "the
## familiar did this" where a word would be too long (the cafe counter's sales).


## An icon of [param edge] pixels for the familiar she has with her ([method FamiliarRoster.default_familiar]).
static func make(edge: float) -> FamiliarIcon:
	var icon := FamiliarIcon.new()
	icon.custom_minimum_size = Vector2(edge, edge)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var familiar: FamiliarData = FamiliarModifiers.roster().default_familiar()
	if familiar != null:
		icon.texture = familiar.portrait
		icon.color = familiar.placeholder_color
		icon.label_text = familiar.display_name if familiar.portrait == null else ""
		icon.tooltip_text = familiar.display_name
	icon.font_size = TextStyle.px(TextStyle.Role.SMALL)
	return icon
