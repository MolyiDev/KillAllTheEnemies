-- GEM RAIN and GOLD RAIN: they pour out of the sky round the local player, bounce, and fly into them, as the coins
-- and Gems a match throws (lootPieces: the same pieces, trails, glints and landing sounds). A picture of what
-- AbuseService pays in the same seconds: nothing is counted here.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local lootPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.lootPieces)
local nearView = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.nearView)
local Types = require(script.Parent.Types)

local Tune = table.freeze({
	-- Drops a second and the most at once, at graphics scale 1; a bigger sum pours harder, up to twice this.
	RATE = 16,
	POOL = 60,
	RADIUS = 34,
	NEAR = 5,
	HEIGHT = 48,
	FALL = 60,
	ACCEL = 90,
	-- It bounces this high over this long, waits, and is pulled in, faster and faster.
	BOUNCE = 2.2,
	BOUNCE_SECONDS = 0.4,
	REST_MIN = 0.1,
	REST_MAX = 0.7,
	PULL = 0.42,
	-- No more landings on the floor than this are heard a second, each this share of one landing in the player.
	LAND_GAP = 0.1,
	KNOCK_VOLUME = 0.6,
})

type TDrop = {
	Part: BasePart,
	From: Vector3,
	Floor: number,
	At: number,
	Lands: number,
	Rest: number,
	HasLanded: boolean,
	IsPulling: boolean,
	Turn: number,
	-- The coin's turn as the pull took it, which its tumble starts from.
	Rotation: CFrame,
	Last: Vector3,
	-- How see-through it was last written, for being near the eye (nearView).
	Faded: number,
}

type TRetired = { Part: BasePart, Faded: number, ReturnAt: number }

local Spin = lootPieces.Spin
local STAND = lootPieces.STAND

local Rain = {}

-- The local body, kept by AbuseController's character hooks, and the floor's cast past it.
local selfRoot: BasePart? = nil
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude

-- The local body came (its root) or went (nil).
function Rain.SetRoot(root: BasePart?)
	selfRoot = root
	floorParams.FilterDescendantsInstances = if root then { root.Parent :: Instance } else {}
end

-- A rain of `kind`: a match's coins or Gems.
function Rain.New(kind: "Gem" | "Coin"): Types.TEffect
	local rain = {}
	local isGem = kind == "Gem"
	local drops: { TDrop } = {}
	local retired: { TRetired } = {}
	local pool: { BasePart } = {}
	local moveParts: { BasePart } = table.create(Tune.POOL)
	local moveCFrames: { CFrame } = table.create(Tune.POOL)
	local isOn = false
	local rate = 0
	local owed = 0
	local heardAt = 0
	local half = (if isGem then lootPieces.GEM_WIDTH else lootPieces.COIN_DIAMETER) / 2
	-- How near the eye one starts to fade.
	local fadeReach = nearView.Reach(lootPieces.Template(isGem).Size.Magnitude)

	local function drop(now: number, body: BasePart)
		local angle = math.random() * 2 * math.pi
		local reach = Tune.NEAR + (Tune.RADIUS - Tune.NEAR) * math.sqrt(math.random())
		local over = body.Position + Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach)
		-- From just over their head: a rain that starts over a roof still lands by them.
		local hit = Workspace:Raycast(over + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), floorParams)
		local floor = if hit then hit.Position.Y else body.Position.Y - 3
		local from = Vector3.new(over.X, body.Position.Y + Tune.HEIGHT, over.Z)
		local fall = from.Y - floor
		local lands = (-Tune.FALL + math.sqrt(Tune.FALL * Tune.FALL + 2 * Tune.ACCEL * fall)) / Tune.ACCEL
		local part = table.remove(pool) or lootPieces.Template(isGem):Clone()
		part.CFrame = CFrame.new(from)
		part.Parent = Workspace
		-- Lit only once placed, so its trails start where it is.
		lootPieces.Light(part, true)
		table.insert(drops, {
			Part = part,
			From = from,
			Floor = floor + half,
			At = now,
			Lands = lands,
			Rest = Tune.REST_MIN + (Tune.REST_MAX - Tune.REST_MIN) * math.random(),
			HasLanded = false,
			IsPulling = false,
			Turn = math.random() * 2 * math.pi,
			Rotation = CFrame.identity,
			Last = from,
			Faded = 0,
		})
	end

	-- How `each` is turned at `at` this frame, `dt` after the last.
	local function turned(each: TDrop, at: Vector3, dt: number, isPulled: boolean): CFrame
		local speed = if dt > 0 then (at - each.Last).Magnitude / dt else 0
		each.Last = at
		if isGem then
			each.Turn += (Spin.GEM + speed * Spin.TUMBLE_PER_STUD) * dt
			local turn = each.Turn
			return CFrame.new(at) * CFrame.Angles(turn, turn * 0.7, turn * 0.4)
		end
		if not isPulled then
			each.Turn += Spin.FLIP * dt
			return CFrame.new(at) * CFrame.Angles(0, each.Turn, Spin.TILT) * STAND
		end
		-- The pull starts turned as the flip left it, so the hand-over has no jump.
		if not each.IsPulling then
			each.IsPulling = true
			each.Rotation = CFrame.Angles(0, each.Turn, Spin.TILT) * STAND
			each.Turn = 0
		end
		each.Turn += (Spin.TUMBLE + speed * Spin.TUMBLE_PER_STUD) * dt
		local turn = each.Turn
		return CFrame.new(at) * CFrame.Angles(turn, turn * 0.7, 0) * each.Rotation
	end

	local function retire(index: number, now: number)
		local each = drops[index]
		lootPieces.Light(each.Part, false)
		each.Part.Transparency = 1
		table.insert(retired, { Part = each.Part, Faded = each.Faded, ReturnAt = now + lootPieces.RETIRE_SECONDS })
		drops[index] = drops[#drops]
		drops[#drops] = nil
	end

	local function returnRetired(now: number)
		for index = #retired, 1, -1 do
			local each = retired[index]
			if now < each.ReturnAt then continue end
			each.Part.Parent = nil
			each.Part.Transparency = 0
			if each.Faded > 0 then nearView.Write(each.Part, 0) end
			table.insert(pool, each.Part)
			retired[index] = retired[#retired]
			retired[#retired] = nil
		end
	end

	function rain.Start(start: Types.TStart)
		isOn = true
		lootPieces.Warm()
		local big = if isGem then 2500 else 100000
		rate = Tune.RATE * GraphicsQualityController.Scale() * (1 + math.min(start.Amount / big, 1))
	end

	function rain.Stop()
		isOn = false
	end

	function rain.Step(now: number, dt: number): boolean
		local body = selfRoot
		owed = if isOn and body then math.min(owed + rate * dt, 3) else 0
		while owed >= 1 and body do
			owed -= 1
			if #drops < Tune.POOL then drop(now, body) end
		end
		if #retired > 0 then returnRetired(now) end

		local chest = if body then body.Position + lootPieces.CHEST_UP else nil
		local eye = nearView.Eye()
		local isTaken = false
		local moved = 0
		table.clear(moveParts)
		table.clear(moveCFrames)
		for index = #drops, 1, -1 do
			local each = drops[index]
			local age = now - each.At
			local at: Vector3
			local isPulled = false
			if age < each.Lands then
				at = Vector3.new(each.From.X, each.From.Y - Tune.FALL * age - Tune.ACCEL * age * age / 2, each.From.Z)
			else
				local landed = age - each.Lands
				local spot = Vector3.new(each.From.X, each.Floor, each.From.Z)
				if not each.HasLanded then
					each.HasLanded = true
					if now - heardAt > Tune.LAND_GAP then
						heardAt = now
						lootPieces.Knock(isGem, spot, Tune.KNOCK_VOLUME)
					end
				end
				local bounce = math.min(landed / Tune.BOUNCE_SECONDS, 1)
				spot += Vector3.new(0, Tune.BOUNCE * 4 * bounce * (1 - bounce), 0)
				local pulled = math.clamp((landed - Tune.BOUNCE_SECONDS - each.Rest) / Tune.PULL, 0, 1)
				if pulled >= 1 then
					if chest then isTaken = true end
					retire(index, now)
					continue
				end
				isPulled = pulled > 0 and chest ~= nil
				at = if isPulled then spot:Lerp(chest :: Vector3, pulled * pulled * pulled) else spot
			end
			local away = (at - eye).Magnitude
			if away < fadeReach or each.Faded > 0 then
				each.Faded = nearView.Fade(each.Part, each.Faded, away, fadeReach)
			end
			moved += 1
			moveParts[moved] = each.Part
			moveCFrames[moved] = turned(each, at, dt, isPulled)
		end

		if moved > 0 then Workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged) end
		if isTaken then lootPieces.Landed(isGem, chest :: Vector3) end

		return isOn or #drops > 0 or #retired > 0
	end

	return rain
end

return Rain
