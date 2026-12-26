-- The game's own effects as a story scene throws them, each at its second (the films' PLAY,
-- Assets/cinematics/{trex,queen}_story/stage.luau: change both): the T-Rex's kit, his eyes catching, sand hanging in the
-- air; and in the Spider Queen's scenes her own kit, with his for what weighs on the floor, in her red.
local Players = game:GetService("Players")
local EyeFire = require(script.Parent.Parent.Parent.Controllers.StationController.EyeFire)
local silkLine = require(script.Parent.Parent.silkLine)
local brokenFloor = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.brokenFloor)
local burstLayers = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.burstLayers)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local spiderFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.spiderFx)
local thrownPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.thrownPieces)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local Piece = require(script.Parent.Piece)
local Track = require(script.Parent.Track)
local Types = require(script.Parent.Types)

local Effects = {}

local UP = Vector3.yAxis
-- The sand's colour where no floor is found, and hung in the air.
local SAND = Color3.fromRGB(226, 197, 143)
local HUNG = Color3.fromRGB(214, 172, 134)
-- The Queen's: the cave's dust, and the light his kit has in her scenes in place of his green.
local QUEEN = "QueenStory"
local CAVE_DUST = Color3.fromRGB(120, 132, 158)
local RED = Color3.fromRGB(255, 84, 60)
-- A puff's emitter is used again this long after: moved and fired twice in a frame, one of the two is never drawn.
local PUFF_AGAIN = 0.1
-- The floor's slabs are built ahead a few a call, in no more calls than this.
local WARM_CALLS = 150

type TFire = { Fire: EyeFire.TEyeFire, Data: Types.TEffect, Way: Track.TTrack?, Curtain: Track.TTrack? }
-- An emitter of the kit's made ahead for one of the scene's own moments.
type TPuff = { Part: Part, Emitter: ParticleEmitter }
export type TEffects = {
	Data: { Types.TEffect },
	Next: number,
	Stage: CFrame,
	Fires: { TFire },
	-- One went out this frame.
	WasFire: boolean,
	Puffs: { [Types.TEffect]: TPuff },
	-- What a breath or a roar comes out of, as the kit asks for it: the scene's clock now.
	Clock: number,
	IsOver: boolean,
	-- The scene whose sounds have his eye catching in them.
	IsEyeSilent: boolean,
	-- One of the Queen's.
	IsQueen: boolean,
	Thin: { [string]: number }?,
	Flat: { { number } },
	IsFlat: boolean,
	FloorColor: Color3?,
}

local function newPuff(data: Types.TEffect, holder: Folder, isQueen: boolean): TPuff?
	local emitter = if data.Kind == "Dust"
		then trexFx.Emitter("Sink", "Dust")
		else trexFx.Emitter(data.Name or "", data.Layer or "")
	if not emitter then return nil end
	local part = Piece.Unseen("Puff", data.Box or Vector3.new(1, 0.2, 1), holder)
	emitter.Enabled = false
	if data.Kind == "Dust" then
		local life, scale = data.Life or 1, data.Scale or 1
		emitter.Color = ColorSequence.new(data.Tint or (if isQueen then CAVE_DUST else HUNG))
		if data.Down then emitter.Acceleration = Vector3.new(0, -data.Down, 0) end
		emitter.Lifetime = NumberRange.new(emitter.Lifetime.Min * life, emitter.Lifetime.Max * life)
		local keys = {}
		for i, key in emitter.Size.Keypoints do
			keys[i] = NumberSequenceKeypoint.new(key.Time, key.Value * scale, key.Envelope * scale)
		end
		emitter.Size = NumberSequence.new(keys)
	end
	emitter.Parent = part
	return { Part = part, Emitter = emitter }
end

-- The puffs of the Queen's scenes, some forty of a few looks: each look's emitters made once and thrown in turn.
local function sharePuffs(effects: TEffects, holder: Folder, pace: () -> ())
	local made: { [string]: { { Puff: TPuff, FreeAt: number } } } = {}
	for _, one in effects.Data do
		if one.Kind ~= "Dust" then continue end
		local tint = one.Tint or CAVE_DUST
		local key = `{tint:ToHex()} {one.Life or 1} {one.Scale or 1} {one.Down or 0}`
		local list = made[key] or {}
		made[key] = list
		local found = nil
		for _, held in list do
			if held.FreeAt <= one.T then
				found = held
				break
			end
		end
		if not found then
			local puff = newPuff(one, holder, true)
			if not puff then return end
			found = { Puff = puff, FreeAt = 0 }
			table.insert(list, found)
			pace()
		end
		local held = found :: { Puff: TPuff, FreeAt: number }
		held.FreeAt = one.T + PUFF_AGAIN
		effects.Puffs[one] = held.Puff
	end
end

function Effects.New(data: Types.TScene, holder: Folder, pace: () -> ()): TEffects
	local isQueen = data.Story == QUEEN
	local effects: TEffects = {
		Data = table.clone(data.Effects),
		Next = 1,
		Stage = CFrame.identity,
		Fires = {},
		WasFire = false,
		Puffs = {},
		Clock = 0,
		IsOver = true,
		IsEyeSilent = data.IsEyeSilent == true,
		IsQueen = isQueen,
		Thin = data.Thin,
		Flat = data.Flat or {},
		IsFlat = false,
		FloorColor = data.FloorColor,
	}
	table.sort(effects.Data, function(a, b)
		return a.T < b.T
	end)
	if isQueen then
		sharePuffs(effects, holder, pace)
		-- What her blows break is built before them.
		for _ = 1, WARM_CALLS do
			if trexFx.WarmFloor() and spiderFx.WarmFloor() then break end
			pace()
		end
		return effects
	end
	for _, one in data.Effects do
		if one.Kind ~= "Dust" and one.Kind ~= "Layer" then continue end
		local made = newPuff(one, holder, false)
		if made then effects.Puffs[one] = made end
		pace()
	end
	return effects
end

function Effects.Begin(effects: TEffects, stage: CFrame, t: number)
	effects.Stage = stage
	effects.IsOver = false
	-- Every blow of hers is in her scene's own sounds.
	if effects.IsQueen then thrownPieces.Hush(true) end
	if effects.Thin then burstLayers.SetThin(effects.Thin) end
	if effects.FloorColor then trexFx.SetFloorColor(effects.FloorColor) end
	while effects.Data[effects.Next] and effects.Data[effects.Next].T < t - 0.25 do
		effects.Next += 1
	end
end

-- The floor under an effect, with the colour of what it throws up.
local function floorOf(at: Vector3): (Vector3, Vector3, Color3)
	local floor, normal, color = trexFx.FloorUnder(at + UP * 2)
	return floor or at, normal or UP, if floor then color else SAND
end

-- Where his jaws are and the way they face, on the scene's clock; nothing once it is over (what rides them stops).
local function mouthOf(effects: TEffects, raw: Track.TRaw): () -> (Vector3?, Vector3?)
	local way, stage = Track.Read(raw), effects.Stage
	return function()
		if effects.IsOver then return nil, nil end
		local t = effects.Clock
		return stage * Track.VectorAt(way, t, 1), stage:VectorToWorldSpace(Track.VectorAt(way, t, 4))
	end
end

-- Two places on her on the scene's clock (a blade's root and its point).
local function pairOf(effects: TEffects, raw: Track.TRaw): () -> (Vector3?, Vector3?)
	local way, stage = Track.Read(raw), effects.Stage
	return function()
		if effects.IsOver then return nil, nil end
		local t = effects.Clock
		return stage * Track.VectorAt(way, t, 1), stage * Track.VectorAt(way, t, 4)
	end
end

type TPlay = (effects: TEffects, data: Types.TEffect, at: Vector3, along: Vector3) -> ()

local PLAY: { [string]: TPlay } = {
	Footfall = function(_, data, at)
		local floor, normal, color = floorOf(at)
		trexFx.Footfall(floor, normal, color, data.Size or 1)
	end,
	Stomp = function(_, data, at)
		local floor, normal, color = floorOf(at)
		trexFx.WithCrater(data.Crater, function()
			trexFx.Stomp(floor, normal, color, data.Size or 1)
		end)
	end,
	Rise = function(_, data, at)
		local floor, normal, color = floorOf(at)
		trexFx.WithCrater(data.Crater, function()
			trexFx.Rise(floor, normal, color)
		end)
	end,
	Sink = function(_, data, at)
		local floor, normal, color = floorOf(at)
		trexFx.Sink(floor, normal, color, data.Size or 1)
	end,
	Wave = function(_, data, at)
		trexFx.Wave(floorOf(at), data.Reach or 40, data.Speed or 50, data.Size)
	end,
	Burrow = function(_, _, at, along)
		local floor, normal, color = floorOf(at)
		trexFx.Burrow(floor, normal, color, along)
	end,
	Crack = function(_, _, at, along)
		local floor, normal, color = floorOf(at)
		trexFx.Crack(floor, normal, color, along)
	end,
	Scrape = function(_, _, at, along)
		local floor, normal, color = floorOf(at)
		trexFx.Scrape(floor, normal, color, along)
	end,
	Rattle = function(_, data, at)
		trexFx.Rattle(at, data.Size)
	end,
	Launch = function(_, data, at)
		trexFx.Launch(at, data.Size)
	end,
	Shatter = function(_, _, at)
		trexFx.Shatter(at)
	end,
	ShieldBreak = function(_, data, at)
		trexFx.ShieldBreak(at, data.Radius or 1, nil, data.Size)
	end,
	Snort = function(_, _, at, along)
		trexFx.Snort(at, along)
	end,
	Click = function(_, _, at, along)
		trexFx.Click(at, along)
	end,
	Roar = function(effects, data, at)
		local way = data.Way
		if not way then return end
		local floor, _, color = floorOf(at)
		trexFx.Roar(mouthOf(effects, way), data.Seconds or 1, floor, color, data.Reach or 60, data.Size)
	end,
	Inhale = function(effects, data, at)
		local way = data.Way
		if not way then return end
		local floor, _, color = floorOf(at)
		trexFx.Inhale(mouthOf(effects, way), data.Seconds or 1, floor, color)
	end,
}

-- Her own kit's (Client/Utils of her fight), and her roar: what comes out of her mouth is Voice's, his strikes the floor.
local QUEEN_PLAY: { [string]: TPlay } = {
	Tick = function(_, _, at)
		spiderFx.Tick(floorOf(at))
	end,
	Kick = function(_, _, at)
		spiderFx.Kick(floorOf(at))
	end,
	Gather = function(_, _, at)
		spiderFx.Gather(floorOf(at))
	end,
	Wrench = function(_, _, at)
		spiderFx.Wrench(floorOf(at))
	end,
	Thud = function(_, data, at)
		local floor, normal, color = floorOf(at)
		spiderFx.Thud(floor, normal, color, data.Size or 1)
	end,
	Slam = function(effects, data, at)
		local floor, normal, color = floorOf(at)
		local feet = nil
		if data.Feet then
			feet = table.create(#data.Feet)
			for i, foot in data.Feet do
				feet[i] = effects.Stage * foot
			end
		end
		spiderFx.Slam(floor, normal, color, data.Size or 1, feet)
	end,
	Grind = function(_, _, at, along)
		spiderFx.Grind(at, along)
	end,
	Flare = function(_, _, at)
		spiderFx.Flare(at)
	end,
	Click = function(_, _, at, along)
		spiderFx.Click(at, along)
	end,
	Swing = function(effects, data)
		local way = data.Way
		if way then spiderFx.Swing(pairOf(effects, way), data.Seconds or 0.2, data.Strength or 1) end
	end,
	Bleed = function(effects, data)
		local way = data.Way
		if not way then return end
		local core, stage = Track.Read(way), effects.Stage
		spiderFx.Bleed(function()
			return if effects.IsOver then nil else stage * Track.VectorAt(core, effects.Clock, 1)
		end, data.Seconds or 1)
	end,
	Shatter = function(_, _, at)
		spiderFx.Shatter(at)
	end,
	Spit = function(effects, data, at)
		if data.To then spiderFx.Spit(at, effects.Stage * data.To) end
	end,
	Snap = function(_, _, at)
		spiderFx.Snap(at)
	end,
	Burst = function(_, data, at, along)
		silkLine.Burst(at, if data.Along then along else nil, data.Size or 1, true)
	end,
	Roar = function(_, data, at)
		local floor, _, color = floorOf(at)
		trexFx.RoarFloor(floor, color, data.Reach or 60, data.Size)
	end,
}
-- Of those, what is his kit's.
local HIS = table.freeze({ Roar = true })

-- One of a Queen's scene's, in her red or in the scene's own colour.
local function playQueen(effects: TEffects, data: Types.TEffect, at: Vector3, along: Vector3)
	local own = QUEEN_PLAY[data.Kind]
	local play = own or PLAY[data.Kind]
	if not play then return end
	if own and not HIS[data.Kind] then
		if not data.Color then
			play(effects, data, at, along)
			return
		end
		spiderFx.Painted(data.Color, function()
			play(effects, data, at, along)
		end)
		return
	end
	trexFx.Painted(data.Color or RED, function()
		play(effects, data, at, along)
	end)
end

-- Whether the floor is to stay whole now, told to it as it changes.
local function stepFlat(effects: TEffects, t: number)
	local isFlat = false
	for _, window in effects.Flat do
		if t >= window[1] and t < window[2] then isFlat = true end
	end
	if isFlat == effects.IsFlat then return end
	effects.IsFlat = isFlat
	brokenFloor.KeepWhole(isFlat)
end

-- One layer of the kit's, or sand hung in the air: from the emitter made for it.
local function puff(effects: TEffects, data: Types.TEffect, at: Vector3)
	local made = effects.Puffs[data]
	if not made then return end
	if effects.IsQueen and data.Box then made.Part.Size = data.Box end
	made.Part.CFrame = effects.Stage.Rotation + at
	fxBudget.Emit(made.Emitter, data.Count or 1, at)
end

-- A frame of them at the scene's second `t`. `skull`: his as drawn now; `lens`: the picture's camera.
function Effects.Step(effects: TEffects, t: number, dt: number, skull: CFrame?, lens: CFrame)
	effects.Clock = t
	effects.WasFire = false
	stepFlat(effects, t)
	local stage = effects.Stage
	while true do
		local data = effects.Data[effects.Next]
		if not data or t < data.T then break end
		effects.Next += 1
		local at = if data.At then stage * data.At else stage.Position
		if data.Kind == "EyeFire" then
			local way = if data.Way then Track.Read(data.Way) else nil
			local head = skull or (if way then stage * Track.FrameAt(way, t) else nil)
			if not head then continue end
			table.insert(effects.Fires, {
				Fire = EyeFire.New(head, lens.Position, effects.IsEyeSilent),
				Data = data,
				Way = way,
				Curtain = if data.Curtain then Track.Read(data.Curtain) else nil,
			})
			continue
		end
		if effects.Puffs[data] then
			puff(effects, data, at)
			continue
		end
		local along = if data.Along then stage:VectorToWorldSpace(data.Along) else stage.LookVector
		if effects.IsQueen then
			playQueen(effects, data, at, along)
			continue
		end
		local play = PLAY[data.Kind]
		if not play then continue end
		if data.Color then
			trexFx.Painted(data.Color, function()
				play(effects, data, at, along)
			end)
		else
			play(effects, data, at, along)
		end
	end

	for i = #effects.Fires, 1, -1 do
		local one = effects.Fires[i]
		local till = one.Data.Till
		if till and t >= till then
			EyeFire.Destroy(one.Fire)
			table.remove(effects.Fires, i)
			effects.WasFire = true
			continue
		end
		local head = skull or (if one.Way then stage * Track.FrameAt(one.Way, t) else nil)
		if not head then continue end
		EyeFire.Step(one.Fire, math.max(dt, 1e-4), head, lens, one.Data.Surge or 0)
		-- How much of the black it stands behind him is left: a scene that goes on after the eye lets the place back in.
		local curtain = one.Curtain
		if curtain then one.Fire.Curtain.Transparency = 1 - one.Fire.Dark * Track.At(curtain, t) end
	end
end

-- Whether his eyes write the light too (Light's `isForced`).
function Effects.HasFire(effects: TEffects): boolean
	-- One more frame after the last is out: it has put back the light it found.
	return #effects.Fires > 0 or effects.WasFire
end

function Effects.End(effects: TEffects)
	if effects.IsOver then return end
	effects.IsOver = true
	if effects.IsQueen then thrownPieces.Hush(false) end
	if effects.Thin then burstLayers.SetThin(nil) end
	if effects.FloorColor then trexFx.SetFloorColor(nil) end
	if effects.IsFlat then
		effects.IsFlat = false
		brokenFloor.KeepWhole(false)
	end
	for _, one in effects.Fires do
		EyeFire.Destroy(one.Fire)
	end
	table.clear(effects.Fires)
end

return Effects
