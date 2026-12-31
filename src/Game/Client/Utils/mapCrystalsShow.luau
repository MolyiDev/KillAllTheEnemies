-- A map's crystals as drawn (MapCrystalsController drives them; Assets/effects/mapcrystals films them through this
-- module): the meteor shower's crystal in the cave's blue (meteorPieces, meteorFx.Dress), grown out of whatever rock it
-- is on, each the light of its own corner. A blow rocks and chips it, a stage of its health throws prisms off it. One on
-- the floor flies apart where it stands; one hung flickers and shakes, lets go of the rock with its light still in it,
-- so the floor under it lights up as it comes, and smashes there. What is left is its rock, dull, and the dark: its
-- light goes with it until it grows back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController =
	require(script.Parent.Parent.Parent.GlobalClient.Controllers.GraphicsQualityController)
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local meteorFx = require(script.Parent.meteorFx)
local meteorPieces = require(script.Parent.meteorPieces)
local siegeFx = require(script.Parent.siegeFx)
local MapCrystalsCore = require(ReplicatedStorage.Shared.Core.MapCrystalsCore)

local mapCrystalsShow = {}

local UP = Vector3.yAxis
local COLOR = meteorFx.BLUE.Hue
local PALETTE = "Cave"
local CoreTune = MapCrystalsCore.Tune

local Tune = table.freeze({
	-- Its light, from its middle: LIGHT at rest, SPIKE as it breaks or grows (VFX.md 86: a flash is 0.8 at most), FALLING
	-- as it comes down. A break's gutters out over LIGHT_DIES; a growth's settles over LIGHT_SETTLES.
	LIGHT = 0.5,
	LIGHT_RANGE = 30,
	LIGHT_COLOR = Color3.fromRGB(70, 170, 255),
	SPIKE = 0.8,
	SPIKE_RANGE = 44,
	FALLING = 0.8,
	LIGHT_DIES = 0.55,
	GUTTER_HZ = 17,
	LIGHT_SETTLES = 0.7,
	LIGHT_SPIKES = 0.35,
	-- How bright it stands at rest: meteorPieces draws it as a fuse of FUSE seconds with this much of it left.
	FUSE = 13,
	REST_LEFT = 11.5,
	-- One standing untouched is stepped one frame in this many; as one breaks, one of this many of its prisms flies and the rest
	-- go in the flash (the user, 2026-12-31).
	REST_STRIDE = 4,
	SHATTER_EVERY = 3,
	-- Growing, its light climbs to DAWN by the time its tallest is out, and spikes as it stands.
	DAWN = 0.42,
	-- Shaking before it lets go: the same fuse's last moment.
	CRACK_LEFT = 0.6,
	HIT_FX_SECONDS = 0.09,
	-- The ribbon and the glints a falling one leaves.
	TRAIL_WIDTH = 2.6,
	TRAIL_SECONDS = 0.3,
	GLINT_SECONDS = 0.045,
	-- Its smash: the floor broken CRATER of its reach, its slabs in the cave's floor's colour, standing CRATER_HOLD.
	CRATER = 0.5,
	CRATER_SIZE = 0.6,
	CRATER_HOLD = 2.6,
	CRATER_COLOR = Color3.fromRGB(85, 114, 136),
	SLABS = 90,
	-- The middle of a smash over the floor.
	SMASH_UP = 2.6,
	WAVE_SECONDS = 0.42,
	-- The view's answer: (shake, seconds, lens punch), full near and gone at SHAKE_REACH.
	STAGE_FEEL = Vector3.new(0.4, 0.2, 0),
	BREAK_FEEL = Vector3.new(1.5, 0.4, 3),
	SMASH_FEEL = Vector3.new(2.6, 0.6, 5.5),
})

type TShow = {
	Spot: MapCrystalsCore.TSpot,
	Drawn: meteorPieces.TCrystal?,
	InstanceId: number,
	-- Its light's holder (its ribbon's too), and what its light is doing since when: "Rest", "Grow", "Fall", "Die".
	Lamp: Part,
	Light: PointLight,
	Trail: Trail?,
	LightDoes: string,
	LightFrom: number,
	Written: number,
	-- Growing: the clock its tallest comes to rest at.
	GrownAt: number,
	HitFxAt: number,
	-- Broken and still coming down: where to, the clock it lets go at and the clock it lands at.
	Drop: { To: Vector3, LetsGoAt: number, LandsAt: number, IsLoose: boolean, GlintAt: number }?,
	IsBroken: boolean,
	-- How much of its light the living crystal left it, once drained (Drain).
	Left: number?,
}
export type TCrystalShow = TShow

-- (name, where): a cue of the Events group to play; and (where, feel): the view shaken, its owner's to do.
mapCrystalsShow.OnCue = function(_name: string, _at: Vector3) end
mapCrystalsShow.OnFeel = function(_at: Vector3, _feel: Vector3) end
-- (what rides it, how long): a hung one let go.
mapCrystalsShow.OnFall = function(_riding: BasePart, _seconds: number) end

local shows: { [number]: TShow } = {}
-- A story scene's: how much of their light they give, and which of them are out of its picture.
local dim = 1
local isHiddenAt: ((middle: Vector3) -> boolean)? = nil
local slabs = brokenFloor.NewPool("MapCrystalSlabs", Tune.SLABS)
local slabTemplates: { BasePart } = {}
local clock = 0
-- Frames stepped, for the turns of those at rest (Tune.REST_STRIDE).
local stepped = 0
local random = Random.new()
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}

local function slabParts(): { BasePart }
	if #slabTemplates > 0 then return slabTemplates end
	for index, size in { Vector3.new(1.4, 1, 1.4), Vector3.new(2.2, 1.4, 1.8), Vector3.new(3, 1.8, 2.4) } do
		local slab = Instance.new("Part")
		slab.Name = `Slab{index}`
		slab.Size = size
		slab.Material = Enum.Material.Plastic
		slab.TopSurface = Enum.SurfaceType.Studs
		slab.BottomSurface = Enum.SurfaceType.Smooth
		slab.Anchored = true
		slab.CanCollide = false
		slab.CanQuery = false
		slab.CanTouch = false
		slab.CastShadow = false
		slabTemplates[index] = slab
	end
	return slabTemplates
end

local function setLight(show: TShow, does: string)
	show.LightDoes = does
	show.LightFrom = clock
	show.Light.Enabled = true
end

-- The floor what falls off it lands on.
local function floorUnder(show: TShow): Vector3
	local drop = show.Drop
	local anchor = show.Spot.Anchor.Position
	if drop then return Vector3.new(anchor.X, drop.To.Y, anchor.Z) end
	if not show.Spot.IsHung then return anchor end
	-- A chip has a floor to land on, near enough.
	return Vector3.new(anchor.X, show.Spot.Middle.Y - 30, anchor.Z)
end

-- `spot`'s crystal, nothing of it standing yet.
function mapCrystalsShow.Add(spot: MapCrystalsCore.TSpot)
	local lamp = Instance.new("Part")
	lamp.Name = `CrystalLamp{spot.Slot}`
	lamp.Size = Vector3.one
	lamp.CFrame = CFrame.new(spot.Middle)
	lamp.Transparency = 1
	lamp.Anchored = true
	lamp.CanCollide = false
	lamp.CanQuery = false
	lamp.CanTouch = false
	lamp.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = Tune.LIGHT_COLOR
	light.Range = Tune.LIGHT_RANGE
	light.Brightness = 0
	light.Shadows = false
	light.Enabled = false
	light.Parent = lamp
	lamp.Parent = meteorFx.Folder()

	shows[spot.Slot] = {
		Spot = spot,
		Drawn = nil,
		InstanceId = 0,
		Lamp = lamp,
		Light = light,
		Trail = nil,
		LightDoes = "Rest",
		LightFrom = 0,
		Written = 0,
		GrownAt = 0,
		HitFxAt = -math.huge,
		Drop = nil,
		IsBroken = true,
	}
end

local function newDrawn(show: TShow, instanceId: number, maxHealth: number): meteorPieces.TCrystal
	local old = show.Drawn
	if old then meteorPieces.FreeCrystal(old) end
	local spot = show.Spot
	local anchor = spot.Anchor
	local drawn =
		meteorPieces.NewCrystal(instanceId, spot.Slot, anchor.Position, anchor.Rotation, maxHealth, spot.Scale, PALETTE)
	-- Its light is the lamp's: one on its rock lights nothing but the rock.
	drawn.Light.Enabled = false
	drawn.IsSteady = true
	-- A map stands dozens at once: below High they glow and twinkle without the climbing shine.
	if GraphicsQualityController.Tier() < GraphicsQualityController.HIGH then meteorPieces.DropShine(drawn) end
	drawn.Model.Parent = if isHiddenAt and isHiddenAt(spot.Middle) then nil else meteorFx.Folder()
	show.Drawn = drawn
	return drawn
end

-- Body `instanceId` stands in `slot`, `stage` of its stages gone: grown already (`isShown`), or shooting up now.
function mapCrystalsShow.Stand(slot: number, instanceId: number, maxHealth: number, stage: number, isShown: boolean)
	local show = shows[slot]
	if not show then return end
	local drawn = newDrawn(show, instanceId, maxHealth)
	show.InstanceId = instanceId
	show.IsBroken = false
	show.Left = nil
	show.Drop = nil
	show.Lamp.CFrame = CFrame.new(show.Spot.Middle)
	if stage > 0 then meteorPieces.MineTo(drawn, stage, nil) end
	if isShown then
		meteorPieces.Show(drawn)
		setLight(show, "Rest")
		return
	end
	local floor = floorUnder(show).Y
	show.GrownAt = meteorPieces.Push(drawn, clock, function(at: Vector3, way: Vector3, _color: Color3, isLast: boolean)
		meteorFx.Dress(true)
		meteorFx.Shove(at, way, floor)
		if isLast then meteorFx.Grow(show.Spot.Anchor.Position, show.Spot.Middle) end
		meteorFx.Dress(false)
	end)
	setLight(show, "Grow")
	mapCrystalsShow.OnCue("MapCrystalGrow", show.Spot.Middle)
end

-- How much of their light they give from now on (a story scene's): 1 all of it.
function mapCrystalsShow.Dim(share: number)
	dim = share
end

-- Those whose middle `isAway` answers for out of the picture, with their light, until it is asked again with nil.
function mapCrystalsShow.Hide(isAway: ((middle: Vector3) -> boolean)?)
	isHiddenAt = isAway
	for _, show in shows do
		local drawn = show.Drawn
		if not drawn then continue end
		local parent = if isAway and isAway(show.Spot.Middle) then nil else meteorFx.Folder()
		if drawn.Model.Parent ~= parent then drawn.Model.Parent = parent end
	end
end

-- `slot` as a player who comes in finds it broken: its dull rock alone.
function mapCrystalsShow.Bare(slot: number)
	local show = shows[slot]
	if not show or show.Drawn then return end
	local drawn = newDrawn(show, 0, 1)
	meteorPieces.Show(drawn)
	meteorPieces.Spend(drawn, true)
end

-- The living crystal has drunk its light: it gutters down to `left` of it, and with none left stands as dark glass.
function mapCrystalsShow.Drain(slot: number, left: number)
	local show = shows[slot]
	if not show or show.IsBroken then return end
	show.Left = left
	setLight(show, "Drain")
	local drawn = show.Drawn
	if not drawn then return end
	local dark = Color3.fromRGB(70, 84, 112):Lerp(Color3.new(1, 1, 1), left)
	for _, item in drawn.Prisms do
		local surface = item.Surface
		if not surface then continue end
		surface.Color = dark
		surface.EmissiveStrength *= left
	end
	if drawn.RockSurface then
		drawn.RockSurface.EmissiveStrength *= left
	end
	if left <= 0 then meteorPieces.DropShine(drawn) end
end

-- Dark glass gone, all of it at once: its splinters are the eruption's (coreLava's Roots).
function mapCrystalsShow.Crumble(slot: number)
	local show = shows[slot]
	local drawn = if show then show.Drawn else nil
	if not show or not drawn or show.IsBroken then return end
	show.IsBroken = true
	show.Left = nil
	show.Light.Enabled = false
	meteorPieces.FreeCrystal(drawn)
	show.Drawn = nil
end

-- The slot whose body `instanceId` is, if it is one standing.
function mapCrystalsShow.SlotOf(instanceId: number): number?
	for slot, show in shows do
		if show.InstanceId == instanceId and not show.IsBroken then return slot end
	end
	return nil
end

-- A blow of `damage` landing about `at`, seen from `from`.
function mapCrystalsShow.Hit(slot: number, damage: number, at: Vector3, from: Vector3)
	local show = shows[slot]
	local drawn = if show then show.Drawn else nil
	if not show or not drawn or show.IsBroken then return end
	meteorPieces.Strike(drawn, damage, at, from)
	if clock - show.HitFxAt < Tune.HIT_FX_SECONDS then return end
	show.HitFxAt = clock
	local spread = 1.6 * show.Spot.Scale
	local where = at
		+ Vector3.new(
			random:NextNumber(-spread, spread),
			random:NextNumber(-spread, spread) * 1.5,
			random:NextNumber(-spread, spread)
		)
	meteorFx.Dress(true)
	meteorFx.Hit(floorUnder(show), where)
	meteorFx.Dress(false)
end

-- Its prisms broken off it down to `stage`.
function mapCrystalsShow.Crack(slot: number, stage: number)
	local show = shows[slot]
	local drawn = if show then show.Drawn else nil
	if not show or not drawn or show.IsBroken then return end
	local floor = floorUnder(show)
	local last = show.Spot.Middle
	meteorFx.Dress(true)
	-- One of its layout's five steps a stage, its smallest prisms: most of it is there to go at the end.
	meteorPieces.MineTo(drawn, stage, function(at: Vector3, color: Color3)
		meteorFx.BreakOff(floor, at, color)
		last = at
	end, clock)
	meteorFx.Dress(false)
	mapCrystalsShow.OnCue("CrystalStep", last)
	mapCrystalsShow.OnFeel(last, Tune.STAGE_FEEL)
end

-- What stands where one was: its rock, dull.
local function finish(show: TShow, drawn: meteorPieces.TCrystal)
	meteorPieces.Shatter(drawn, clock, Tune.SHATTER_EVERY)
	meteorPieces.Spend(drawn)
	setLight(show, "Die")
	show.Light.Range = Tune.SPIKE_RANGE
end

local function smash(show: TShow, drawn: meteorPieces.TCrystal, to: Vector3)
	show.Drop = nil
	local trail = show.Trail
	if trail then trail.Enabled = false end
	finish(show, drawn)
	local middle = to + UP * Tune.SMASH_UP
	show.Lamp.CFrame = CFrame.new(middle)
	local reach = CoreTune.HUNG_RADIUS
	brokenFloor.Crater(
		slabs,
		slabParts(),
		to,
		Tune.CRATER_COLOR,
		reach * Tune.CRATER,
		Tune.CRATER_HOLD,
		{ Size = Tune.CRATER_SIZE }
	)
	meteorFx.Dress(true)
	meteorFx.Mined(to, middle)
	meteorFx.Burst(to, middle, reach)
	meteorFx.Dress(false)
	siegeFx.Wave(to, reach, Tune.WAVE_SECONDS, COLOR, 3.2)
	siegeFx.Glints(middle, 14, COLOR)
	mapCrystalsShow.OnCue("CrystalMined", middle)
	mapCrystalsShow.OnCue("CrystalBurst", middle)
	mapCrystalsShow.OnFeel(to, Tune.SMASH_FEEL)
end

-- The ribbon a falling one draws, on its lamp.
local function trailOf(show: TShow): Trail
	local found = show.Trail
	if found then return found end
	local half = Tune.TRAIL_WIDTH * show.Spot.Scale / 2
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(half, 0, 0), Vector3.new(-half, 0, 0)
	a.Parent, b.Parent = show.Lamp, show.Lamp
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.FaceCamera = true
	trail.Lifetime = Tune.TRAIL_SECONDS
	trail.MinLength = 0.2
	trail.LightEmission = 1
	trail.Brightness = 1.6
	local Blue = meteorFx.BLUE
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Blue.Pale),
		ColorSequenceKeypoint.new(0.35, Blue.Hue),
		ColorSequenceKeypoint.new(1, Blue.Deep),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.5, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.2) })
	trail.Enabled = false
	trail.Parent = show.Lamp
	show.Trail = trail
	return trail
end

-- Broken: it bursts where it stands, or comes down on `to`.
function mapCrystalsShow.Break(slot: number, to: Vector3)
	local show = shows[slot]
	local drawn = if show then show.Drawn else nil
	if not show or not drawn or show.IsBroken then return end
	show.IsBroken = true
	local spot = show.Spot
	if spot.IsHung then
		local letsGoAt = clock + CoreTune.CRACK_SECONDS
		show.Drop = {
			To = to,
			LetsGoAt = letsGoAt,
			LandsAt = letsGoAt + MapCrystalsCore.FallSeconds(spot.Middle.Y - to.Y),
			IsLoose = false,
			GlintAt = 0,
		}
		-- The rock cracks where it holds: chips rain down ahead of it.
		meteorFx.Dress(true)
		meteorFx.BreakOff(Vector3.new(to.X, to.Y, to.Z), spot.Anchor.Position, COLOR)
		meteorFx.Dress(false)
		mapCrystalsShow.OnCue("CrystalStep", spot.Anchor.Position)
		return
	end

	finish(show, drawn)
	local feet = spot.Anchor.Position
	meteorFx.Dress(true)
	meteorFx.Mined(feet, spot.Middle)
	meteorFx.Burst(feet, spot.Middle, CoreTune.FLOOR_RADIUS)
	meteorFx.Dress(false)
	siegeFx.Wave(feet, CoreTune.FLOOR_RADIUS, Tune.WAVE_SECONDS, COLOR, 2.4)
	siegeFx.Glints(spot.Middle, 10, COLOR)
	mapCrystalsShow.OnCue("CrystalMined", spot.Middle)
	mapCrystalsShow.OnCue("CrystalBurst", spot.Middle)
	mapCrystalsShow.OnFeel(feet, Tune.BREAK_FEEL)
end

-- Its lamp's brightness now, written on a step of it.
local function stepLight(show: TShow)
	-- Lit and left so: nothing here moves it, and dozens stand.
	if show.LightDoes == "Rest" and not isHiddenAt and show.Written == math.round(Tune.LIGHT * dim * 200) / 200 then
		return
	end
	local light = show.Light
	if not light.Enabled then return end
	local age = clock - show.LightFrom
	local bright = Tune.LIGHT
	if show.LightDoes == "Grow" then
		-- Up with its prisms; the tallest's stand is a spike that settles.
		local stoodFor = clock - show.GrownAt + Tune.LIGHT_SPIKES
		if stoodFor < 0 then
			local rise = age / math.max(show.GrownAt - Tune.LIGHT_SPIKES - show.LightFrom, 1e-3)
			bright = Tune.DAWN * rise * rise
		else
			local rise = math.clamp(stoodFor / Tune.LIGHT_SPIKES, 0, 1)
			local settle = math.clamp((stoodFor - Tune.LIGHT_SPIKES) / Tune.LIGHT_SETTLES, 0, 1)
			bright = Tune.DAWN + (Tune.SPIKE - Tune.DAWN) * rise + (Tune.LIGHT - Tune.SPIKE) * settle * (2 - settle)
			if settle >= 1 then show.LightDoes = "Rest" end
		end
	elseif show.LightDoes == "Drain" then
		-- It flickers, catches, and goes.
		local kept, u = show.Left or 0, math.clamp(age / 0.7, 0, 1)
		local gutter = if u < 1 and math.sin(age * 2 * math.pi * 9) < -0.2 then 0.25 else 1
		bright = Tune.LIGHT * (kept + (1 - kept) * (1 - u * u)) * gutter
		if u >= 1 and kept <= 0 then light.Enabled = false end
	elseif show.LightDoes == "Fall" then
		bright = Tune.LIGHT + (Tune.FALLING - Tune.LIGHT) * math.clamp(age / 0.5, 0, 1)
	elseif show.LightDoes == "Die" then
		local left = 1 - math.clamp(age / Tune.LIGHT_DIES, 0, 1)
		-- It gutters as it goes, whole for its first beat.
		local gutter = if age < 0.08 or math.sin(age * 2 * math.pi * Tune.GUTTER_HZ) > -0.35 then 1 else 0.35
		bright = Tune.SPIKE * left * left * gutter
		if left <= 0 then
			light.Enabled = false
			light.Range = Tune.LIGHT_RANGE
		end
	end
	local isHidden = isHiddenAt ~= nil and isHiddenAt(show.Spot.Middle)
	local written = if isHidden then 0 else math.round(bright * dim * 200) / 200
	if written == show.Written then return end
	show.Written = written
	light.Brightness = written
end

local function stepDrop(show: TShow, drawn: meteorPieces.TCrystal)
	local drop = show.Drop
	if not drop or clock < drop.LetsGoAt then return end
	if not drop.IsLoose then
		drop.IsLoose = true
		local by = drop.To + UP * Tune.SMASH_UP - meteorPieces.MiddleOf(drawn)
		meteorPieces.Loosen(drawn, drop.LetsGoAt, by, drop.LandsAt - drop.LetsGoAt)
		local trail = trailOf(show)
		trail:Clear()
		trail.Enabled = true
		setLight(show, "Fall")
		mapCrystalsShow.OnFall(show.Lamp, drop.LandsAt - drop.LetsGoAt)
	end
	if clock >= drop.LandsAt then
		smash(show, drawn, drop.To)
		return
	end
	local at = meteorPieces.FallingAt(drawn, clock)
	show.Lamp.CFrame = CFrame.new(at)
	if clock < drop.GlintAt then return end
	drop.GlintAt = clock + Tune.GLINT_SECONDS
	siegeFx.Glints(at, 2, COLOR)
end

-- Once a frame, `dt` seconds of the match on. Whoever else draws with meteorFx and siegeFx steps them.
function mapCrystalsShow.Step(dt: number, scale: number)
	clock += dt
	brokenFloor.Step(slabs, scale)
	table.clear(reusableParts)
	table.clear(reusableFrames)
	local camera = Workspace.CurrentCamera
	meteorPieces.Watch(if camera then camera.CFrame else nil)
	for _, show in shows do
		local drawn = show.Drawn
		if not drawn then continue end
		if not isHiddenAt or not isHiddenAt(show.Spot.Middle) then stepDrop(show, drawn) end
		stepLight(show)
	end

	local count = 0
	stepped += 1
	meteorFx.Dress(true)
	for slot, show in shows do
		-- A drop may just have ended it.
		local drawn = show.Drawn
		if not drawn then continue end
		if isHiddenAt and isHiddenAt(show.Spot.Middle) then
			-- Out of a scene's picture, its light and its glints with it.
			continue
		end
		-- Dark glass has nothing left to beat with.
		if show.Left and not show.Drop then continue end
		-- Standing with nothing to do, they take turns.
		local isResting = drawn.IsCalm and not drawn.IsAwake
		if isResting and (slot + stepped) % Tune.REST_STRIDE ~= 0 then continue end
		local isCracking = show.Drop ~= nil and not show.Drop.IsLoose
		count = meteorPieces.Step(
			drawn,
			clock,
			if isResting then dt * Tune.REST_STRIDE else dt,
			if isCracking then Tune.CRACK_LEFT else Tune.REST_LEFT,
			Tune.FUSE,
			reusableParts,
			reusableFrames,
			count
		)
	end
	meteorFx.Dress(false)
	meteorPieces.Watch(nil)
	if count > 0 then Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged) end
end

return mapCrystalsShow
