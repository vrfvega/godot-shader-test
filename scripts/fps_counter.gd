extends Label
## On-screen frame rate and frame time, measured from the real wall clock between frames
## (not the engine's delta, which is wrong when the frame clock is fixed or capped).
## Averaged over a short window and refreshed a few times per second so it's readable.

const REFRESH := 0.25 # seconds between label updates

var _last_usec := 0
var _window_ms := 0.0
var _window_frames := 0


func _ready() -> void:
	_last_usec = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	_window_ms += (now - _last_usec) / 1000.0
	_window_frames += 1
	_last_usec = now

	if _window_ms >= REFRESH * 1000.0:
		var fps := _window_frames * 1000.0 / _window_ms
		var frame_ms := _window_ms / _window_frames
		text = "%d FPS  ·  %.2f ms" % [roundi(fps), frame_ms]
		_window_ms = 0.0
		_window_frames = 0
