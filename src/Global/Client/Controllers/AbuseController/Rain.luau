-- GEM RAIN and GOLD RAIN: they pour out of the sky round the local player, bounce, and fly into them, as the coins
-- and Gems a match throws (lootPieces: the same pieces, trails, glints and landing sounds). A picture of what
-- AbuseService pays in the same seconds: nothing is counted here.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local lootPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.lootPieces)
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
	-- How a match's pieces turn (CoinsController): a coin flips edge-on and back as it falls and rests, then tumbles
	-- faster the faster it is pulled; a Gem tumbles on every axis the whole way.
	COIN_SPIN = 14,
	COIN_TILT = 0.25,
	TUMBLE = 6,
	TUMBLE_PER_STUD = 0.25,
	GEM_SPIN = 9,
	-- Pulled into the chest rather than the root, as a match's coins are.
	CHEST_UP = Vector3.new(0, 1, 0),
	-- A landed piece is hidden and kept this long, so its trail fades where it was instead of being cut off.
	RETIRE_SECONDS = 0.25,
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
}

type TRetired = { Part: BasePart, ReturnAt: number }

local Rain = {}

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

	local function root(): BasePart?
		local character = Players.LocalPlayer.Character
		local found = if character then character:FindFirstChild("HumanoidRootPart") else nil
		return if found and found:IsA("BasePart") then found else nil
	end

	local function drop(now: number, body: BasePart)
		local angle = math.random() * 2 * math.pi
		local reach = Tune.NEAR + (Tune.RADIUS - Tune.NEAR) * math.sqrt(math.random())
		local over = body.Position + Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { body.Parent :: Instance }
		-- From just over their head: a rain that starts over a roof still lands by them.
		local hit = Workspace:Raycast(over + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), params)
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
		})
	end

	-- How `each` is turned at `at` this frame, `dt` after the last.
	local function turned(each: TDrop, at: Vector3, dt: number, isPulled: boolean): CFrame
		local speed = if dt > 0 then (at - each.Last).Magnitude / dt else 0
		each.Last = at
		if isGem then
			each.Turn += (Tune.GEM_SPIN + speed * Tune.TUMBLE_PER_STUD) * dt
			local turn = each.Turn
			return CFrame.new(at) * CFrame.Angles(turn, turn * 0.7, turn * 0.4)
		end
		if not isPulled then
			each.Turn += Tune.COIN_SPIN * dt
			return CFrame.new(at) * CFrame.Angles(0, each.Turn, Tune.COIN_TILT) * lootPieces.STAND
		end
		-- The pull starts turned as the flip left it, so the hand-over has no jump.
		if not each.IsPulling then
			each.IsPulling = true
			each.Rotation = CFrame.Angles(0, each.Turn, Tune.COIN_TILT) * lootPieces.STAND
			each.Turn = 0
		end
		each.Turn += (Tune.TUMBLE + speed * Tune.TUMBLE_PER_STUD) * dt
		local turn = each.Turn
		return CFrame.new(at) * CFrame.Angles(turn, turn * 0.7, 0) * each.Rotation
	end

	local function retire(index: number, now: number)
		local each = drops[index]
		lootPieces.Light(each.Part, false)
		each.Part.Transparency = 1
		table.insert(retired, { Part = each.Part, ReturnAt = now + Tune.RETIRE_SECONDS })
		drops[index] = drops[#drops]
		drops[#drops] = nil
	end

	local function returnRetired(now: number)
		for index = #retired, 1, -1 do
			local each = retired[index]
			if now < each.ReturnAt then continue end
			each.Part.Parent = nil
			each.Part.Transparency = 0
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
		local body = root()
		owed = if isOn and body then math.min(owed + rate * dt, 3) else 0
		while owed >= 1 and body do
			owed -= 1
			if #drops < Tune.POOL then drop(now, body) end
		end
		if #retired > 0 then returnRetired(now) end

		local chest = if body then body.Position + Tune.CHEST_UP else nil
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
