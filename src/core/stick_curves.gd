class_name StickCurves
extends RefCounted
## Dead zones and response curves for analog sticks.


## Radial inner dead zone (no sticky axes), outer dead zone (reach full output a little
## before the rim), then a power curve: exponent 1 = linear, 2 = finer near the centre.
static func radial(raw: Vector2, inner: float, outer: float, exponent: float) -> Vector2:
	var m := raw.length()
	if m <= inner or m <= 0.0:
		return Vector2.ZERO
	var span := maxf(1.0 - outer - inner, 0.001)
	var t := clampf((m - inner) / span, 0.0, 1.0)
	return raw / m * pow(t, exponent)


## Same for one axis (keeps the sign).
static func axis(raw: float, inner: float, outer: float, exponent: float) -> float:
	var m := absf(raw)
	if m <= inner:
		return 0.0
	var span := maxf(1.0 - outer - inner, 0.001)
	return signf(raw) * pow(clampf((m - inner) / span, 0.0, 1.0), exponent)
