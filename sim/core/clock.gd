class_name Clock extends RefCounted
## Game time in minutes since the first midnight.

var t: float


func _init() -> void:
	t = float(Data.dict("time").start_hour) * 60.0


func day() -> int:
	return int(t / per_day())


func minute_of_day() -> float:
	return fmod(t, per_day())


func hour() -> float:
	return minute_of_day() / 60.0


func year() -> float:
	return t / (per_day() * float(Data.dict("time").days_per_year))


## Works across midnight: between(22, 6) is true at 23:00 and at 03:00.
func between(from_hour: float, to_hour: float) -> bool:
	var h: float = hour()
	return (h >= from_hour and h < to_hour) if from_hour <= to_hour else (h >= from_hour or h < to_hour)


static func per_day() -> float:
	return float(Data.dict("time").minutes_per_day)
