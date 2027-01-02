-- A giant's death as a scene (Shared's giantScenes.Fall), on his own body: his Death clip on the scene's clock, slowed where there is something to see, the lens, the
-- bars and the word it leaves. Whoever plays it says where he stands, and gets the view back under the black at its end; what is drawn of him is the giant's own.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local MusicController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.MusicController)
local CutsceneController = require(script.Parent.Parent.Controllers.CutsceneController)
local EnemiesController = require(script.Parent.Parent.Controllers.EnemiesController)
local MatchController = require(script.Parent.Parent.Controllers.MatchController)
local coreLava = require(script.Parent.coreLava)
local giantAfter = require(script.Parent.giantAfter)
local giantLens = require(script.Parent.giantLens)
local NameCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.NameCard)
local giantScenes = require(ReplicatedStorage.Shared.Utils.giantScenes)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local giantEnding = {}

local Tune = table.freeze({
	-- The sound of the lava going back: 8 dB under itself till the scene lets it up (TideAt), and then in so many seconds.
	TIDE_UNDER = 0.4,
	TIDE_UP = 0.6,
	BARS = 0.125,
	BARS_SECONDS = 0.5,
	FADE_OUT = 0.7,
	SKIP_FADE = 0.3,
	-- Its black stays this long past its last picture (StoryScenesCore's): what it leaves rings on. Skipped, it does not.
	RING = 1.8,
	BED_STEPS = 48,
	-- The music, as every story scene has it (StoryScenesController): down as it begins, and back only once its black has rung out.
	MUSIC_DUCK = 0.2,
	MUSIC_DOWN = 0.6,
	MUSIC_UP = 2.5,
	-- The word's paint: white to cream over a warm line, as the T-Rex's.
	GLOW = Color3.fromRGB(255, 214, 120),
})

export type TOptions = {
	-- Where he stands, turned the way he falls.
	Frame: CFrame,
	InstanceId: number,
	Bone: (name: string) -> CFrame?,
	Bodies: { giantLens.TBody },
	-- os.clock it began at, for everybody.
	StartedAt: number,
	-- He comes down: what lies under him goes with him.
	OnFall: () -> (),
	OnEnded: () -> (),
}
type TPlaying = {
	Scene: giantScenes.TScene,
	Options: TOptions,
	Lens: giantLens.TLens,
	Track: AnimationTrack?,
	Pace: number,
	HasFallen: boolean,
	IsTideUp: boolean,
	SkippedAt: number?,
	Bed: { Sound: Sound, Volume: number }?,
	IsBedDone: boolean,
	Gui: ScreenGui,
	Bars: { Frame },
	Black: Frame,
	Card: NameCard.TCard?,
	After: giantAfter.TAfter?,
}
local playing: TPlaying? = nil

local function newFrame(name: string, zIndex: number, parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = Color3.new(0, 0, 0)
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	frame.Parent = parent
	return frame
end

-- How fast it goes now, for what he throws.
function giantEnding.Pace(): number
	local now = playing
	return if now then now.Pace else 1
end

function giantEnding.IsPlaying(): boolean
	return playing ~= nil
end

-- Where he stands in it, turned as the scene turns him: his fight's own turn is not his any more, and whatever else hangs on him goes by this.
function giantEnding.Stage(): CFrame?
	local now = playing
	return if now then now.Options.Frame else nil
end

-- What is heard of the place under what he leaves, at `clock`: `out` of it gone (1 all).
local function stepBed(now: TPlaying, clock: number, out: number)
	local data = now.Scene.Bed
	if not data or clock < data.At then return end
	if data.Map and data.Map ~= MatchController.MapName then return end
	if not now.IsBedDone then
		now.IsBedDone = true
		local sound = SoundsCore.PlayFlatNamed(data.Group, data.Name)
		if sound then
			sound.TimePosition = data.From or 0
			now.Bed = { Sound = sound, Volume = sound.Volume }
		end
	end
	local bed = now.Bed
	if not bed then return end
	local share = math.clamp((clock - data.At) / data.In, 0, 1) * (1 - out)
	local volume = bed.Volume * math.round(share * Tune.BED_STEPS) / Tune.BED_STEPS
	if math.abs(bed.Sound.Volume - volume) > 1e-4 then bed.Sound.Volume = volume end
end

local function finish(now: TPlaying)
	if playing ~= now then return end
	playing = nil
	if not now.IsTideUp then coreLava.Hush(1, Tune.TIDE_UP) end
	giantLens.Release(now.Lens)
	if now.After then giantAfter.Release(now.After) end
	if now.Bed then now.Bed.Sound:Destroy() end
	if now.Card then now.Card.Destroy() end
	now.Gui:Destroy()
	MusicController.Duck(1, Tune.MUSIC_UP)
	CameraController.Script(nil)
	CutsceneController.End()
	now.Options.OnEnded()
end

local function step(dt: number): (CFrame, number)
	local now = playing :: TPlaying
	local scene = now.Scene
	local real = os.clock() - now.Options.StartedAt
	local clock, pace = giantScenes.Clock(scene, real)
	local isPaceNew = now.Pace ~= pace
	now.Pace = pace
	local track = now.Track
	if track then
		if isPaceNew then track:AdjustSpeed(pace) end
		if math.abs(track.TimePosition - clock) > 0.06 and clock < track.Length then track.TimePosition = clock end
	end

	local skippedAt = now.SkippedAt
	if not skippedAt then
		if scene.TideAt and clock >= scene.TideAt and not now.IsTideUp then
			now.IsTideUp = true
			coreLava.Hush(1, Tune.TIDE_UP)
		end
		if scene.Falls and clock >= scene.Falls and not now.HasFallen then
			now.HasFallen = true
			now.Options.OnFall()
		end
	end

	local u = math.min(real / Tune.BARS_SECONDS, 1)
	local bar = UDim2.fromScale(1, Tune.BARS * (1 - (1 - u) ^ 3))
	now.Bars[1].Size, now.Bars[2].Size = bar, bar
	local card = now.Card
	if card then
		local out = scene.TitleOut or math.huge
		card.Step(clock - scene.TitleAt, if clock > out then clock - out else nil)
	end
	local fade = math.clamp(1 - (scene.Seconds - clock) / Tune.FADE_OUT, 0, 1)
	if skippedAt then fade = math.max(fade, math.clamp((os.clock() - skippedAt) / Tune.SKIP_FADE, 0, 1)) end
	now.Black.BackgroundTransparency = 1 - fade
	-- It rings on into the black, as every scene does; skipped, it goes with the picture.
	stepBed(now, clock, if skippedAt then fade else math.clamp((clock - scene.Seconds) / Tune.RING, 0, 1))
	local after = now.After
	if after then giantAfter.Step(after, clock, real, pace, dt) end
	local frame, fov = giantLens.Step(now.Lens, clock, dt)
	if fade >= 1 and (skippedAt or clock >= scene.Seconds + Tune.RING) then task.defer(finish, now) end
	return frame, fov
end

-- Plays the death named `name` from now. False, and nothing changed, where there is none.
function giantEnding.Play(name: string, options: TOptions): boolean
	local scene = giantScenes.Fall[name]
	if not scene or playing then return false end
	local gui = Instance.new("ScreenGui")
	gui.Name = "GiantEnding"
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	local top, bottom, black = newFrame("Top", 8, gui), newFrame("Bottom", 8, gui), newFrame("Black", 10, gui)
	bottom.AnchorPoint, bottom.Position = Vector2.yAxis, UDim2.fromScale(0, 1)
	black.Size, black.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	local card: NameCard.TCard? = nil
	local word = scene.Word
	if word then
		local made = NameCard.new("Impact", 7)
		made.Set(word.Name, word.Role, Tune.GLOW)
		made.Root.Parent = gui
		card = made
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	EnemiesController.Drive(options.InstanceId, function()
		return options.Frame
	end)
	playing = {
		Scene = scene,
		Options = options,
		Lens = giantLens.New(scene, options.Frame, options.Bone, options.InstanceId, options.Bodies),
		Track = EnemiesController.PlayClip(
			options.InstanceId,
			"Death",
			{ Fade = 0, IsUnscaled = true, Priority = Enum.AnimationPriority.Action4 }
		),
		Pace = 1,
		HasFallen = false,
		IsTideUp = false,
		SkippedAt = nil,
		Bed = nil,
		IsBedDone = false,
		Gui = gui,
		Bars = { top, bottom },
		Black = black,
		Card = card,
		After = giantAfter.New(scene, options.Frame, options.Bone),
	}
	-- The lava going back is under what he has left to say.
	if scene.TideAt then coreLava.Hush(Tune.TIDE_UNDER, 0) end
	MusicController.Duck(Tune.MUSIC_DUCK, Tune.MUSIC_DOWN)
	CameraController.Script(step)
	CutsceneController.Begin(function(): number
		return top.Size.Y.Scale
	end)
	return true
end

-- The squad skips it: black, and its end.
function giantEnding.Skip()
	local now = playing
	if now and not now.SkippedAt then now.SkippedAt = os.clock() end
end

-- Put away at once: whatever takes the camera next takes its step with it, and it would never reach its own end.
function giantEnding.Cut()
	local now = playing
	if now then finish(now) end
end

return giantEnding
