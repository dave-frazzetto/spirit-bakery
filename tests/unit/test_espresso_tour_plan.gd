extends GutTest
## EspressoTourPlan: which onboarding demo parts play when the espresso overlay opens (PRD cafe-and-popularity FR-31).

const P := EspressoTourPlan.Part


func test_first_use_without_the_steamer_plays_the_espresso_part() -> void:
	assert_eq(EspressoTourPlan.parts(false, false, false), [P.ESPRESSO] as Array[EspressoTourPlan.Part])


func test_first_use_with_the_steamer_plays_both_parts_in_order() -> void:
	assert_eq(EspressoTourPlan.parts(true, false, false), [P.ESPRESSO, P.MILK] as Array[EspressoTourPlan.Part])


func test_the_steamer_bought_later_plays_only_the_milk_part() -> void:
	assert_eq(EspressoTourPlan.parts(true, true, false), [P.MILK] as Array[EspressoTourPlan.Part])


func test_nothing_plays_once_seen() -> void:
	assert_true(EspressoTourPlan.parts(false, true, false).is_empty(), "no steamer: the milk part waits")
	assert_true(EspressoTourPlan.parts(true, true, true).is_empty())


func test_each_part_has_its_own_flag() -> void:
	assert_ne(EspressoTourPlan.flag_for(P.ESPRESSO), EspressoTourPlan.flag_for(P.MILK))
