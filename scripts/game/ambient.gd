class_name Ambient
extends RefCounted
## The garden's background life (swaying grass, drifting butterflies, the
## gentle bob of bubbles) runs on its own clock, which stops whenever the game
## is paused, the app is in the background, or reduce motion is on (T04).
## Nothing in the rules reads it: it is decoration only.

var t: float = 0.0
var running: bool = true


## Advances the clock unless paused, in the background, or calm. Returns the time.
func tick(delta: float, paused: bool, calm: bool) -> float:
	if running and not paused and not calm:
		t += delta
	return t


func stop() -> void:
	running = false


func start() -> void:
	running = true
