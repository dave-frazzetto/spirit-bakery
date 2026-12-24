extends GutTest
## The onboarding catalogue and the tags (ADR onboarding-is-tagged-with-the-mechanics-it-teaches-from-one-catalogue):
## every onboarding says what it teaches, every tag names a catalogued mechanic, every owner path exists, and code
## onboardings and their markers find each other. Invariants only: no mechanic or onboarding is named here.

var catalogue: OnboardingCatalogue
var items: Array[OnboardingIndex.Item] = []


func before_all() -> void:
	catalogue = OnboardingIndex.load_catalogue()
	items = OnboardingIndex.items(catalogue)


func test_catalogue_loads_with_unique_ids() -> void:
	assert_not_null(catalogue, "data/onboarding/catalogue.tres loads")
	assert_false(catalogue.mechanics.is_empty(), "the catalogue lists mechanics")
	var seen: Dictionary[StringName, bool] = {}
	for m: MechanicData in catalogue.mechanics:
		assert_not_null(m, "no empty mechanic")
		assert_ne(m.id, &"", "a mechanic has an id")
		assert_false(seen.has(m.id), "mechanic %s is unique" % m.id)
		seen[m.id] = true
		assert_false(m.summary.strip_edges().is_empty(), "%s has a summary" % m.id)
		assert_false(m.owner_paths.is_empty(), "%s names its owner paths" % m.id)
	var entries: Dictionary[StringName, bool] = {}
	for entry: OnboardingEntry in catalogue.onboardings:
		assert_not_null(entry, "no empty onboarding entry")
		assert_ne(entry.id, &"", "an onboarding entry has an id")
		assert_false(entries.has(entry.id), "onboarding %s is unique" % entry.id)
		entries[entry.id] = true
		assert_false(entry.summary.strip_edges().is_empty(), "%s has a summary" % entry.id)


func test_every_owner_path_exists() -> void:
	for m: MechanicData in catalogue.mechanics:
		for path: String in m.owner_paths:
			assert_true(OnboardingIndex.path_exists(path), "mechanic %s: owner path %s exists" % [m.id, path])
	for entry: OnboardingEntry in catalogue.onboardings:
		assert_false(entry.owner_paths.is_empty(), "%s names where it is played" % entry.id)
		for path: String in entry.owner_paths:
			assert_true(OnboardingIndex.path_exists(path), "onboarding %s: owner path %s exists" % [entry.id, path])


func test_every_onboarding_teaches_or_is_story_only() -> void:
	var kinds: Dictionary[StringName, int] = {}
	for item: OnboardingIndex.Item in items:
		kinds[item.kind] = kinds.get(item.kind, 0) + 1
		if item.story_only:
			assert_true(item.teaches.is_empty(), "%s %s: story_only and teaches exclude each other" % [item.kind, item.id])
		else:
			assert_false(item.teaches.is_empty(), "%s %s (%s): tag what it teaches, or mark it story_only" % [item.kind, item.id, item.path])
	assert_true(kinds.has(OnboardingIndex.KIND_BEAT), "story beats were found")
	assert_true(kinds.has(OnboardingIndex.KIND_TOUR), "tour files were found")


func test_every_tag_is_a_catalogued_mechanic() -> void:
	for item: OnboardingIndex.Item in items:
		for tag: StringName in item.teaches:
			assert_true(catalogue.has_mechanic(tag), "%s %s: '%s' is a mechanic of the catalogue" % [item.kind, item.id, tag])


func test_code_onboardings_and_their_markers_find_each_other() -> void:
	var markers: Dictionary[StringName, Array] = OnboardingIndex.code_markers()
	var entry_ids: Dictionary[StringName, bool] = {}
	for entry: OnboardingEntry in catalogue.onboardings:
		entry_ids[entry.id] = true
		assert_true(markers.has(entry.id), "%s: a script carries '# %s%s'" % [entry.id, OnboardingIndex.MARKER, entry.id])
		if markers.has(entry.id):
			var in_owner: bool = false
			for path: String in markers[entry.id]:
				in_owner = in_owner or entry.owner_paths.has(path)
			assert_true(in_owner, "%s: the marker sits in one of its owner paths (found in %s)" % [entry.id, markers[entry.id]])
	for id: StringName in markers:
		assert_true(entry_ids.has(id), "marker '%s' in %s has a catalogue entry" % [id, markers[id]])
