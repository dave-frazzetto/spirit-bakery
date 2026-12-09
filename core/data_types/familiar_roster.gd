class_name FamiliarRoster
extends Resource
## Every familiar the spell book's Familiars section shows, in medallion order. Edit
## `data/familiars/familiar_roster.tres`.

@export var familiars: Array[FamiliarData] = []


## The familiar with [param id], or null.
func find(id: StringName) -> FamiliarData:
	for familiar: FamiliarData in familiars:
		if familiar != null and familiar.id == id:
			return familiar
	return null


## The first revealed familiar (selected when the section opens), else the first one, else null.
func default_familiar() -> FamiliarData:
	for familiar: FamiliarData in familiars:
		if familiar != null and familiar.revealed:
			return familiar
	for familiar: FamiliarData in familiars:
		if familiar != null:
			return familiar
	return null
