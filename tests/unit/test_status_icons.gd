extends GutTest
## Every status of data/statuses has its own badge art (StatusEffect.icon): no status falls back to a drawn shape.


func test_every_status_has_an_icon() -> void:
	var dir: DirAccess = DirAccess.open("res://data/statuses")
	assert_not_null(dir)
	var count: int = 0
	for file: String in dir.get_files():
		if not file.ends_with(".tres"):
			continue
		var status: StatusEffect = load("res://data/statuses/" + file) as StatusEffect
		assert_not_null(status, file)
		if status != null:
			count += 1
			assert_not_null(status.icon, "%s has an icon" % file)
	assert_gt(count, 0, "statuses were found")
