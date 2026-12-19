extends GutTest
## Writers' *italic* and **bold** marks in timeline lines.


func test_marks_become_bbcode_and_lone_asterisks_stay() -> void:
	assert_eq(DialogueManager.emphasis_to_bbcode("I *totally* had it"), "I [i]totally[/i] had it")
	assert_eq(DialogueManager.emphasis_to_bbcode("I am **Obi, the Spirit**. I *am*."), "I am [b]Obi, the Spirit[/b]. I [i]am[/i].")
	assert_eq(DialogueManager.emphasis_to_bbcode("2 * 3 * 4"), "2 * 3 * 4")
	assert_eq(DialogueManager.emphasis_to_bbcode("Ahem *cough"), "Ahem *cough")
