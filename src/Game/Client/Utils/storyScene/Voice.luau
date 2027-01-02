-- The Spider Queen's voice out of her mouth, and her eyes catching the light, as her scenes were filmed (`PLAY.Voice` and
-- `PLAY.Gleam` in Assets/cinematics/queen_story/stage.luau: change both; VFX.md 132).
--
-- The voice is a HOLLOW cone: twelve small jets stand round the way her mouth faces and lean out of it, so at a lens it is
-- turned to what they blow goes past on every side, and her face is read through the middle.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Gleam = require(script.Parent.Gleam)
local Jets = require(script.Parent.Jets)
local Piece = require(script.Parent.Piece)
local Track = require(script.Parent.Track)
local Types = require(script.Parent.Types)

local Voice = {}

type TVoice = { Data: Types.TVoice, Way: Track.TTrack, Blown: Jets.TJets }
type TGleam = {
	Data: Types.TGleam,
	Way: Track.TTrack,
	Part: Part,
	Stars: Gleam.TStars,
	IsLit: boolean,
	IsOver: boolean,
}
export type TVoices = { Voices: { TVoice }, Gleams: { TGleam }, Stage: CFrame, IsOn: boolean }

local function newVoice(data: Types.TVoice, kit: Instance, holder: Folder, pace: () -> ()): TVoice
	return { Data = data, Way = Track.Read(data.Way), Blown = Jets.New(data, kit, holder, pace) }
end

local function newGleam(data: Types.TGleam, holder: Folder): TGleam
	local part = Piece.Unseen("Gleam", Vector3.one * 0.1, holder)
	local stars = Gleam.New(part, data)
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
	Jets.Step(voice.Blown, at, stage:VectorToWorldSpace(Track.VectorAt(way, t, 4)), Track.At(way, t, 7), dt)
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
	Gleam.Light(gleam.Stars)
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
		Jets.Clear(voice.Blown)
	end
	for _, gleam in voices.Gleams do
		for _, star in gleam.Stars do
			star.Emitter:Clear()
		end
	end
end

return Voice
