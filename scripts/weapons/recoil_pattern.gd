class_name RecoilPattern
## C16 手感: a gun's spray pattern. The first rounds climb almost straight up, then the
## climb eases off and the gun starts to wander side to side, the way a long burst does in
## CS or Valorant. The pattern belongs to the build (its frame and parts make the seed),
## so the same gun always kicks the same way and a player can learn to pull against it;
## a new part is a new pattern. A little randomness on top keeps it from feeling robotic.
##
## step(build, n) -> Vector2(pitch multiplier, yaw in units of the gun's recoil_h).

## A pause this long (on top of the 0.08 s hold) starts a new spray.
const RESET := 0.32
## Rounds that climb at full kick before the climb eases.
const CLIMB := 7
const PLATEAU := 0.45
const NOISE := 0.18

## Its own dice, so sounds and debris never shift the game's seeded randomness.
static var _fx_rng := RandomNumberGenerator.new()
static var _seeds := {}


static func seed_of(build: Dictionary) -> int:
	var key := var_to_str([build.get("frame", ""), build.get("parts", {})])
	if not _seeds.has(key):
		_seeds[key] = absi(hash(key))
	return int(_seeds[key])


static func step(build: Dictionary, n: int) -> Vector2:
	var s := seed_of(build)
	var side := 1.0 if s % 2 == 0 else -1.0
	var phase := float(s % 628) / 100.0
	var rate := 0.42 + float((s / 7) % 30) / 100.0
	var i := maxi(n, 1)
	# Pitch: full climb, then a plateau (the gun "tops out").
	var pitch := 1.0 if i <= CLIMB else PLATEAU
	pitch *= 1.0 + _fx_rng.randf_range(-NOISE, NOISE) * 0.5
	# Yaw: a slight lean first, then a growing sway, the lean side set by the seed.
	var grow := clampf(float(i - 2) / 6.0, 0.0, 1.0)
	var yaw := side * 0.25 * (1.0 - grow) + sin(float(i) * rate + phase) * 1.2 * grow
	yaw += _fx_rng.randf_range(-NOISE, NOISE)
	return Vector2(pitch, yaw)


## The whole pattern for `count` rounds without the noise (for the bench preview): the
## cumulative offsets, in units of (kick, recoil_h).
static func preview(build: Dictionary, count: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var at := Vector2.ZERO
	var s := seed_of(build)
	var side := 1.0 if s % 2 == 0 else -1.0
	var phase := float(s % 628) / 100.0
	var rate := 0.42 + float((s / 7) % 30) / 100.0
	for i in range(1, count + 1):
		var grow := clampf(float(i - 2) / 6.0, 0.0, 1.0)
		at.y += 1.0 if i <= CLIMB else PLATEAU
		at.x += side * 0.25 * (1.0 - grow) + sin(float(i) * rate + phase) * 1.2 * grow
		out.append(at)
	return out
