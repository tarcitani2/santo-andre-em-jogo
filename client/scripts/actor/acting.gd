class_name Acting
extends RefCounted
## How a character takes what happened. The occasion gives the feeling, which gives the picture;
## the temper gives the rhythm and the words. Only public events come here, so it never tells
## a secret.

enum Feeling { SHOCK, JOY, LOSS, SMUG, RAGE }

const SECONDS := 2.0


## One moment ready to be played.
class Scene:
	var character: int
	var feeling: Feeling
	var lines: Array[String]
	## Colour of the burst behind the words.
	var burst: Color


## How far the picture is from standing still, at one instant.
class Motion:
	var grow := 1.0
	var lean := 0.0
	var shift := Vector2.ZERO


const POSES: Dictionary[Feeling, StringName] = {
	Feeling.SHOCK: &"shock", Feeling.JOY: &"joy", Feeling.LOSS: &"loss", Feeling.SMUG: &"smug", Feeling.RAGE: &"rage",
}
const FEELINGS: Dictionary[StringName, Feeling] = {
	&"outbid": Feeling.SHOCK, &"covers": Feeling.SMUG, &"refuses": Feeling.SMUG, &"was_refused": Feeling.LOSS,
	&"buys": Feeling.JOY, &"sells": Feeling.SMUG, &"pays_rent": Feeling.LOSS, &"pays_tax": Feeling.RAGE, &"gets_rent": Feeling.JOY,
	&"in_debt": Feeling.SHOCK, &"rescued": Feeling.JOY, &"attacked": Feeling.RAGE, &"attacks": Feeling.SMUG,
	&"defends": Feeling.SMUG, &"jailed": Feeling.SHOCK, &"freed": Feeling.JOY, &"builds": Feeling.JOY,
	&"foreclosed": Feeling.RAGE, &"bankrupt": Feeling.LOSS, &"wins": Feeling.JOY,
}
const BURSTS: Dictionary[Feeling, Color] = {
	Feeling.SHOCK: Palette.STRIKE, Feeling.JOY: Palette.CLOCK, Feeling.LOSS: Palette.SLATE,
	Feeling.SMUG: Palette.STRIKE, Feeling.RAGE: Palette.DEBT,
}
## Seconds before the blow lands. The dreamy one takes a while to notice.
const DELAYS: Array[float] = [0.1, 0.16, 0.22, 0.5]
## Strength of the elastic overshoot.
const BOUNCE: Array[float] = [0.16, 0.13, 0.03, 0.1]


static func scene(occasion: StringName, person: Dictionary, language: int, salt: int) -> Scene:
	var result := Scene.new()
	result.character = person["character"]
	result.feeling = FEELINGS[occasion]
	result.burst = BURSTS[result.feeling]
	result.lines = Lines.pick(occasion, result.character, language, salt)
	return result


## Until the blow lands the person is still calm.
static func pose(temper: Cast.Temper, feeling: Feeling, time: float) -> StringName:
	return Cast.CALM if time < DELAYS[temper] else POSES[feeling]


static func motion(temper: Cast.Temper, feeling: Feeling, time: float) -> Motion:
	var result := Motion.new()
	var delay := DELAYS[temper]
	if time < delay:
		result.grow = 1.0 - 0.06 * sin(PI * 0.5 * time / delay)
		return result
	var since := time - delay
	result.grow = 1.0 + BOUNCE[temper] * cos(since * 24.0) * exp(-since * 7.0)
	if feeling == Feeling.RAGE or feeling == Feeling.SHOCK:
		result.shift = Vector2(sin(since * 71.0), cos(since * 57.0)) * 7.0 * exp(-since * 2.2)
	if temper == Cast.Temper.DRAMATIC:
		result.lean = 0.03 * sin(since * 5.0)
	elif feeling == Feeling.JOY:
		result.lean = 0.02 * sin(since * 9.0) * exp(-since)
	return result
