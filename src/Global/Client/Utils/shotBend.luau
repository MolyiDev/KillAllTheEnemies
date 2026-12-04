-- The way a shot drawn from `from` to `to` leaves the gun while the gun still swings onto the aim (WeaponController's
-- pose): the straight way turned by how far the gun's aim (`posed`) lags the shot's (`aimed`), seen from `from`, and
-- never more than `maxBend` radians off it. Nil while the two agree: the shot is straight. Unit vectors out.
return function(from: Vector3, aimed: Vector3, posed: Vector3, to: Vector3, maxBend: number): Vector3?
	local chord, toAimed, toPosed = to - from, aimed - from, posed - from
	if chord.Magnitude < 1e-3 or toAimed.Magnitude < 1e-3 or toPosed.Magnitude < 1e-3 then return nil end
	-- The lag as a turn about `axis` (Rodrigues), applied to the straight way; under a twentieth of a degree is none.
	local a, p = toAimed.Unit, toPosed.Unit
	local axis = a:Cross(p)
	local sine = axis.Magnitude
	if sine < 1e-3 then return nil end
	local straight = chord.Unit
	local k = axis / sine
	local cosine = a:Dot(p)
	local leave = straight * cosine + k:Cross(straight) * sine + k * k:Dot(straight) * (1 - cosine)

	local along = leave:Dot(straight)
	if along >= math.cos(maxBend) then return leave end
	local across = leave - straight * along
	if across.Magnitude < 1e-6 then return nil end
	return straight * math.cos(maxBend) + across.Unit * math.sin(maxBend)
end
