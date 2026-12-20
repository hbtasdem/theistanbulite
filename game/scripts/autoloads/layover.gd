# layover.gd  (autoload name: Layover)
# ---------------------------------------------------------------------------
# The layover clock: the in-game time of day, and how long until the
# player's next flight. This is the "never miss a flight" pillar.
#
# The clock only exists once the player has scanned their boarding pass:
#
#     Layover.start_from_ticket(ticket)   # after the scan
#     Layover.running = true              # let time pass (each scene decides)
#     Layover.minutes_left()              # e.g. 487.5
#     Layover.can_fit(360)                # is there time for a 6-hour trip?
#
# Everything is saved in GameState: data["trip"] (the boarding pass) and
# data["clock_minutes"] (the time of day, in minutes after midnight).
#
# THE SAFETY RULES
#   - can_fit() only says yes if, after the activity, at least
#     HEAD_TO_GATE_MINUTES are still left. Scenes must check it before
#     letting the player choose something that takes time.
#   - Below HEAD_TO_GATE_MINUTES, is_time_short() is true: scenes gently
#     tell the player to head to their gate.
#   - The clock never runs past BOARDING_MINUTES before departure. It
#     simply waits there, so the player can never miss their flight.
# ---------------------------------------------------------------------------
extends Node

signal started      # the boarding pass was scanned: the clock appears
signal time_short   # just crossed into "time to head to your gate"

## How fast in-game time passes: game minutes per real second.
## 0.5 means one real minute = 30 game minutes.
const GAME_MINUTES_PER_SECOND := 0.5
## Less than this left: time to head to the gate.
const HEAD_TO_GATE_MINUTES := 90.0
## The clock stops this long before departure (boarding time).
const BOARDING_MINUTES := 45.0
## How much time a trip into the city needs (a Touristanbul-sized outing).
## can_fit() adds HEAD_TO_GATE_MINUTES on top. The Arrivals sign and
## Deniz's list both use this.
const CITY_TRIP_MINUTES := 360.0

## Should time pass right now? Scenes switch this on while the player is
## free to play, and off during menus or cutscenes if they like.
var running := false
## Scenes far from the airport (the city) set this: once only this many
## minutes are left before departure, the clock waits, so the way back to
## the gate always fits. 0 = no hold (only boarding time stops the clock).
var hold_minutes_left := 0.0

var _was_short := false
var _save_timer := 0.0


# --- Reading the clock -------------------------------------------------------

# Has the boarding pass been scanned (so there is a flight to count down to)?
func is_active() -> bool:
	return GameState.data["trip"].has("departs_at")


# The time of day, in minutes after midnight.
func now() -> float:
	return GameState.data["clock_minutes"]


# Minutes until departure (0 if there's no flight yet).
func minutes_left() -> float:
	if not is_active():
		return 0.0
	return float(GameState.data["trip"]["departs_at"]) - now()


# Is there time for something that takes `minutes`, and still reach the
# gate calmly afterwards?
func can_fit(minutes: float) -> bool:
	return is_active() and minutes_left() - minutes >= HEAD_TO_GATE_MINUTES


# True when it's time to head to the gate.
func is_time_short() -> bool:
	return is_active() and minutes_left() <= HEAD_TO_GATE_MINUTES


# The boarding pass, or an empty Dictionary before the scan.
func trip() -> Dictionary:
	return GameState.data["trip"]


# --- Starting and stopping -------------------------------------------------

# Fill in the trip from a boarding pass (see data/tickets/) and start the
# clock at the time we landed.
func start_from_ticket(ticket: Dictionary) -> void:
	var lands := parse_time(ticket.get("lands_at", "07:40"))
	var departs := parse_time(ticket.get("departs_at", "16:40"))
	if departs <= lands:
		departs += 24 * 60   # the flight is after midnight
	var trip_data := ticket.duplicate()
	trip_data["lands_at"] = lands
	trip_data["departs_at"] = departs
	trip_data["layover_minutes"] = departs - lands
	GameState.data["trip"] = trip_data
	GameState.data["clock_minutes"] = float(lands)
	GameState.save_game()
	_was_short = is_time_short()
	started.emit()


# Move the clock on by `minutes` at once, e.g. for a journey across the
# city. Like the normal clock, it never goes past boarding time.
func pass_time(minutes: float) -> void:
	if not is_active():
		return
	GameState.data["clock_minutes"] = minf(now() + minutes, maxf(now(), _stop_at()))
	if is_time_short() and not _was_short:
		time_short.emit()
	_was_short = is_time_short()
	GameState.save_game()


# The time of day the clock waits at: boarding time, or earlier while a
# scene holds it (hold_minutes_left).
func _stop_at() -> float:
	var departs := float(GameState.data["trip"]["departs_at"])
	return departs - maxf(BOARDING_MINUTES, hold_minutes_left)


# Is the clock waiting at the hold (time to head back)?
func is_held() -> bool:
	return is_active() and hold_minutes_left > 0.0 and minutes_left() <= hold_minutes_left


# Forget the trip (used when replaying a chapter).
func reset() -> void:
	running = false
	hold_minutes_left = 0.0
	GameState.data["trip"] = {}
	GameState.data["clock_minutes"] = 460.0
	_was_short = false


func _ready() -> void:
	_was_short = is_time_short()


func _process(delta: float) -> void:
	if not running or not is_active():
		return
	# Move the clock on, but never past boarding time (or the hold).
	GameState.data["clock_minutes"] = minf(now() + delta * GAME_MINUTES_PER_SECOND, maxf(now(), _stop_at()))

	if is_time_short() and not _was_short:
		time_short.emit()
	_was_short = is_time_short()

	# Save now and then, so a closed app keeps (roughly) the right time.
	_save_timer += delta
	if _save_timer > 10.0:
		_save_timer = 0.0
		GameState.save_game()


# --- Formatting --------------------------------------------------------------

# "16:40" -> 1000 (minutes after midnight).
static func parse_time(text: String) -> int:
	var parts := text.split(":")
	if parts.size() != 2:
		return 0
	return int(parts[0]) * 60 + int(parts[1])


# 1000 -> "16:40". Works past midnight too (1500 -> "01:00").
static func format_time(minutes: float) -> String:
	var m := posmod(int(minutes), 24 * 60)
	return "%02d:%02d" % [m / 60, m % 60]


# 487 -> "8h 07m", 35 -> "35m".
static func format_duration(minutes: float) -> String:
	var m := maxi(0, int(minutes))
	if m < 60:
		return "%dm" % m
	return "%dh %02dm" % [m / 60, m % 60]
