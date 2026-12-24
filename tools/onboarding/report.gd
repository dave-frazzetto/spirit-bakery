extends Node
## Prints which onboarding teaches which mechanic (ADR
## onboarding-is-tagged-with-the-mechanics-it-teaches-from-one-catalogue):
##   $GODOT --headless --path . res://tools/onboarding/report.tscn
## (a scene, not a `-s` script: the tour data reads the InputMode autoload, which `-s` scripts cannot see).
## Before changing a mechanic, look up its id here: every onboarding listed under it changes in the same PR.


func _ready() -> void:
	var catalogue: OnboardingCatalogue = OnboardingIndex.load_catalogue()
	if catalogue == null:
		printerr("cannot load %s" % OnboardingIndex.CATALOGUE_PATH)
		get_tree().quit(1)
		return
	var by_mechanic: Dictionary[StringName, Array] = OnboardingIndex.by_mechanic(catalogue)
	var untaught: Array[StringName] = []
	print("Onboarding by mechanic (%s)\n" % OnboardingIndex.CATALOGUE_PATH)
	for id: StringName in by_mechanic:
		var mechanic: MechanicData = catalogue.mechanic(id)
		var title: String = String(id) if mechanic != null else "%s  [NOT IN THE CATALOGUE]" % id
		print(title)
		if mechanic != null:
			print("  %s" % mechanic.summary)
			print("  owners: %s" % ", ".join(mechanic.owner_paths))
		var list: Array = by_mechanic[id]
		if list.is_empty():
			untaught.append(id)
			print("  (no onboarding)")
		for item: OnboardingIndex.Item in list:
			print("  - %-5s %-28s %s" % [item.kind, item.id, item.path])
		print("")
	var story: Array[String] = []
	for item: OnboardingIndex.Item in OnboardingIndex.items(catalogue):
		if item.story_only:
			story.append(String(item.id))
	print("Story-only beats: %s" % ", ".join(story))
	print("Mechanics with no onboarding: %s" % ", ".join(untaught))
	get_tree().quit(0)
