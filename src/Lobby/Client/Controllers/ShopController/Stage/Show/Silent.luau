-- The effects modules a show's moves draw through, drawing only what a ViewportFrame can: the shop's live scene (a
-- viewport draws no particles, Beams or lights, and the game's effects are made in the Workspace). Every call the moves
-- make is answered, and what an effect times for them is timed the same and told through the same OnLanded: the Bull
-- Rush dump's landing, the ghost axe's fall. What is drawn: the floor each blow breaks and the bricks it throws, laid
-- by the game's own effects code (each kind's BreakFloor, on its own numbers) into pools in the show's world; the ghost
-- axe itself, the weapon's own mesh posed as ghostAxeFx poses its ghost (risen out of the floor over its caster,
-- popping a size bigger at each jump, leaning back, then brought down flat along its way), in the ghost's colour,
-- see-through; and its rectangle on the floor, the game's floor warning drawn as ghostAxeFx draws it.
local Silent = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
-- ghostAxeFx.Tune's.
local Ghost = table.freeze({
	COLOR = Color3.fromRGB(240, 70, 34),
	CLEAR = 0.45,
	RISE_SECONDS = 0.32,
	RISE_OVERSHOOT = 1.6,
	HOVER = 1.4,
	LEAN = 0.2,
	JUMP_SECONDS = 0.2,
	JUMP_OVERSHOOT = 2.6,
	WIND = 0.3,
	WIND_SHARE = 0.34,
	LIE_SECONDS = 0.1,
	BREAK_SECONDS = 0.3,
	-- Its rectangle's outline flares this long at each jump, and stays this hot once full.
	JUMP_FLASH = 0.24,
	READY_HEAT = 0.35,
})

local function noop() end

local function backOut(share: number, overshoot: number): number
	local t = share - 1
	return 1 + (overshoot + 1) * t * t * t + overshoot * t * t
end

-- What it is made with: the world it draws in and the colour of its floor (flat, at 0), the clock (seconds, real time:
-- the effects' own), the ghost's part (a MeshPart of the weapon's mesh, cloned for each axe), roarPose (motion, not an
-- effect), GhostAxeCore, and the game's effects modules whose floor breaking it lays and whose pure motion it keeps
-- (bullRushFx's HeapFrame; ghostAxeFx, frenzyFx, axeFx, minotaurFx), floorWarning and the warnings' kinds
-- (ETelegraphs).
export type TSpec = {
	World: Instance,
	FloorColor: Color3,
	Now: () -> number,
	GhostPart: BasePart?,
	roarPose: any,
	GhostAxeCore: any,
	Game: { [string]: any },
}

-- The moves' effects modules (bullRushFx, ghostAxeFx, frenzyFx, axeFx, minotaurFx, roarPose), silent.
function Silent.New(spec: TSpec): { [string]: any }
	local now = spec.Now
	local core = spec.GhostAxeCore
	local real = spec.Game
	local floorColor = spec.FloorColor
	local rubble = real.minotaurFx.NewRubble({ Parent = spec.World, Floor = 0 })
	local floorWarning = real.floorWarning
	local look = floorWarning.Look
	local warning = real.minotaurFx.WARNING

	-- Bull Rush: its end lands `after` seconds on, round where it says, the heap's blow breaking the floor there.
	local dumps = {}
	local bullRushFx = {
		OnLanded = nil :: any,
		Start = noop,
		Brake = noop,
		Gore = noop,
		Drop = noop,
		HeapFrame = real.bullRushFx.HeapFrame,
	}
	function bullRushFx.End(
		casterId: number,
		clump: Vector3,
		held: number,
		after: number,
		isSlam: boolean,
		shockAt: Vector3,
		radius: number
	)
		table.insert(dumps, {
			Id = casterId,
			LandsAt = now() + after,
			At = shockAt,
			Radius = radius,
			IsSlam = isSlam,
			Blow = if not isSlam and held > 0 then real.bullRushFx.DumpBlow(clump * FLAT, held) else nil,
		})
	end
	function bullRushFx.Step()
		local at = now()
		for index = #dumps, 1, -1 do
			local dump = dumps[index]
			if at < dump.LandsAt then continue end
			table.remove(dumps, index)
			if dump.Blow then real.minotaurFx.BreakFloor(dump.Blow, dump.Blow.At, floorColor, rubble) end
			local landed = bullRushFx.OnLanded
			if landed then landed(dump.Id, dump.At, dump.Radius, dump.IsSlam) end
		end
	end

	-- The ghost axe.
	local axes = {}
	local ghostAxeFx = { OnLanded = nil :: any }
	local function pose(axe, pivot: Vector3, tilt: number, long: number, clear: number)
		local part = axe.Part
		local way = axe.Way
		local side = Vector3.new(-way.Z, 0, way.X)
		local haft = UP * math.cos(tilt) + way * math.sin(tilt)
		-- The mesh's own frame: +X down the haft to the butt, +Y across the blades, its faces along Z.
		part.Size = axe.MeshSize * (long / axe.MeshSize.X)
		part.CFrame = CFrame.fromMatrix(pivot + haft * (long / 2), -haft, side)
		part.Transparency = clear
	end
	-- Its rectangle from its feet along its way (ghostAxeFx's drawRect).
	local function drawRect(axe, scale: number, bodyTint: Color3, bodyClear: number, filled: number, sweepTint: Color3)
		local way = axe.Way
		local frame = CFrame.fromMatrix(axe.Feet + way * axe.From, UP:Cross(way), UP)
		floorWarning.DrawFlat(axe.Rect, frame, axe.Long, axe.Half * 2, scale, bodyTint, bodyClear, filled, sweepTint, 0)
	end
	function ghostAxeFx.Raise(
		casterId: number,
		root: BasePart,
		grow: number,
		length: number,
		half: number,
		from: number,
		size: number
	)
		local source = spec.GhostPart
		if not source then return end
		local part = source:Clone()
		part.Anchored = true
		part.CanCollide = false
		part.Color = Ghost.COLOR
		part.Material = Enum.Material.Neon
		part.Transparency = 1
		for _, child in part:GetChildren() do
			if not child:IsA("SpecialMesh") then child:Destroy() end
		end
		if part:IsA("MeshPart") then part.TextureID = "" end
		-- Named and kept as ghostAxeFx keeps its own (the offline probe reads it there).
		part.Name = "GhostAxe"
		local folder = spec.World:FindFirstChild("MinotaurFx")
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = "MinotaurFx"
			folder.Parent = spec.World
		end
		part.Parent = folder
		local facing = root.CFrame.LookVector * FLAT
		axes[casterId] = {
			Rect = floorWarning.NewFlat("GhostRect", real.ETelegraphs.Line, 0, folder),
			Part = part,
			MeshSize = source.Size,
			Started = now(),
			Grow = grow,
			Length = length,
			Half = half,
			From = from,
			Size = size,
			Root = root,
			Feet = root.Position * FLAT,
			Way = if facing.Magnitude > 1e-3 then facing.Unit else -Vector3.zAxis,
			Jumps = 0,
			JumpAt = 0,
			JumpFrom = core.Share(0),
			Long = length * core.Share(0),
			FallAt = nil,
			FallSeconds = 0,
			LandedAt = nil,
		}
	end
	function ghostAxeFx.Slam(
		casterId: number,
		feet: Vector3,
		way: Vector3,
		from: number,
		length: number,
		halfWidth: number,
		seconds: number
	)
		local axe = axes[casterId]
		if not axe or axe.FallAt then return end
		axe.FallAt = now()
		axe.FallSeconds = seconds
		axe.Feet = feet * FLAT
		axe.Way = way
		axe.From = from
		axe.Long = length
		axe.Half = halfWidth
	end
	function ghostAxeFx.Step(dt: number)
		local at = now()
		for casterId, axe in axes do
			local hover = Ghost.HOVER * axe.Size
			if axe.LandedAt then
				local since = at - axe.LandedAt
				-- The rectangle's flash: white-hot, swelling a little and fading.
				if axe.Rect then
					local swell, tint, clear =
						floorWarning.Impact(warning, math.clamp(since / look.IMPACT_SECONDS, 0, 1))
					drawRect(axe, swell, tint, clear, 0, tint)
					if since >= look.IMPACT_SECONDS then
						floorWarning.FreeFlat(axe.Rect)
						axe.Rect = nil
					end
				end
				local broken = math.clamp((since - Ghost.LIE_SECONDS) / Ghost.BREAK_SECONDS, 0, 1)
				pose(
					axe,
					axe.Feet + axe.Way * axe.From,
					math.pi / 2,
					axe.Long,
					Ghost.CLEAR + (1 - Ghost.CLEAR) * broken
				)
				if broken >= 1 and not axe.Rect then
					axe.Part:Destroy()
					axes[casterId] = nil
				end
			elseif axe.FallAt then
				-- Tipped back a beat, then down faster and faster onto its way.
				local share = math.clamp((at - axe.FallAt) / math.max(axe.FallSeconds, 1e-3), 0, 1)
				local wind = Ghost.WIND_SHARE
				local tilt = if share < wind
					then -Ghost.LEAN - Ghost.WIND * math.sin(share / wind * math.pi / 2)
					else -Ghost.LEAN
						- Ghost.WIND
						+ (math.pi / 2 + Ghost.LEAN + Ghost.WIND) * ((share - wind) / (1 - wind)) ^ 3
				local thick = axe.MeshSize.Z * (axe.Long / axe.MeshSize.X)
				local lift = hover * (1 - share) + thick * 0.5 * share
				pose(axe, axe.Feet + axe.Way * axe.From + UP * lift, tilt, axe.Long, Ghost.CLEAR)
				-- Full, heating toward white as it comes down.
				local hot = look.WARN_HEAT * share
				drawRect(
					axe,
					1,
					floorWarning.Pulse(axe.Rect, warning, dt, look.PULSE_HZ_END, hot),
					0,
					1,
					floorWarning.FillTint(warning, hot)
				)
				if share >= 1 then
					axe.LandedAt = at
					real.ghostAxeFx.BreakFloor(
						axe.Feet + axe.Way * axe.From,
						axe.Way,
						axe.Long,
						axe.Half,
						floorColor,
						rubble
					)
					local landed = ghostAxeFx.OnLanded
					local middle = axe.Feet + axe.Way * (axe.From + axe.Long / 2)
					if landed then landed(casterId, middle, axe.Way, axe.Long, axe.Half) end
				end
			else
				-- Growing in its jumps over its caster, where they stand and the way they face (ghostAxeFx's aim).
				local root = axe.Root
				local facing = root.CFrame.LookVector * FLAT
				if facing.Magnitude > 1e-3 then axe.Way = facing.Unit end
				axe.Feet = root.Position * FLAT
				local age = at - axe.Started
				local jumps = core.Jumps(age, axe.Grow)
				if jumps > axe.Jumps then
					axe.JumpFrom = axe.Long / axe.Length
					axe.Jumps = jumps
					axe.JumpAt = age
				end
				local pop = backOut(math.clamp((age - axe.JumpAt) / Ghost.JUMP_SECONDS, 0, 1), Ghost.JUMP_OVERSHOOT)
				local growth = core.Share(jumps / core.Tune.JUMPS)
				axe.Long = axe.Length * (axe.JumpFrom + (growth - axe.JumpFrom) * pop)
				local up = backOut(math.clamp(age / Ghost.RISE_SECONDS, 0, 1), Ghost.RISE_OVERSHOOT)
				local pivot = axe.Feet + axe.Way * axe.From + UP * (hover - axe.Long * (1 - up))
				pose(axe, pivot, -Ghost.LEAN, axe.Long, Ghost.CLEAR + (1 - Ghost.CLEAR) * (1 - math.min(up, 1)))
				-- Popped in, its outline pulsing faster as the axe grows and flaring with each jump, its fill swept
				-- along it to full as the axe finishes growing.
				local isFull = jumps >= core.Tune.JUMPS
				local heat =
					math.max(1 - (age - axe.JumpAt) / Ghost.JUMP_FLASH, if isFull then Ghost.READY_HEAT else 0, 0)
				local hot = look.WARN_HEAT * heat
				local charged = math.clamp(age / axe.Grow, 0, 1)
				drawRect(
					axe,
					floorWarning.PopScale(age),
					floorWarning.Pulse(axe.Rect, warning, dt, floorWarning.PulseHz(charged), hot),
					floorWarning.PopClear(age),
					charged,
					floorWarning.FillTint(warning, hot)
				)
			end
		end
	end

	-- Frenzy's landing and the axe's slam break the floor; the rubble is stepped once a frame with the axe's (the
	-- moves' hit-stops hold it).
	local frenzyFx = { Leap = noop, End = noop, Step = noop }
	function frenzyFx.Land(_, at: Vector3, radius: number)
		local floor = at * FLAT
		real.minotaurFx.BreakFloor(real.frenzyFx.LandBlow(floor, radius, false), floor, floorColor, rubble)
	end
	local axeFx = {
		Sweep = noop,
		Raise = noop,
		Blow = noop,
		Rage = noop,
		Gash = noop,
		Soul = noop,
		Edges = noop,
		Head = noop,
	}
	function axeFx.Slam(blow)
		real.axeFx.BreakFloor(blow, rubble)
	end
	function axeFx.Step(timeScale: number)
		real.minotaurFx.StepRubble(rubble, timeScale)
	end

	return {
		bullRushFx = bullRushFx,
		ghostAxeFx = ghostAxeFx,
		frenzyFx = frenzyFx,
		axeFx = axeFx,
		minotaurFx = {
			Burst = noop,
			Sized = function(size: number): number
				return size
			end,
			-- A blow on the floor (the flourish's plant): of it a viewport draws only the floor it breaks.
			Blow = function(blow)
				local floor = blow.At * FLAT
				real.minotaurFx.BreakFloor(blow, floor, floorColor, rubble)
			end,
		},
		roarPose = spec.roarPose,
	}
end

return Silent
