class_name StickCurves
extends RefCounted
## Dead zones and response curves for analog sticks.
##
## In the game, Input.get_vector() applies the inner dead zone (the Input Map action dead
## zone) and shape() does the rest. radial() is the whole thing in one function, used by
## the tests and the input lab to check the two agree.


## Radial inner dead zone (no sticky axes), outer dead zone (reach full output a little
## before the rim), then a power curve: exponent 1 = linear, 2 = finer near the centre.
static func radial(raw: Vector2, inner: float, outer: float, exponent: float) -> Vector2:
	var m := raw.length()
	if m <= inner or m <= 0.0:
		return Vector2.ZERO
	var span := maxf(1.0 - outer - inner, 0.001)
	var t := clampf((m - inner) / span, 0.0, 1.0)
	return raw / m * pow(t, exponent)


## The rest of radial() for a vector that already went through Input.get_vector(), which
## removed the inner dead zone and stretched what's left back to 0-1.
static func shape(v: Vector2, inner: float, outer: float, exponent: float) -> Vector2:
	var m := v.length()
	if m <= 0.0:
		return Vector2.ZERO
	# Where raw length 1 - outer (full output) lands after get_vector's stretch.
	var full := maxf((1.0 - outer - inner) / maxf(1.0 - inner, 0.001), 0.001)
	return v / m * pow(clampf(m / full, 0.0, 1.0), exponent)
