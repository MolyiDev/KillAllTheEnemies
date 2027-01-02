-- What each giant's order of events has to be (giant.luau "<Boss Name>" check), by TEnemyBoss.Giant. `rig` is giant.luau's own
-- table: Fight(seed, players, dps, seconds, onStep) plays one with a hand on every step.
local Checks: { [string]: (rig: any) -> () } = {}

-- What is seen of a console's move that is no clip of his body's.
local SEEN = table.freeze({
	Hunt = "HuntFist",
	SendL = "HuntFist",
	SendR = "HuntFist",
	HurtL = "HuntFist",
	HurtR = "HuntFist",
	Ray = "CoreRay",
	-- With some standing already he throws only what is missing.
	Prisms4 = "Prisms",
	Prisms5 = "Prisms",
}) :: { [string]: string }

-- No move of the server's: what a client plays in place of the clip it was told (GiantClips, GiantMolten's HURLS).
local DRAWN = table.freeze({
	DrinkOut = true,
	DeathHigh = true,
	DeathLow = true,
	Prisms1 = true,
	Prisms2 = true,
	LockUp = true,
	Backfire = true,
	BackfireL = true,
	BackfireR = true,
}) :: { [string]: true }

-- What each giant does in a fight, and the clips it is seen by (giant.luau's Tally.Used).
local HANDS = { Hunt = { "HuntFist" }, Cage = { "Cage" }, Clap = { "Clap" }, Rip = { "Rip" }, Slab = { "RipDrop" } }
local MOVES: { [string]: { [string]: { string } } } = {
	Crystal = {
		Slam = { "Slam", "SlamL", "SlamR" },
		Sweep = { "Sweep", "SweepIn" },
		Spear = { "Spear", "SpearL", "SpearR" },
		Dive = { "Under" },
		Drink = { "Drink" },
	},
	Molten = {
		Hammer = { "Hammer", "HammerL", "HammerR" },
		Ray = { "Ray", "RayL", "RayR" },
		Prisms = { "Prisms", "Prisms4", "Prisms5" },
		Meltdown = { "Meltdown" },
		["Ring 1"] = { "ring 1" },
		["Ring 2"] = { "ring 2" },
		["Ring 3"] = { "ring 3" },
		Lighthouse = { "Lighthouse", "LighthouseL", "LighthouseR" },
		Overload = { "Overload" },
	},
	Shattered = table.clone(HANDS) :: any,
	Core = table.clone(HANDS) :: any,
}
MOVES.Shattered.Collapse, MOVES.Shattered.Lock = { "Collapse" }, { "Lock" }
MOVES.Core.Collapse, MOVES.Core.Ray = { "CoreCollapse" }, { "CoreRay" }

-- Everything any giant has to stand: nothing of his is left when he goes, whenever he goes; nobody up; all far away.
local function common(rig: any)
	local check = rig.Check
	print("he goes in the middle of anything")
	local isClean = true
	for i = 1, 24 do
		local ends = 2 + i * 3.1
		rig.Fight(100 + i, 2, if i % 2 == 0 then 3000 else 0, ends)
		rig.Clear()
		-- What was put off runs a step later, with nobody there.
		rig.Fight(1, 1, 0, 0.1)
		rig.Clear()
		isClean = isClean and rig.Walls() == 0
	end
	check(isClean, "no wall of his is left")

	print("everybody falls, and one stands up again")
	local movesAt = 0
	rig.Fight(3, 2, 0, 60, function(now: number)
		for _, player in rig.Players do
			local isUp = now < 20 or now > 35
			if isUp and not rig.World:has(player.Entity, rig.Tags.Alive) then
				rig.World:add(player.Entity, rig.Tags.Alive)
			end
			if not isUp and rig.World:has(player.Entity, rig.Tags.Alive) then
				rig.World:remove(player.Entity, rig.Tags.Alive)
			end
		end
		if now < 30 then movesAt = #rig.Moves end
		return nil
	end)
	check(#rig.Moves > movesAt, "he goes on once somebody stands again")
	rig.Clear()

	print("one leaves, one comes late")
	local lateAt = 0
	local toldLate: { number } = {}
	rig.Told.MoveOne = function(_, _, move: number)
		table.insert(toldLate, move)
	end
	rig.Fight(5, 2, 0, 80, function(now: number, boss: any)
		if now > 20 and #rig.Players == 2 and lateAt == 0 then
			local gone = table.remove(rig.Players, 1)
			rig.World:delete(gone.Entity)
		end
		if now > 30 and lateAt == 0 then
			lateAt = now
			table.insert(rig.Players, rig.NewPlayer(9, 0, 40))
		end
		-- Shown to somebody new at every step of the fight: nothing of it may break.
		if now > 30 then rig.EnemiesService.OnShownLate:Fire({ Name = "Late" }, boss) end
		return nil
	end)
	check(#toldLate > 0, `who comes late is told what lies ({#toldLate} words)`)
	rig.Told.MoveOne = nil
	rig.Clear()

	print("behind rock from everywhere")
	rig.Told.IsBlind = true
	rig.Fight(7, 2, 0, 60)
	rig.Told.IsBlind = false
	check(#rig.Moves > 5, `he goes on ({#rig.Moves} moves)`)
	rig.Clear()

	print("lava on a floor 14 wide")
	-- (On platforms it is Escape's to say, not Ways'.)
	if not rig.IsOnPlatforms then
		local ArenaCore = rig.H.require("ReplicatedStorage/Shared/Core/ArenaCore")
		local Lava = rig.H.require("ServerScriptService/Server/Utils/coreGiant/Lava")
		local kept = ArenaCore.Nav
		local floors = {}
		for i = 1, 4900 do
			local out = vector.magnitude(vector.create(((i - 1) % 70 - 34.5) * 2, 0, ((i - 1) // 70 - 34.5) * 2))
			floors[i] = if out >= 13 and out <= 27 then { 0 } else {}
		end
		ArenaCore.Nav = ArenaCore.Build(70, 70, 2, -69, -69, floors)
		rig.H.require("ServerScriptService/Server/Services/NavService").Reset()
		local lava = Lava.New(9)
		local lent = { FireMove = function() end }
		local body = {
			Giant = { Root = vector.zero, Watch = { List = { { Entity = 1, Feet = vector.create(0, 0, 21) } } } },
		}
		local function strip(degrees: number)
			local yaw = math.rad(degrees)
			local way = vector.create(math.sin(yaw), 0, math.cos(yaw))
			Lava.Lie(lent :: any, body :: any, lava, way * 15, way * 30, 5, 5)
		end
		strip(35)
		check(#lava.Patches == 1, "one strip across it lies")
		strip(-35)
		check(#lava.Patches == 1, "a second on their other side takes the first away")
		strip(-60)
		check(#lava.Patches == 2, "one beyond it lies too")
		ArenaCore.Nav = kept
		rig.H.require("ServerScriptService/Server/Services/NavService").Reset()
	end

	if rig.IsOnPlatforms then
		print("one keeps dry off the platforms, on something the lava leaves")
		local spot: vector? = nil
		for degrees = 0, 350, 10 do
			local yaw = math.rad(degrees)
			local at = vector.create(math.sin(yaw), 0, math.cos(yaw)) * 34
			if not spot and rig.Ground.DryFor(at.x, at.z) == 0 then spot = at end
		end
		local seconds, struck = 0, 0
		local laid, was = { 0, 0 }, { 0, 0 }
		rig.Ground.OutFor = function(entity: any): number
			return if rig.Players[1] and rig.Players[1].Entity == entity then seconds else 0
		end
		rig.Fight(13, 2, 0, 90, function(now: number)
			seconds = now
			local out = rig.Players[1]
			if spot then out.Feet = vector.create(spot.x, out.Feet.y, spot.z) end
			out.Health = 100
			out.IsStill = true
			local giant = rig.Told.Giant
			for index, player in rig.Players do
				local watched = if giant then giant.Watch.By[player.Entity] else nil
				if not watched or watched.LaidAt <= was[index] then continue end
				if was[index] > 0 then
					laid[index] += 1
				end
				was[index] = watched.LaidAt
				if index == 1 and watched.LandedAt == watched.LaidAt then
					struck += 1
				end
			end
			return nil
		end)
		rig.Ground.OutFor = nil
		check(struck >= 15, `he strikes who stands there: {struck} times in 90 s`)
		-- (The first two find both with most of what they do.)
		check(laid[1] >= laid[2] * 0.8, `and leaves them for nobody: {laid[1]} blows at them, {laid[2]} at the other`)
		rig.Clear()
	end

	-- A move with no place to go is left out without a word: whatever he has, he does, on this floor, with nobody asking for it.
	print("every move of his is done in his fights, one, two and four of them against him")
	local moves = MOVES[rig.Data.Boss.Giant]
	local fights, sums = 0, {} :: { [string]: number }
	for _, count in { 1, 2, 4 } do
		for i = 1, 3 do
			rig.Fight(300 + count * 10 + i, count, rig.Dps, 600)
			fights += 1
			for name, clips in moves do
				for _, clip in clips do
					sums[name] = (sums[name] or 0) + (rig.Tally().Used[clip] or 0)
				end
			end
			rig.Clear()
		end
	end
	for name in moves do
		local isLeftOut = name == "Cage" and rig.IsOnPlatforms and rig.IsCageless
		local each = string.format("%.1f a fight", (sums[name] or 0) / fights)
		if isLeftOut then
			check((sums[name] or 0) == 0, `{name}: none on this map, on purpose`)
		else
			check((sums[name] or 0) > 0, `{name}: {each}`)
		end
	end

	print("each move by the console")
	for _, attack in rig.Data.Attacks do
		local name = attack.AnimationName
		-- (Clips a client chooses by itself are in the list for their animations alone.)
		if DRAWN[name] or string.find(name, "^CoreDrop%d+$") then continue end
		local before = 0
		local isDone = false
		rig.Fight(11, 2, 0, 40, function(now: number)
			if now > 3 and before == 0 then
				before = 1
				rig.BossService.ForceNext(name)
			end
			isDone = isDone or before == 1 and (rig.Tally().Used[name] or rig.Tally().Used[SEEN[name]] or 0) > 0
			return isDone and now > 12
		end)
		-- On platforms no light comes that somebody has no shade from: asked for with no prism standing it never does.
		local isRefused = rig.IsOnPlatforms and string.find(name, "Lighthouse") ~= nil
		check(isDone or isRefused, `bossmove {name}`)
		rig.Clear()
	end
end

function Checks.Crystal(rig: any)
	local check, GiantCore, EBossMoves, Components, EnemyWorld =
		rig.Check, rig.GiantCore, rig.EBossMoves, rig.Components, rig.EnemyWorld
	local Drink = GiantCore.Crystal.Drink

	print("a Drink broken at each quarter")
	local log: { any } = {}
	local shares: { [number]: number } = {}
	rig.Heard.OnMove = function(now: number, move: number, index: number, _, _, value: number, tempo: number)
		table.insert(log, {
			At = now,
			Move = move,
			Index = index,
			Value = value,
			Tempo = tempo,
			Clip = rig.Data.Attacks[index] and rig.Data.Attacks[index].AnimationName,
		})
	end
	local lowest, bareScale = 1, 0
	local isDrinking, line, isLetGo = false, 0, false
	local onMove = rig.Heard.OnMove
	rig.Heard.OnMove = function(now: number, move: number, ...)
		onMove(now, move, ...)
		isLetGo = isLetGo or move == EBossMoves.BreakOff
	end
	local one = rig.Fight(21, 2, 6000, 600, function(_, boss: any)
		local share = EnemyWorld:get(boss, Components.CurrentHealth) / EnemyWorld:get(boss, Components.MaxHealth)
		local last = log[#log]
		if last and last.Clip == "DrinkIn" and not isDrinking then
			isDrinking, isLetGo = true, false
			line += 1
			shares[line] = share
		elseif isLetGo then
			isDrinking = false
		end
		if isDrinking then lowest = math.min(lowest, share - (0.75 - 0.25 * (line - 1)) * 0.999) end
		bareScale = math.max(bareScale, EnemyWorld:get(boss, Components.HitShare) or 0)
		return nil
	end)
	local counts: { [string]: number } = {}
	for _, told in log do
		local name = told.Clip or tostring(told.Move)
		if told.Move ~= EBossMoves.Attack then name = "move" .. told.Move end
		counts[name] = (counts[name] or 0) + 1
	end
	check(not EnemyWorld:contains(one.Boss), "he falls")
	check(counts.DrinkIn == 3, `three Drinks ({counts.DrinkIn})`)
	check(counts.Stagger == 3, `three falls ({counts.Stagger})`)
	check(counts["move" .. EBossMoves.HandOff] == 6, "both hands told off each time")
	check(lowest > -1e-6, "no blow takes him past the line he drinks at")
	check(bareScale == GiantCore.HEART_SCALE, "his bare Heart doubles what hits him")
	local fellAt = -100
	local isClean = true
	for _, told in log do
		if told.Move ~= EBossMoves.Attack and told.Move ~= EBossMoves.Turn then continue end
		if told.At - fellAt < GiantCore.Crystal.Stagger.Length - 0.02 then isClean = false end
		if told.Clip == "Stagger" then fellAt = told.At end
	end
	check(isClean, "nothing begins over his fall")
	rig.Clear()

	print("a Drink nobody breaks")
	table.clear(log)
	local handsLeft = 0
	rig.Fight(23, 1, 0, 120, function(now: number, boss: any)
		if now > 3 and now < 3.05 then
			EnemyWorld:set(boss, Components.CurrentHealth, EnemyWorld:get(boss, Components.MaxHealth) * 0.7)
		end
		handsLeft = 0
		for _, _, data in rig.Parts do
			if data.IsProp then
				handsLeft += 1
			end
		end
		return nil
	end)
	local rises, falls, under = nil, nil, nil
	for _, told in log do
		if told.Move == EBossMoves.PoolRises then rises = rises or told.At end
		if told.Move == EBossMoves.PoolFalls then falls = falls or told.At end
		if rises and told.Clip == "Under" and told.At > rises then under = under or told.At end
	end
	check(rises ~= nil and falls ~= nil, "his pool rises and falls")
	if rises and falls and under then
		check(
			math.abs(falls - rises - Drink.Seconds - Drink.Stays) < 0.2,
			string.format("it lies %.1f s", falls - rises)
		)
		check(under - rises > Drink.Seconds and under - rises < Drink.Seconds + 1, "he dives as he gives up")
	end
	check(handsLeft == 0, "no hand is left standing")
	rig.Heard.OnMove = nil
	rig.Clear()

	common(rig)
end

function Checks.Molten(rig: any)
	local check, GiantCore, EBossMoves, Components, EnemyWorld =
		rig.Check, rig.GiantCore, rig.EBossMoves, rig.Components, rig.EnemyWorld
	local Molten = GiantCore.Molten

	local function standing(): number
		local count = 0
		for _, _, data in rig.Parts do
			if data.Name == "Prism" then
				count += 1
			end
		end
		return count
	end
	local function atShare(boss: any, share: number)
		EnemyWorld:set(boss, Components.CurrentHealth, EnemyWorld:get(boss, Components.MaxHealth) * share)
	end

	print("an Overload at each quarter, ended by its weak prism")
	local counts: { [string]: number } = {}
	local most, lowest, line, isHeld = 0, 1, 0, false
	rig.Heard.OnMove = function(_, move: number, index: number)
		local attack = rig.Data.Attacks[index]
		local name = if move == EBossMoves.Attack and attack then attack.AnimationName else "move" .. move
		counts[name] = (counts[name] or 0) + 1
		if name == "OverloadIn" then
			line += 1
			isHeld = true
		elseif name == "Stagger" or name == "Release" then
			isHeld = false
		end
	end
	local one = rig.Fight(31, 3, 6000, 700, function(_, boss: any)
		most = math.max(most, standing())
		local share = EnemyWorld:get(boss, Components.CurrentHealth) / EnemyWorld:get(boss, Components.MaxHealth)
		if isHeld then lowest = math.min(lowest, share - (1 - 0.25 * line) * 0.999) end
		return nil
	end)
	check(not EnemyWorld:contains(one.Boss), "he falls")
	check(counts.OverloadIn == 3, `three Overloads ({counts.OverloadIn})`)
	check((counts.Stagger or 0) >= 1, `the light turned back on him {counts.Stagger} times`)
	check(lowest > -1e-6, "no blow takes him past the line he is held at")
	check(most <= Molten.Prism.Most and most >= 5, `{most} prisms at most`)
	rig.Clear()
	rig.Fight(1, 1, 0, 0.1)
	rig.Clear()
	check(standing() == 0 and rig.Walls() == 0, "his prisms go with him")

	print("an Overload nobody ends")
	table.clear(counts)
	line = 0
	local wasReleased, litAfter = false, 0
	rig.Fight(33, 1, 0, 90, function(now: number, boss: any)
		if now > 6 and now < 6.05 then atShare(boss, 0.7) end
		for _, _, data in rig.Parts do
			if data.Name ~= "Prism" then continue end
		end
		if (counts.Release or 0) > 0 then wasReleased = true end
		for body, _, data in rig.Parts do
			if data.Name == "Prism" and wasReleased and EnemyWorld:get(body, Components.HitShare) then
				litAfter += 1
			end
		end
		return (counts.LighthouseL or 0) + (counts.LighthouseR or 0) > 0 and wasReleased
	end)
	check(wasReleased, "he lets it go")
	check((counts.LighthouseL or 0) + (counts.LighthouseR or 0) > 0, "and the Lighthouse comes straight after")
	rig.Clear()

	print("under the light, and in it")
	-- One 17 out, then one in the open with no prism standing: only the second is struck by a whole round, once.
	table.clear(counts)
	rig.Fight(35, 1, 0, 60, function(now: number)
		if now > 0.1 and now < 0.14 then rig.BossService.ForceNext("LighthouseL") end
		rig.Players[1].Feet = vector.create(0, 0, 17)
		rig.Players[1].Velocity = vector.zero
		return (counts.LighthouseL or 0) > 0 and now > 20
	end)
	check((rig.Tally().Hits.LighthouseL or 0) == 0, "17 out his light passes over")
	rig.Clear()
	table.clear(counts)
	local begunAt = math.huge
	rig.Fight(35, 1, 0, 60, function(now: number)
		if (counts.LighthouseL or 0) > 0 then begunAt = math.min(begunAt, now) end
		if now > 0.1 and now < 0.14 then rig.BossService.ForceNext("LighthouseL") end
		rig.Players[1].Feet = vector.create(0, 0, 60)
		rig.Players[1].Velocity = vector.zero
		for body, _, data in rig.Parts do
			if data.Name == "Prism" then rig.Hurt(nil, body, 1e9) end
		end
		return now > begunAt + 11.5
	end)
	-- (On platforms it does not come at all with no shade to be had.)
	local struck = rig.Tally().Hits.LighthouseL or 0
	check(struck == (if rig.IsOnPlatforms then 0 else 1), `in the open it strikes once, on platforms never ({struck})`)
	rig.Heard.OnMove = nil
	rig.Clear()

	common(rig)
end

-- Shared by the Shattered Giant and The Core: whose hands are what is asked about.
local function hands(rig: any)
	local check, GiantCore, EBossMoves, Components, EnemyWorld =
		rig.Check, rig.GiantCore, rig.EBossMoves, rig.Components, rig.EnemyWorld
	local isCore = rig.Data.Boss.Giant == "Core"
	local bareClip = if isCore then "CoreBare" else "Bare"

	local counts: { [string]: number } = {}
	rig.Heard.OnMove = function(_, move: number, index: number)
		local name = "move" .. move
		if move == EBossMoves.Attack then
			name = rig.Data.Attacks[index].AnimationName
		elseif move == EBossMoves.HandClip then
			name = GiantCore.HandClips[index % GiantCore.HAND_RIGHT_CLIP]
				.. if index > GiantCore.HAND_RIGHT_CLIP then "R" else "L"
		end
		counts[name] = (counts[name] or 0) + 1
	end
	local function handsUp(): { any }
		local list = {}
		for entity, _, data in rig.Parts do
			if data.Name == "Giant's Hand" then table.insert(list, entity) end
		end
		return list
	end
	-- It may be broken now (it has struck, and he has made his moves).
	local function isFree(entity: any): boolean
		return not EnemyWorld:has(entity, Components.HealthStop)
	end
	local function healthOf(entity: any): number
		return EnemyWorld:get(entity, Components.CurrentHealth) or 0
	end

	print("a hand broken alone")
	local isGone, mendedShare, brokenAt, mendedAt = false, 1, 0, 0
	local handHit, bossHit, isHolding = 0, 0, true
	rig.Fight(41, 1, 0, 40, function(now: number, boss: any)
		local up = handsUp()
		if now > 0.5 and brokenAt == 0 and #up == 2 and not isFree(up[1]) then
			rig.Hurt(nil, up[1], 1e9)
			isHolding = isHolding and EnemyWorld:contains(up[1])
			if isHolding then
				EnemyWorld:set(up[1], Components.CurrentHealth, EnemyWorld:get(up[1], Components.MaxHealth))
			end
			EnemyWorld:set(boss, Components.CurrentHealth, EnemyWorld:get(boss, Components.MaxHealth))
		elseif now > 3 and brokenAt == 0 and #up == 2 then
			local before = healthOf(boss)
			local health = healthOf(up[1])
			handHit = health
			rig.Hurt(nil, up[1], 1e9)
			bossHit = before - healthOf(boss)
			brokenAt = now
			return nil
		end
		if brokenAt > 0 and #handsUp() == 1 then isGone = true end
		if isGone and mendedAt == 0 and #up == 2 then
			mendedAt = now
			for _, entity in up do
				local share = healthOf(entity) / EnemyWorld:get(entity, Components.MaxHealth)
				-- (The other's may have struck itself: his own blow.)
				mendedShare = math.min(mendedShare, share)
			end
		end
		return mendedAt > 0
	end)
	check(isHolding, "it holds until it has struck")
	check(isGone, "it is gone")
	check(math.abs(handHit - bossHit) < 1, "what hit it counted on him too")
	check(
		math.abs(mendedAt - brokenAt - 13.2) < 0.5,
		string.format("it stands again after %.1f s", mendedAt - brokenAt)
	)
	check(math.abs(mendedShare - 0.6) < 0.01, `with {math.round(mendedShare * 100)}% of its health`)
	check((counts[bareClip] or 0) == 0, "he does not fall for one")
	rig.Clear()

	print("both broken")
	table.clear(counts)
	local bareFor, isMarked, fellAt, isBack = 0, false, 0, false
	rig.Fight(43, 2, 0, 90, function(now: number, boss: any)
		if now > 6 and fellAt == 0 then
			counts.HandMendL, counts.HandMendR = nil, nil
			for _, entity in handsUp() do
				if isFree(entity) then rig.Hurt(nil, entity, 1e9) end
			end
			if (counts[bareClip] or 0) > 0 then fellAt = now end
		end
		if fellAt > 0 and EnemyWorld:get(boss, Components.HitShare) and #handsUp() > 0 then isBack = true end
		if EnemyWorld:get(boss, Components.HitShare) then
			bareFor += 1 / 30
		end
		if fellAt > 0 and now > fellAt + 0.1 and now < fellAt + 4.6 then
			for name, count in counts do
				if string.find(name, "Fist") or string.find(name, "ClapL") then isMarked = isMarked or count > 100 end
			end
		end
		return fellAt > 0 and now > fellAt + 7
	end)
	check(counts[bareClip] == 1, `he falls once ({counts[bareClip]})`)
	check(math.abs(bareFor - 4) < 0.1, string.format("his core is bare %.1f s", bareFor))
	check((counts.HandMendL or 0) == 1 and (counts.HandMendR or 0) == 1, "both hands mend")
	check(isBack, "one of them is back while his core is bare")
	local full = 0
	for _, entity in handsUp() do
		if healthOf(entity) >= EnemyWorld:get(entity, Components.MaxHealth) * 0.79 then
			full += 1
		end
	end
	check(full == 2, "with all their health")
	rig.Clear()

	print("a Cage opened by a finger")
	table.clear(counts)
	-- (The least that stood after: by twelve seconds he may be at another.)
	local fingers, isOpened, leftOver, wallsLeft = 0, false, math.huge, math.huge
	rig.Fight(45, 1, 0, 40, function(now: number)
		if now > 1.1 and now < 1.15 then rig.BossService.ForceNext("Cage") end
		local standing = {}
		for entity, _, data in rig.Parts do
			if data.Name == "Giant's Finger" then table.insert(standing, entity) end
		end
		if #standing > fingers then fingers = #standing end
		if #standing == 5 and not isOpened then
			isOpened = true
			rig.Hurt(nil, standing[1], 1e9)
			return nil
		end
		if isOpened then
			leftOver, wallsLeft = math.min(leftOver, #standing), math.min(wallsLeft, rig.Walls())
			return now > 12
		end
		return nil
	end)
	check(fingers == 5, `{fingers} fingers`)
	check((counts.CageBreakL or 0) + (counts.CageBreakR or 0) >= 1, "the hand lets go")
	-- (On platforms his other hand is at somebody too, and a hit is counted as the latest clip's.)
	check(rig.IsOnPlatforms or (rig.Tally().Hits.Cage or 0) == 0, "and does not close")
	check(leftOver == 0 and wallsLeft == 1, "none of it is left")
	rig.Clear()

	print("slabs over him take what is meant for him")
	table.clear(counts)
	local least, slabsLost, first = math.huge, 0, 0
	rig.Fight(47, 1, 0, 40, function(now: number, boss: any)
		if now > 1.1 and now < 1.15 then rig.BossService.ForceNext("Rip") end
		if (counts.RipHoldL or 0) + (counts.RipHoldR or 0) > 0 and slabsLost == 0 then
			first = if first == 0 then healthOf(boss) else first
			rig.Hurt(nil, boss, EnemyWorld:get(boss, Components.MaxHealth) * 0.002)
			slabsLost = counts["move" .. EBossMoves.SlabGone] or 0
		else
			if first > 0 then least = math.min(least, healthOf(boss)) end
		end
		return slabsLost > 0 and now > 14
	end)
	check(slabsLost > 0, "one breaks under it")
	check(first > 0 and first - least < 1, "and he lost nothing by it")
	rig.Clear()
	rig.Heard.OnMove = nil
end

function Checks.Shattered(rig: any)
	local check, EBossMoves, Components, EnemyWorld = rig.Check, rig.EBossMoves, rig.Components, rig.EnemyWorld
	hands(rig)

	print("a Lock at each quarter")
	local counts: { [string]: number } = {}
	rig.Heard.OnMove = function(_, move: number, index: number)
		local name = if move == EBossMoves.Attack then rig.Data.Attacks[index].AnimationName else "move" .. move
		counts[name] = (counts[name] or 0) + 1
	end
	local one = rig.Fight(51, 3, 8500, 700)
	check(not EnemyWorld:contains(one.Boss), "he falls")
	check(counts.Lock == 3, `three Locks ({counts.Lock})`)
	rig.Clear()

	print("a Lock nobody breaks")
	table.clear(counts)
	local lockedAt, struck, health = 0, 0, 1
	rig.Fight(53, 2, 0, 90, function(now: number, boss: any)
		-- (Slabs over him give back what is taken: until he answers.)
		if now > 3 and lockedAt == 0 and (counts.Lock or 0) == 0 then
			EnemyWorld:set(boss, Components.CurrentHealth, EnemyWorld:get(boss, Components.MaxHealth) * 0.7)
		end
		if (counts.Lock or 0) > 0 and lockedAt == 0 then lockedAt = now end
		if lockedAt > 0 and now < lockedAt + 9 then
			rig.Hurt(nil, boss, 1e9)
			health = EnemyWorld:get(boss, Components.CurrentHealth) / EnemyWorld:get(boss, Components.MaxHealth)
		end
		if lockedAt > 0 and now < lockedAt + 9.3 then
			-- One in a gap's way out (past 60), one in the ring.
			rig.Players[1].Feet = vector.create(0, 0, 64)
			rig.Players[2].Feet = vector.create(30, 0, 0)
			rig.Told.Pull = nil
		end
		struck = rig.Tally().Hits.Lock or 0
		return lockedAt > 0 and now > lockedAt + 14
	end)
	check(health > 0.69, "he loses nothing in it")
	check(counts["move" .. EBossMoves.GapRing] == 1, "its gaps are told")
	check(struck <= 1, `past 60 it reaches nobody ({struck} struck)`)
	check((counts.Bare or 0) == 0, "and he does not fall")
	rig.Heard.OnMove = nil
	rig.Clear()

	common(rig)
end

function Checks.Core(rig: any)
	local check, GiantCore, EBossMoves = rig.Check, rig.GiantCore, rig.EBossMoves
	hands(rig)

	print("his light, and its prism broken")
	local counts: { [string]: number } = {}
	rig.Heard.OnMove = function(_, move: number, index: number)
		local name = "move" .. move
		if move == EBossMoves.HandClip then name = GiantCore.HandClips[index % GiantCore.HAND_RIGHT_CLIP] end
		counts[name] = (counts[name] or 0) + 1
	end
	local isBroken, handsLeft = false, 2
	rig.Fight(61, 2, 0, 40, function(now: number)
		if now > 1.1 and now < 1.15 then rig.BossService.ForceNext("CoreRay") end
		local prism, up = nil, 0
		for entity, _, data in rig.Parts do
			if data.Name == "Prism" then prism = entity end
			if data.Name == "Giant's Hand" then
				up += 1
			end
		end
		if prism and not isBroken and (counts["move" .. EBossMoves.LightRound] or 0) > 0 then
			isBroken = true
			rig.Hurt(nil, prism, 1e9)
			return nil
		end
		if isBroken then
			handsLeft = up
			return true
		end
		return nil
	end)
	check(isBroken, "it is told, and its prism stands")
	check(handsLeft == 1 and (counts.HandBreak or 0) == 1, "the hand that held it is broken")
	rig.Clear()

	print("the flood")
	local floods: { number } = {}
	local kept = rig.Ground.Flood
	rig.Ground.Flood = function(level: number, seconds: number)
		table.insert(floods, math.round(rig.TimeCore.EnemyClock - rig.Told.From + seconds))
		kept(level, seconds)
	end
	rig.Fight(63, 2, 0, 275)
	rig.Ground.Flood = kept
	check(table.concat(floods, " ") == "45 90 135 180 225 270", `levels under at {table.concat(floods, " ")} s`)
	rig.Heard.OnMove = nil
	rig.Clear()

	common(rig)
end

return Checks
