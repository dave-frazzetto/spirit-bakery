@abstract
class_name BeatAction
extends Resource
## Base class of what a [StoryBeat] does, one step at a time: [PlayTimelineAction], [FadeAction],
## [SetFlagAction], [WaitAction]. One small script per kind (like [CardEffect]).
##
## Actions are shared Resources and never change themselves: everything they do goes through the
## [param director] (a [BeatRunner], the [code]StoryDirector[/code] autoload in the game). The director awaits
## [method run], or [method run_instant] when it plays instantly (tests).


## Does the action and returns when it is done (may await).
@abstract func run(director: BeatRunner) -> void


## The instant path (tests, [code]StoryDirector.instant[/code]): same end state, no waiting where possible.
## Defaults to [method run].
func run_instant(director: BeatRunner) -> void:
	await run(director)


## True when [method run] never waits and shows nothing (a flag). A moment whose beats are all immediate plays at once,
## even while other beats are playing or being cancelled.
func is_immediate() -> bool:
	return false


## Short text for logs and the designer guide.
func describe() -> String:
	return get_script().get_global_name()
