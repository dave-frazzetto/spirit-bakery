@tool
class_name WorldText
extends Label3D
## Text standing in a 3D room (signs, prompts): a Label3D takes no theme variation, so it reads the [TextStyle] itself.


func _init() -> void:
	font = TextStyle.current().bold
	font_size = TextStyle.current().world


## The style decides: never store a copy in a scene.
func _validate_property(property: Dictionary) -> void:
	if property.name in ["font", "font_size"]:
		property.usage = PROPERTY_USAGE_NONE
