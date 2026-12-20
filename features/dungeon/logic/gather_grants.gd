class_name GatherGrants
extends RefCounted
## The gathered ingredients still on their way (ADR gather-reactions-per-spot-kind-grant-when-the-animation-ends-flush-on-every-exit): a press uses the spot at once,
## but what it gives is granted only when its reaction ends, [member Grant.seconds_left] later. [method advance]
## hands over the grants that came due, [method flush] every grant still pending (a fight starts, the room is left,
## the run ends, the game saves). Each grant is handed over exactly once. Node-free.


class Grant extends RefCounted:
	## Ingredient id -> count, what the press gave.
	var bundle: Dictionary[StringName, int] = {}
	## Who gave it (the world passes its gathering spot); never read here.
	var source: Variant
	var seconds_left: float = 0.0


var _pending: Array[Grant] = []


## Queues [param bundle] from [param source], due in [param seconds]. An empty bundle is not queued (returns null).
func press(bundle: Dictionary[StringName, int], source: Variant, seconds: float) -> Grant:
	if bundle.is_empty():
		return null
	var grant := Grant.new()
	grant.bundle = bundle.duplicate()
	grant.source = source
	grant.seconds_left = maxf(seconds, 0.0)
	_pending.append(grant)
	return grant


## Moves time on by [param delta] seconds; returns the grants now due (in press order), removed from the queue.
func advance(delta: float) -> Array[Grant]:
	var due: Array[Grant] = []
	for grant: Grant in _pending.duplicate():
		grant.seconds_left -= delta
		if grant.seconds_left <= 0.0:
			due.append(grant)
			_pending.erase(grant)
	return due


## Every grant still pending (in press order), at once; the queue is left empty.
func flush() -> Array[Grant]:
	var all: Array[Grant] = _pending.duplicate()
	_pending.clear()
	return all


func pending_count() -> int:
	return _pending.size()


func is_empty() -> bool:
	return _pending.is_empty()
