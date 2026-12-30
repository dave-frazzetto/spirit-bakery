extends GutTest
## Smoke test of the economy sim (tests/support/economy_sim.gd): whole days on the real map, dungeon to cafe. Invariants
## only, never balance numbers: it runs, it is deterministic for a seed, money never goes negative and no plan uses an
## ingredient the pantry does not hold.

const DAYS: int = 2


func before_each() -> void:
	EconomySim.cached_runs = {}
	EconomySim.play_missing_runs = true


func after_all() -> void:
	EconomySim.cached_runs = {}


func test_a_campaign_runs_and_keeps_its_invariants() -> void:
	var data: EconomySim.Data = EconomySim.Data.load_default()
	for profile: EconomySim.Profile in [EconomySim.profile_named("struggling"), EconomySim.profile_named("good")]:
		var records: Array[Dictionary] = EconomySim.run_campaign(profile, 1, DAYS, data)
		assert_eq(records.size(), DAYS, "%s plays every day" % profile.name)
		for r: Dictionary in records:
			assert_gte(int(r["obols"]), 0, "%s day %d: Obols never negative" % [profile.name, r["day"]])
			assert_gte(int(r["spent"]), 0)
			assert_gte(int(r["income"]), 0)
			assert_eq(int(r["violations"]), 0, "%s day %d: the plan only uses what the pantry holds" % [profile.name, r["day"]])
			assert_lte(int(r["plan"]["pastries"]), int(r["baked"]), "every planned pastry is baked (upgrade extras on top)")
			assert_eq(int(r["outcomes"][0]) + int(r["outcomes"][1]), (r["plan"]["by_recipe"] as Dictionary).size(),
					"one bake per filled slot")
			assert_lte(int(r["cafe"]["served"]) - int(r["cafe"]["drinks"]) + int(r["cafe"]["counter_sold"]), int(r["baked"]),
					"no pastry sold that was not baked")
	assert_ne(EconomySim.format({"okay": [EconomySim.run_campaign(EconomySim.profile_named("okay"), 2, 1, data)]}), "")


func test_the_same_seed_gives_the_same_campaign() -> void:
	var profile: EconomySim.Profile = EconomySim.profile_named("okay")
	var first: Array[Dictionary] = EconomySim.run_campaign(profile, 3, DAYS)
	EconomySim.cached_runs = {}
	var second: Array[Dictionary] = EconomySim.run_campaign(profile, 3, DAYS)
	assert_eq(JSON.stringify(first), JSON.stringify(second), "a campaign is a pure function of its seed")


func test_saved_runs_replay_the_same_campaign_without_fights() -> void:
	var profile: EconomySim.Profile = EconomySim.profile_named("okay")
	var played: Array[Dictionary] = EconomySim.run_campaign(profile, 4, DAYS)
	var saved: Variant = JSON.parse_string(JSON.stringify(EconomySim.cached_runs))
	EconomySim.cached_runs = saved
	EconomySim.play_missing_runs = false
	var replayed: Array[Dictionary] = EconomySim.run_campaign(profile, 4, DAYS)
	assert_eq(JSON.stringify(replayed), JSON.stringify(played), "a replay from saved runs (JSON round trip) matches")
