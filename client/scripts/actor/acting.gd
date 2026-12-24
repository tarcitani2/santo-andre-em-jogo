class_name Acting
extends RefCounted
## How a character takes what happened. The occasion gives the feeling, the temper gives the
## face, the rhythm and the words. Only public events come here, so it never tells a secret.

enum Feeling { SHOCK, JOY, LOSS, SMUG, RAGE }

const SECONDS := 2.0
const CALM := {}


## One moment ready to be played.
class Scene:
	var look: Appearance
	var color: Color
	var feeling: Feeling
	var lines: Array[String]
	## Colour of the burst behind the words.
	var burst: Color

	func face_at(time: float) -> Mood:
		return Acting.perform(look.temper(), feeling, time)


const FEELINGS: Dictionary[StringName, Feeling] = {
	&"outbid": Feeling.SHOCK, &"covers": Feeling.SMUG, &"refuses": Feeling.SMUG, &"was_refused": Feeling.LOSS,
	&"buys": Feeling.JOY, &"sells": Feeling.SMUG, &"pays_rent": Feeling.LOSS, &"gets_rent": Feeling.JOY,
	&"in_debt": Feeling.SHOCK, &"rescued": Feeling.JOY, &"attacked": Feeling.RAGE, &"attacks": Feeling.SMUG,
	&"defends": Feeling.SMUG, &"jailed": Feeling.SHOCK, &"freed": Feeling.JOY, &"builds": Feeling.JOY,
	&"foreclosed": Feeling.RAGE, &"bankrupt": Feeling.LOSS, &"wins": Feeling.JOY,
}
const BURSTS: Dictionary[Feeling, Color] = {
	Feeling.SHOCK: Palette.STRIKE, Feeling.JOY: Palette.SIGNED, Feeling.LOSS: Palette.TRANSIT,
	Feeling.SMUG: Palette.STRIKE, Feeling.RAGE: Palette.DEBT,
}

## Peak of each feeling, by temper: hot, dramatic, cynic, dreamy.
const PEAKS: Dictionary[Feeling, Array] = {
	Feeling.SHOCK: [
		{&"eyes": 1.7, &"pupils": 0.4, &"mouth": 1.0, &"brow": -0.2, &"tilt": -0.9, &"smile": -0.5, &"stretch": 0.35, &"steam": 1.0, &"shoulders": 0.8, &"paper": 1.0, &"paper_tilt": -0.35},
		{&"eyes": 2.2, &"pupils": 0.45, &"mouth": 1.15, &"brow": 0.8, &"tilt": 0.7, &"smile": -0.6, &"stretch": 0.6, &"tears": 1.0, &"lean": 0.16, &"paper": 1.0, &"paper_tilt": 0.3},
		{&"eyes": 0.75, &"pupils": 0.8, &"mouth": 0.0, &"brow": 0.7, &"tilt": 0.0, &"smile": 0.1, &"sweat": 1.0, &"wide": 1.25, &"gaze": Vector2(0.7, 0), &"paper": 1.0},
		{&"eyes": 2.0, &"spirals": 1.0, &"mouth": 0.45, &"wide": 0.7, &"brow": 0.6, &"tilt": 0.4, &"smile": -0.1, &"lean": -0.14, &"stretch": 0.2, &"paper": 1.0, &"paper_tilt": 0.5},
	],
	Feeling.JOY: [
		{&"eyes": 1.25, &"mouth": 1.1, &"brow": 0.2, &"tilt": -0.7, &"smile": 1.0, &"wide": 1.25, &"stretch": 0.3, &"shoulders": 0.6, &"paper": 1.0},
		{&"eyes": 1.6, &"pupils": 1.5, &"mouth": 1.0, &"brow": 0.8, &"tilt": 0.5, &"smile": 1.0, &"tears": 0.45, &"stretch": 0.45, &"blush": 1.0, &"paper": 1.0},
		{&"eyes": 0.5, &"mouth": 0.0, &"smile": 1.3, &"wide": 1.35, &"tilt": -0.3, &"brow": 0.3, &"lean": -0.12, &"paper": 1.0, &"paper_tilt": 0.12},
		{&"eyes": 0.05, &"mouth": 0.7, &"smile": 1.1, &"wide": 1.1, &"brow": 0.7, &"blush": 1.0, &"lean": 0.12, &"paper": 1.0},
	],
	Feeling.LOSS: [
		{&"eyes": 0.8, &"pupils": 0.6, &"mouth": 0.35, &"brow": -0.7, &"tilt": -1.1, &"smile": -1.0, &"wide": 1.2, &"steam": 0.8, &"shoulders": 0.9, &"paper": 1.0},
		{&"eyes": 1.5, &"pupils": 1.4, &"mouth": 0.9, &"brow": 0.4, &"tilt": 1.2, &"smile": -1.2, &"tears": 1.2, &"stretch": -0.2, &"lean": 0.2, &"paper": 1.0, &"paper_tilt": 0.4},
		{&"eyes": 0.45, &"mouth": 0.0, &"smile": 0.7, &"brow": 0.5, &"tilt": 0.2, &"sweat": 0.8, &"wide": 1.3, &"paper": 1.0},
		{&"eyes": 1.1, &"pupils": 0.5, &"mouth": 0.2, &"wide": 0.5, &"brow": 0.9, &"tilt": 0.6, &"smile": -0.3, &"gaze": Vector2(0, -0.6), &"lean": -0.1, &"paper": 1.0},
	],
	Feeling.SMUG: [
		{&"eyes": 1.05, &"mouth": 0.6, &"smile": 0.9, &"brow": -0.3, &"tilt": -1.0, &"wide": 1.3, &"stretch": 0.2, &"shoulders": 0.4, &"paper": 1.0, &"paper_tilt": -0.2},
		{&"eyes": 0.05, &"mouth": 0.8, &"smile": 1.0, &"brow": 0.9, &"wide": 1.1, &"lean": -0.2, &"stretch": 0.3, &"paper": 1.0},
		{&"eyes": 0.5, &"mouth": 0.0, &"smile": 1.4, &"brow": 0.4, &"tilt": -0.6, &"wide": 1.4, &"gaze": Vector2(-0.8, 0), &"lean": -0.08, &"paper": 1.0},
		{&"eyes": 1.2, &"pupils": 1.3, &"mouth": 0.3, &"smile": 0.9, &"wide": 0.8, &"brow": 0.6, &"tilt": 0.3, &"lean": 0.14, &"paper": 1.0},
	],
	Feeling.RAGE: [
		{&"eyes": 1.4, &"pupils": 0.35, &"mouth": 1.2, &"brow": -0.6, &"tilt": -1.4, &"smile": -0.9, &"wide": 1.35, &"steam": 1.3, &"shoulders": 1.0, &"stretch": 0.3, &"blush": 1.0, &"paper": 1.0, &"paper_tilt": -0.5},
		{&"eyes": 1.8, &"pupils": 0.5, &"mouth": 1.3, &"brow": 0.2, &"tilt": 1.0, &"smile": -1.1, &"tears": 0.8, &"steam": 0.5, &"stretch": 0.5, &"paper": 1.0},
		{&"eyes": 0.6, &"pupils": 0.6, &"mouth": 0.0, &"smile": 0.5, &"brow": -0.5, &"tilt": -1.0, &"sweat": 0.6, &"steam": 0.35, &"wide": 1.2, &"paper": 1.0},
		{&"eyes": 1.6, &"pupils": 0.4, &"mouth": 0.5, &"wide": 0.6, &"brow": 0.8, &"tilt": 0.8, &"smile": -0.6, &"lean": -0.2, &"paper": 1.0},
	],
}
## Seconds before the blow lands. The dreamy one takes a while to notice.
const DELAYS: Array[float] = [0.1, 0.16, 0.22, 0.62]
## Strength of the elastic overshoot.
const BOUNCE: Array[float] = [0.34, 0.26, 0.04, 0.2]


static func scene(occasion: StringName, person: Dictionary, language: int, salt: int) -> Scene:
	var result := Scene.new()
	result.look = person["look"]
	result.color = person["color"]
	result.feeling = FEELINGS[occasion]
	result.burst = BURSTS[result.feeling]
	result.lines = Lines.pick(occasion, result.look.temper(), language, salt)
	return result


## The face at one instant: crouch, blow, hold and slow recovery.
static func perform(temper: Appearance.Temper, feeling: Feeling, time: float) -> Mood:
	var calm := Mood.of({&"paper": 1.0})
	var peak := Mood.of(PEAKS[feeling][temper])
	var delay := DELAYS[temper]
	if time < delay:
		var crouch := Mood.of({&"stretch": -0.3, &"eyes": 0.75, &"smile": 0.5, &"paper": 1.0, &"gaze": Vector2(-0.8, 0.1)})
		# Nobody home: the dreamy one just blinks.
		if temper == Appearance.Temper.DREAMY:
			crouch = Mood.of({&"eyes": 0.05 if fposmod(time, 0.3) < 0.08 else 1.0, &"paper": 1.0, &"smile": 0.2})
		return calm.toward(crouch, sin(PI * 0.5 * time / delay))
	var since := time - delay
	if time > SECONDS - 0.45:
		return calm.toward(peak, clampf((SECONDS - time) / 0.45, 0.0, 1.0))
	var rise := 1.0 - exp(-since * (7.0 if temper == Appearance.Temper.CYNIC else 24.0))
	var wave := BOUNCE[temper] * sin(since * 26.0) * exp(-since * 5.5)
	var face := calm.toward(peak, rise + wave)
	if temper == Appearance.Temper.DRAMATIC:
		face.lean += 0.06 * sin(since * 7.0)
	if temper == Appearance.Temper.HOT:
		face.lean += 0.022 * sin(since * 60.0) * exp(-since * 1.6)
	return face


## The pose to keep when the person asked for less movement.
static func still(temper: Appearance.Temper, feeling: Feeling) -> Mood:
	return Mood.of(PEAKS[feeling][temper])
