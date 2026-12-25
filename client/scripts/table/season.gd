class_name Season
extends RefCounted
## Which party the calendar of this computer is in. Only looks: no rule depends on it.

enum Party { NONE, CHRISTMAS, NEW_YEAR }

## First day of each, as month * 100 + day. New Year crosses into January.
const CHRISTMAS_FROM := 1201
const NEW_YEAR_FROM := 1227
const NEW_YEAR_TO := 106

## The developer mode may show another time of the year. Below zero the calendar decides.
static var forced := -1


static func now() -> Party:
	if forced >= 0:
		return forced as Party
	var today := Time.get_date_dict_from_system()
	return on(today["month"], today["day"])


static func on(month: int, day: int) -> Party:
	var date := month * 100 + day
	if date >= NEW_YEAR_FROM or date <= NEW_YEAR_TO:
		return Party.NEW_YEAR
	return Party.CHRISTMAS if date >= CHRISTMAS_FROM else Party.NONE
