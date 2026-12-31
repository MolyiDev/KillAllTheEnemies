-- The special melee weapons (TGun.Spell "Special") for the balance tools: each one's own rule (Core/MeleeRules), the file
-- the match runs, dealt on a tool's bodies. The player stands at the origin and faces the nearest body.
--   local Specials = require("./specials")(H)
--   local holder = Specials.New(gun, host)   host: Bodies() -> { body }, Land(damage: { [body]: number }), CritScale() -> number
--   holder.Cast(now, target, count), holder.Step(now, dt, target)
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

-- A rule is stepped this fine, as the match's frames are: a tool's own step is 0.05 s.
local SUB = 1 / 60
-- How fast the player is taken to walk (the Lawn Mower mows harder on the move): between standing and a run.
local WALK = 10

return function(H)
	local MeleeRules = H.require("ReplicatedStorage/GlobalShared/Core/MeleeRules")
	local MeleeCore = H.require("ReplicatedStorage/GlobalShared/Core/MeleeCore")
	local Specials = {}

	function Specials.Rule(gun)
		return assert(MeleeRules.Of(gun), `no rule for {gun.Name}`)
	end

	function Specials.New(gun, host)
		local rule = Specials.Rule(gun)
		local state = rule.New(gun)
		local told = 0
		local function look(body)
			return {
				Id = body,
				Feet = Vector3.new(body.x, 0, body.z),
				Chest = Vector3.new(body.x, body.aim.x, body.z),
				Radius = body.aim.z,
				Health = body.hp,
				MaxHealth = body.max,
				IsBoss = body.data.IsBoss == true,
			}
		end
		local field = { Now = 0, Dt = SUB, Feet = Vector3.zero, Way = Vector3.new(0, 0, -1), Speed = WALK }
		function field.Near(at, radius)
			local seen = {}
			for _, body in host.Bodies() do
				if body.hp <= 0 then continue end
				local dx, dz = body.x - at.X, body.z - at.Z
				local far = radius + body.aim.z
				if dx * dx + dz * dz <= far * far then seen[#seen + 1] = look(body) end
			end
			return seen
		end
		function field.Find(body)
			return if body.hp > 0 then look(body) else nil
		end
		function field.Deal(ids, damage, died)
			local blow = damage * host.CritScale()
			local taken, before = {}, {}
			for _, body in ids do
				if body.hp <= 0 then continue end
				before[#before + 1] = look(body)
				taken[body] = blow
			end
			if #before == 0 or damage <= 0 then return end
			host.Land(taken)
			for _, own in before do
				if own.Id.hp <= 0 and died then died[#died + 1] = own end
			end
		end
		function field.Push(body, way, studs)
			if body.hp <= 0 or body.data.IsBoss then return end
			body.x += way.X * studs / body.mass
			body.z += way.Z * studs / body.mass
		end
		function field.Hop() end
		function field.Tell(_, value)
			told = value
		end

		local holder = {}
		local function face(now, target)
			field.Now = now
			if target then field.Way = MeleeCore.Way(Vector3.zero, Vector3.new(target.x, 0, target.z), field.Way) end
		end
		function holder.Cast(now, target, count)
			face(now, target)
			local isAsked = rule.Asks ~= nil and rule.Asks(gun, told)
			rule.Cast(state, field, gun, {
				Count = count,
				Kind = rule.Pick(gun, count, isAsked),
				Aim = Vector3.new(target.x, target.aim.x, target.z),
				IsAsked = isAsked,
			})
		end
		function holder.Step(now, dt, target)
			local steps = math.max(math.round(dt / SUB), 1)
			for index = 1, steps do
				face(now - dt + dt * index / steps, target)
				rule.Step(state, field, gun)
			end
		end
		return holder
	end

	-- Its damage a second into one body of `aim` standing `distance` studs off (its edge at the weapon) for `seconds`.
	function Specials.BossDps(gun, data, aim, critFactor, seconds)
		local reach = Specials.Rule(gun).Reach(gun)
		local body = { x = 0, z = -math.min(aim.z + 3.5, reach), aim = aim, hp = 1e9, max = 1e9, mass = 1, data = data }
		local total = 0
		local holder = Specials.New(gun, {
			Bodies = function()
				return { body }
			end,
			Land = function(taken)
				total += taken[body] or 0
			end,
			CritScale = function()
				return critFactor
			end,
		})
		local rule = Specials.Rule(gun)
		local wait = math.max(gun.FireInterval, if rule.Wait then rule.Wait(gun) else 0)
		local count, nextAt = 0, 0
		local now = 0
		while now < seconds do
			now += SUB
			if now >= nextAt then
				count += 1
				nextAt += wait
				holder.Cast(now, body, count)
			end
			holder.Step(now, SUB, body)
		end
		return total / seconds
	end

	return Specials
end
