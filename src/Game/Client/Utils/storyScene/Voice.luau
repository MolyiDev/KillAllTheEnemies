-- The Spider Queen's voice out of her mouth, and her eyes catching the light, as her scenes were filmed (`PLAY.Voice` and
-- `PLAY.Gleam` in Assets/cinematics/queen_story/stage.luau: change both; VFX.md 132).
--
-- The voice is a HOLLOW cone: twelve small jets stand round the way her mouth faces and lean out of it, so at a lens it is
-- turned to what they blow goes past on every side, and her face is read through the middle.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local Piece = require(script.Parent.Piece)
local Track = require(script.Parent.Track)
local Types = require(script.Parent.Types)

local Voice = {}

local SOFT = "rbxassetid://131076345923453"
-- Assets/cinematics/queen_story/gleam.png: sixteen frames of a star whose arms shoot out and draw in.
local GLEAM = "rbxassetid://124051082918647"

local Tune = table.freeze({
	JETS = 12,
	-- Over her brow (a jet leaning up this far) a share of what the others throw.
	BROW = 0.45,
	BROW_SHARE = 0.3,
	SHARE = 1.25,
	-- Of it all, by tier: under a voice of one particle at a time fxBudget thins nothing.
	TIERS = table.freeze({ 0.45, 0.7, 1 }),
	-- What flies is smaller as it nears the lens: this much of it gone by its end.
	SHRINK = 0.6,
})
-- Her screech's own layers (Effects.SpiderFx.Screech), sized for a lens near by: how many a second a jet, how big, how
-- fast, how wide, and how much of its life.
local LAYERS = table.freeze({
	{ Name = "Streak", Rate = 9, Size = 0.62, Fast = 0.62, Spread = 9, Life = 1 },
	{ Name = "Breath", Rate = 11, Size = 0.46, Fast = 0.62, Spread = 13, Life = 0.8 },
	{ Name = "Spit", Rate = 6, Size = 0.62, Fast = 0.7, Spread = 15, Life = 0.8 },
	{ Name = "Shreds", Rate = 1.3, Size = 0.55, Fast = 0.9, Spread = 14, Life = 0.8 },
})

type TJet = { Emitter: ParticleEmitter, Rate: number, Owed: number }
type TVoice = { Data: Types.TVoice, Way: Track.TTrack, Mouth: Part, Jets: { TJet } }
type TGleam = {
	Data: Types.TGleam,
	Way: Track.TTrack,
	Part: Part,
	Stars: { { Emitter: ParticleEmitter, Count: number } },
	IsLit: boolean,
	IsOver: boolean,
}
export type TVoices = { Voices: { TVoice }, Gleams: { TGleam }, Stage: CFrame, IsOn: boolean }

-- One layer of her screech for a voice of size `big`.
local function newJet(template: ParticleEmitter, look: typeof(LAYERS[1]), big: number, at: Attachment): ParticleEmitter
	local emitter = template:Clone()
	local keys = {}
	for i, key in emitter.Size.Keypoints do
		local scale = look.Size * big * (1 - Tune.SHRINK * key.Time)
		keys[i] = NumberSequenceKeypoint.new(key.Time, key.Value * scale, key.Envelope * scale)
	end
	emitter.Size = NumberSequence.new(keys)
	if look.Life ~= 1 then
		emitter.Lifetime = NumberRange.new(emitter.Lifetime.Min * look.Life, emitter.Lifetime.Max * look.Life)
	end
	local fast = look.Fast * (0.7 + 0.3 * big)
	emitter.Speed = NumberRange.new(emitter.Speed.Min * fast, emitter.Speed.Max * fast)
	emitter.SpreadAngle = Vector2.new(look.Spread, look.Spread)
	emitter.Enabled = false
	emitter.Parent = at
	return emitter
end

local function newVoice(data: Types.TVoice, kit: Instance, holder: Folder, pace: () -> ()): TVoice
	local mouth = Piece.Unseen("Voice", Vector3.one * 0.2, holder)
	local voice: TVoice = { Data = data, Way = Track.Read(data.Way), Mouth = mouth, Jets = {} }
	local tier = Tune.TIERS[GraphicsQualityController.Tier()]
	for i = 1, Tune.JETS do
		-- Round the mouth's way from straight up, over her brow. Its frame's -Z is that way, so all twelve are laid once.
		local round = (i - 0.5) / Tune.JETS * 2 * math.pi
		local lean = math.rad(if i % 2 == 0 then data.Open[1] else data.Open[2])
		local out = Vector3.new(math.sin(round) * math.sin(lean), math.cos(round) * math.sin(lean), -math.cos(lean))
		local at = Instance.new("Attachment")
		at.Name = "Jet"
		at.CFrame = CFrame.fromMatrix(out * data.Clear, out:Cross(Vector3.yAxis).Unit, out)
		at.Parent = mouth
		local share = (if math.cos(round) > Tune.BROW then Tune.BROW_SHARE else Tune.SHARE) * data.Rate * tier
		for _, look in LAYERS do
			local template = kit:FindFirstChild(look.Name)
			if not template or not template:IsA("ParticleEmitter") then continue end
			table.insert(voice.Jets, {
				Emitter = newJet(template, look, data.Size, at),
				Rate = look.Rate * share,
				Owed = i / Tune.JETS,
			})
		end
		pace()
	end
	return voice
end

local function newStar(
	texture: string,
	size: number,
	life: NumberRange,
	color: Color3,
	bright: number,
	front: number,
	part: Part
)
	local star = Instance.new("ParticleEmitter")
	star.Texture, star.Lifetime, star.Color = texture, life, ColorSequence.new(color)
	star.Size, star.Speed = NumberSequence.new(size), NumberRange.new(0)
	star.Rate, star.Enabled = 0, false
	star.LightEmission, star.LightInfluence, star.Brightness, star.ZOffset = 1, 0, bright, front
	star.Rotation, star.LockedToPart = NumberRange.new(0), true
	if texture == GLEAM then
		star.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		star.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		star.Transparency = NumberSequence.new(0)
	else
		star.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.75),
			NumberSequenceKeypoint.new(0.18, 0.35),
			NumberSequenceKeypoint.new(0.5, 0.7),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
	star.Parent = part
	return star
end

local function newGleam(data: Types.TGleam, holder: Folder): TGleam
	local part = Piece.Unseen("Gleam", Vector3.one * 0.1, holder)
	local big, long, front, tint = data.Size, data.Seconds, data.Front, data.Tint
	local life = NumberRange.new(long)
	local stars = {
		{ Emitter = newStar(SOFT, big * 0.75, life, tint, 1, front, part), Count = 1 },
		{ Emitter = newStar(GLEAM, big * 1.2, life, tint, 1.2, front + 0.1, part), Count = 1 },
		{ Emitter = newStar(GLEAM, big, NumberRange.new(long * 0.9), data.Heart, 2.2, front + 0.2, part), Count = 1 },
	}
	if data.Sparks > 0 then
		local small = newStar(GLEAM, big * 0.22, NumberRange.new(long * 0.5, long * 1.1), tint, 2, front + 0.3, part)
		small.LockedToPart = false
		small.Speed, small.Drag = NumberRange.new(big * 1.2, big * 3), 4
		small.SpreadAngle = Vector2.new(180, 180)
		table.insert(stars, { Emitter = small, Count = data.Sparks })
	end
	return { Data = data, Way = Track.Read(data.Way), Part = part, Stars = stars, IsLit = false, IsOver = false }
end

function Voice.New(data: Types.TScene, holder: Folder, pace: () -> ()): TVoices
	local voices: TVoices = { Voices = {}, Gleams = {}, Stage = CFrame.identity, IsOn = false }
	if data.Voices then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		local kit = if effects then effects:FindFirstChild("SpiderFx") else nil
		local screech = if kit then kit:FindFirstChild("Screech") else nil
		if not screech then warn("[storyScene] no Effects.SpiderFx.Screech: her voice is not drawn") end
		for _, one in if screech then data.Voices else {} do
			table.insert(voices.Voices, newVoice(one, screech :: Instance, holder, pace))
		end
	end
	for _, one in data.Gleams or {} do
		table.insert(voices.Gleams, newGleam(one, holder))
		pace()
	end
	return voices
end

function Voice.Begin(voices: TVoices, stage: CFrame, _: number)
	voices.Stage = stage
	voices.IsOn = true
end

local function stepVoice(voice: TVoice, stage: CFrame, t: number, dt: number)
	local data, way = voice.Data, voice.Way
	if t < data.T or t >= data.Till then return end
	local at = stage * Track.VectorAt(way, t, 1)
	voice.Mouth.CFrame = CFrame.lookAlong(at, stage:VectorToWorldSpace(Track.VectorAt(way, t, 4)))
	local owed = Track.At(way, t, 7) * dt
	for _, jet in voice.Jets do
		local total = jet.Owed + jet.Rate * owed
		local count = math.floor(total)
		jet.Owed = total - count
		if count > 0 then fxBudget.Emit(jet.Emitter, count, at) end
	end
end

local function stepGleam(gleam: TGleam, stage: CFrame, t: number)
	local data = gleam.Data
	if gleam.IsOver or t < data.T then return end
	if t >= data.T + data.Seconds then
		gleam.IsOver = true
		return
	end
	gleam.Part.CFrame = CFrame.new(stage * Track.VectorAt(gleam.Way, t, 1))
	if gleam.IsLit then return end
	gleam.IsLit = true
	-- Three stars and a few sparks, and the moment itself: never through the budget, which would thin it for its distance.
	for _, star in gleam.Stars do
		fxBudget.Throw(star.Emitter, star.Count)
	end
end

function Voice.Step(voices: TVoices, t: number, dt: number)
	if not voices.IsOn then return end
	for _, voice in voices.Voices do
		stepVoice(voice, voices.Stage, t, dt)
	end
	for _, gleam in voices.Gleams do
		stepGleam(gleam, voices.Stage, t)
	end
end

function Voice.End(voices: TVoices)
	if not voices.IsOn then return end
	voices.IsOn = false
	for _, voice in voices.Voices do
		for _, jet in voice.Jets do
			jet.Emitter:Clear()
		end
	end
	for _, gleam in voices.Gleams do
		for _, star in gleam.Stars do
			star.Emitter:Clear()
		end
	end
end

return Voice
