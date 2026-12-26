-- What the emotes throw and how they sound: the dap's hands, its drawn frames, its blasts (Utils/dapFx draws them), and
-- what each view feels of them. Every client shows every dap; the lens's push is the two's own.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local Bodies = require(script.Parent.Bodies)
local Types = require(script.Parent.Types)
-- Through PlayerScripts, the copies that run (HudController's note on ProfileController).
local GlobalClient = Players.LocalPlayer.PlayerScripts.GlobalClient
local CameraController = require(GlobalClient.Controllers.CameraController)
local MusicController = require(GlobalClient.Controllers.MusicController)
local emoteFx = require(GlobalClient.Utils.emoteFx)
local danceFx = require(GlobalClient.Utils.danceFx)
local dapFx = require(GlobalClient.Utils.dapFx)
local dapRays = require(GlobalClient.Utils.dapRays)
local fovPunch = require(GlobalClient.Utils.fovPunch)
local warmAssets = require(GlobalClient.Utils.warmAssets)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local EDapLuck = require(ReplicatedStorage.Types.Enums.EDapLuck)
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)

local Show = {}

local UP = Vector3.yAxis

-- What is heard of a pair, and when: the bank's group and name, seconds from the slap on the pair's own clock (a cue
-- starts before its beat by what leads up to it), flat for what is the whole server's. A lucky dap has a slap of its
-- own as long as its ink frames in place of the plain one's, whose boom would come before the blast; its Blow and Clap
-- come with the blast.
type TCue = { Group: string, Name: string, At: number, IsFlat: boolean? }
local function cue(name: string, at: number, isFlat: boolean?): TCue
	return table.freeze({ Group = "Emotes", Name = name, At = at, IsFlat = isFlat })
end
local WIND: TCue = table.freeze({ Group = "BravoHome", Name = "WindUp", At = -0.64 })
local SLAP: TCue = table.freeze({ Group = "BravoHome", Name = "Dap", At = -0.02 })
local GRIP: TCue = table.freeze({ Group = "BravoHome", Name = "Grip", At = 0.33 })
local CUES: { [number]: { TCue } } = table.freeze({
	[EDapLuck.Plain] = { WIND, SLAP, GRIP },
	[EDapLuck.Super] = { WIND, cue("FireSuper", -0.55), cue("SlapSuper", 0, true), GRIP },
	[EDapLuck.Mega] = { WIND, cue("FireMega", -0.55), cue("SlapMega", 0, true), GRIP },
})
local BLOWS: { [number]: string } = table.freeze({ [EDapLuck.Super] = "BlastSuper", [EDapLuck.Mega] = "BlastMega" })
-- Of one go of rock, paper, scissors, from its start: three shakes and the hands shown; and a draw after them.
local GO = table.freeze({ cue("Shake1", -0.07), cue("Shake2", 0.285), cue("Shake3", 0.655), cue("Shown", 1.12) })
local DRAW = 1.26

local Tune = table.freeze({
	-- The hands meet this far over the middle of the two.
	HIGH = 1.15,
	-- What a hand leaves in the air begins this long before the slap.
	TRAIL = 0.55,
	-- (the pair's clock, from the end of the drawn frames) the grip's pull and the hands letting go.
	PULL = 0.56,
	LET_GO = 0.94,
	-- Rock, paper, scissors: how far into a go both hands are held out for all to see, and after the last one the winner's
	-- is up.
	SHOWN = 1.12,
	WON = 0.4,
	-- Its cue starts this much before the hand is up. A dap that misses is heard from here, and a wave from this far
	-- into it.
	WON_LEAD = 0.07,
	MISSED = -0.1,
	WAVES = 0.25,
	-- One that long ago is not heard late.
	STALE = 0.25,
	-- Shakes: magnitude, seconds.
	SHAKE = table.freeze({
		Slap = { 1.1, 0.4 },
		Pull = { 0.4, 0.2 },
		Super = { 3.4, 0.6 },
		Mega = { 4.4, 0.75 },
		Clap = { 3.2, 0.7 },
		Rumble = { 1.1, 1 },
	}),
	SWINGS = 5,
	-- Felt whole at the blast, FELT_LEAST of it this far off.
	FELT_STUDS = 160,
	FELT_LEAST = 0.35,
	-- The lens pushed in by a plain one, thrown back by a lucky one: degrees, seconds.
	PUSH = table.freeze({ -7, 0.32 }),
	THROWN = table.freeze({ [EDapLuck.Super] = { 8, 0.5 }, [EDapLuck.Mega] = { 13, 0.8 } }),
	-- The music down to this for a lucky one, from before its hands meet, and back up.
	DUCK = 0.25,
	DUCK_IN = 0.35,
	DUCK_BACK = 2.2,
	DUCK_SECONDS = table.freeze({ [EDapLuck.Super] = 1.6, [EDapLuck.Mega] = 3.4 }),
})

-- A pair's own: each one's arm, how many of its cues have played, and which moments have gone by.
type TPairShow = {
	ArmOne: BasePart?,
	ArmTwo: BasePart?,
	-- What it has to be heard, in order, and how much of it has been.
	Cues: { TCue },
	Cued: number,
	IsMissHeard: boolean,
	HasMet: boolean,
	HasPulled: boolean,
	HasLetGo: boolean,
	At: Vector3,
	-- Rock, paper, scissors: how many of its goes have been marked.
	Marked: number,
}
local shown: { [Types.TPair]: TPairShow } = {}
local dances: { [Types.TPlaying]: emoteFx.TDance } = {}
-- When the music comes back up (os.clock), 0 while it is not held down.
local musicBackAt = 0

local function armOf(model: Model?): BasePart?
	local arm = if model then model:FindFirstChild("Left Arm") else nil
	return if arm and arm:IsA("BasePart") then arm else nil
end

-- `player`'s palm this very frame, or of a body that is not acted (far off) the end of its arm as it was last drawn.
local function palmOf(player: Player, arm: BasePart?): Vector3?
	local palm = Bodies.PalmOf(player)
	if palm then return palm end
	return if arm and arm.Parent then arm.CFrame * Vector3.new(0, -arm.Size.Y / 2, 0) else nil
end

local function shake(at: Vector3, preset: { number }, isWhole: boolean)
	local camera = Workspace.CurrentCamera
	local near = 1 - math.clamp((camera.CFrame.Position - at).Magnitude / Tune.FELT_STUDS, 0, 1)
	local felt = if isWhole then Tune.FELT_LEAST + (1 - Tune.FELT_LEAST) * near else near ^ 4
	if felt < 0.05 then return end
	CameraController.Shake(preset[1] * felt, 4 * preset[2] / Tune.SWINGS, preset[2])
end

-- The setting that takes the shake off takes the lens's jolts too.
local function punch(degrees: number, seconds: number)
	if CameraController.ShakeMultiplier > 0 then fovPunch.Punch(degrees, seconds) end
end

-- Silent while the place's sounds have no such cue.
local function play(heard: TCue, at: Vector3)
	if heard.IsFlat then
		SoundsCore.PlayFlatNamed(heard.Group, heard.Name)
	else
		SoundsCore.PlayWorldNamed(heard.Group, heard.Name, at)
	end
end

-- What emoteFx and danceFx ask for.
local function playEmote(name: string, at: Vector3, volume: number?, speed: number?)
	local _, sound = SoundsCore.PlayWorldNamed("Emotes", name, at, volume)
	if sound and speed then
		sound.PlaybackSpeed *= speed
	end
end

local function chestOf(player: Player): Vector3?
	local character = player.Character
	local root = if character then character.PrimaryPart else nil
	return if root then root.Position else nil
end

-- What a pair is heard doing, from the first of it to the last.
local function cuesOf(pair: Types.TPair): { TCue }
	if pair.Emote.Id == EEmotesIds.Dap then return CUES[pair.Luck] end
	local throws = pair.Throws
	local goes = #throws // 2
	local cues: { TCue } = {}
	for go = 1, goes do
		local from = (go - 1) * EmotesCore.THROW_SECONDS
		for _, one in GO do
			table.insert(cues, cue(one.Name, from + one.At))
		end
		if go < goes then table.insert(cues, cue("Draw", from + DRAW)) end
	end
	-- Whoever lost hears that they did; everybody else, that somebody won.
	local winner = EmotesCore.WinnerOf(throws[#throws - 1], throws[#throws])
	local loser = if winner == 1 then pair.Two elseif winner == 2 then pair.One else nil
	local isLost = loser == Players.LocalPlayer
	local over = goes * EmotesCore.THROW_SECONDS + Tune.WON
	table.insert(cues, if isLost then cue("Lost", over, true) else cue("Won", over - Tune.WON_LEAD))

	return cues
end

local function isDap(emoteId: number): boolean
	return emoteId == EEmotesIds.Dap
end

-- The drawn frames last a twentieth of a second: asked for only then, their pictures come after they are gone.
local function fetch()
	local pictures = {}
	for _, art in { emoteFx.Art, danceFx.Art } :: { { [string]: string } } do
		for _, picture in art do
			table.insert(pictures, picture)
		end
	end
	-- Heard before it is wanted: a sound's first play is late.
	local sounds: { Instance } = {}
	local bank = ReplicatedStorage:FindFirstChild("Sounds")
	local own, home = bank and bank:FindFirstChild("Emotes"), bank and bank:FindFirstChild("BravoHome")
	if own then table.insert(sounds, own) end
	for _, one in { WIND, SLAP, GRIP } do
		local found = if home then home:FindFirstChild(one.Name) else nil
		if found then table.insert(sounds, found) end
	end
	warmAssets.Set("Dap", dapRays.Templates(), {}, pictures, nil, sounds)
end

-- Once, as the place starts.
function Show.Build()
	LoadingGate.OnLifted(fetch)
end

function Show.Start(held: Types.TPlaying)
	local dance = held.Emote.Dance
	if dance then
		if danceFx.Has(dance) then
			danceFx.Warm(dance)
		else
			emoteFx.Warm(dance)
		end
		dances[held] = {}
	end
	-- A hand held out, for whichever of the two; one come upon half way is not heard.
	if held.Emote.Kind == "Pair" and held.Clock < Tune.STALE and not held.Pair then
		local at = chestOf(held.Player)
		if at then playEmote("Hand", at) end
	end
	if not isDap(held.Emote.Id) then return end
	fetch()
	dapFx.Warm(EDapLuck.Plain)
end

function Show.Step(held: Types.TPlaying, dt: number)
	local dance = dances[held]
	local dancer = if dance then Bodies.DanceOf(held.Player) else nil
	if dance and dancer then
		if danceFx.Has(dancer.Name) then
			danceFx.Step(dance :: any, dancer, dt, playEmote)
		else
			emoteFx.Step(dance, dancer, dt, playEmote)
		end
	end
	local clock = held.Clock
	if held.Emote.Id == EEmotesIds.Wave and clock >= Tune.WAVES and clock - dt < Tune.WAVES then
		local at = chestOf(held.Player)
		if at then playEmote("Wave", at) end
	end
end

function Show.End(held: Types.TPlaying)
	local dance = dances[held]
	if dance then danceFx.End(dance :: any) end
	dances[held] = nil
	if held.Pair then shown[held.Pair] = nil end
end

function Show.Meet(pair: Types.TPair)
	if isDap(pair.Emote.Id) then
		dapFx.Warm(pair.Luck)
	else
		emoteFx.Warm("RockPaperScissors")
	end
	shown[pair] = {
		ArmOne = armOf(pair.One.Character),
		ArmTwo = armOf(pair.Two.Character),
		Cues = cuesOf(pair),
		Cued = 0,
		IsMissHeard = false,
		HasMet = false,
		HasPulled = false,
		HasLetGo = false,
		At = pair.Middle + UP * Tune.HIGH,
		Marked = 0,
	}
end

local function onBeat(luck: number, isMine: boolean, name: string, at: Vector3)
	if name == "Clap" then
		SoundsCore.PlayFlatNamed("Emotes", "Clap")
		shake(at, Tune.SHAKE.Clap, true)
		return
	end
	if luck == EDapLuck.Plain then
		shake(at, Tune.SHAKE.Slap, false)
		if isMine then punch(Tune.PUSH[1], Tune.PUSH[2]) end
		return
	end
	-- Flat: it is the whole server's moment, as loud for whoever stands far from it.
	SoundsCore.PlayFlatNamed("Emotes", BLOWS[luck])
	shake(at, if luck == EDapLuck.Mega then Tune.SHAKE.Mega else Tune.SHAKE.Super, true)
	shake(at, Tune.SHAKE.Rumble, true)
	punch(Tune.THROWN[luck][1], Tune.THROWN[luck][2])
end

local function slap(pair: Types.TPair, show: TPairShow)
	local luck, isMine = pair.Luck, pair.IsMine
	dapFx.Meet({
		At = show.At,
		Way = pair.Way,
		Luck = luck,
		One = EmotesCore.COLOR_ONE,
		Two = EmotesCore.COLOR_TWO,
		IsMine = isMine,
		Beat = function(name: string, at: Vector3)
			onBeat(luck, isMine, name, at)
		end,
	})
end

-- Rock, paper, scissors: a mark on both hands as each go shows them, and one on the winner's.
local function stepThrows(pair: Types.TPair, show: TPairShow, since: number)
	local throws = pair.Throws
	local goes = #throws // 2
	if show.Marked > goes then return end
	local isWon = show.Marked == goes
	local due = if isWon
		then goes * EmotesCore.THROW_SECONDS + Tune.WON
		else show.Marked * EmotesCore.THROW_SECONDS + Tune.SHOWN
	if since < due then return end
	show.Marked += 1

	local one, two = palmOf(pair.One, show.ArmOne), palmOf(pair.Two, show.ArmTwo)
	if not isWon then
		if one then emoteFx.Shown(one, EmotesCore.COLOR_ONE) end
		if two then emoteFx.Shown(two, EmotesCore.COLOR_TWO) end
		return
	end
	local winner = EmotesCore.WinnerOf(throws[#throws - 1], throws[#throws])
	local palm = if winner == 1 then one elseif winner == 2 then two else nil
	local feet = Bodies.FeetOf(if winner == 1 then pair.One else pair.Two)
	if palm and feet then emoteFx.Won(palm, feet) end
end

-- The next of its cues, once it is due. Of one that misses only what comes before the hands would have met.
local function stepCues(show: TPairShow, since: number, isMiss: boolean)
	local next = show.Cues[show.Cued + 1]
	if not next or since < next.At then return end
	show.Cued += 1
	if since - next.At > Tune.STALE or (isMiss and next.At > Tune.MISSED) then return end
	play(next, show.At)
end

function Show.StepPair(pair: Types.TPair, dt: number)
	local show = shown[pair]
	if not show then return end
	local since = pair.Clock - pair.MeetsAt
	if not isDap(pair.Emote.Id) then
		stepCues(show, since, false)
		stepThrows(pair, show, since)
		return
	end
	-- A lucky one has gone off on the server whether or not they touched: it keeps all of its show.
	local isMiss = pair.Luck == EDapLuck.Plain and Bodies.IsMiss(pair)
	-- It moves when a wall stops one of them short.
	if not show.HasMet then show.At = Bodies.MeetOf(pair) end
	stepCues(show, since, isMiss)
	if isMiss and since >= Tune.MISSED and not show.IsMissHeard then
		show.IsMissHeard = true
		if since < 0 then playEmote("Miss", show.At) end
	end

	if since < 0 then
		if since < -Tune.TRAIL then return end
		local share = 1 + since / Tune.TRAIL
		local one, two = palmOf(pair.One, show.ArmOne), palmOf(pair.Two, show.ArmTwo)
		if one then dapFx.Hand(one, EmotesCore.COLOR_ONE, 1, pair.Luck, share, -since, dt) end
		if two then dapFx.Hand(two, EmotesCore.COLOR_TWO, 2, pair.Luck, share, -since, dt) end
		dapFx.Hush(show.At, pair.Luck, -since, dt)
		if pair.Luck ~= EDapLuck.Plain and musicBackAt == 0 then
			musicBackAt = os.clock() - since + Tune.DUCK_SECONDS[pair.Luck]
			MusicController.Duck(Tune.DUCK, Tune.DUCK_IN)
		end
		return
	end
	if not show.HasMet then
		show.HasMet = true
		if not isMiss then
			slap(pair, show)
			return
		end
		local one, two = palmOf(pair.One, show.ArmOne), palmOf(pair.Two, show.ArmTwo)
		if one then dapFx.Air(one, pair.Way) end
		if two then dapFx.Air(two, -pair.Way) end
		return
	end
	if isMiss then return end

	local after = since - EmotesCore.INK
	if after >= Tune.PULL and not show.HasPulled then
		show.HasPulled = true
		dapFx.Wink(show.At, pair.Way, EmotesCore.COLOR_ONE, EmotesCore.COLOR_TWO)
		shake(show.At, Tune.SHAKE.Pull, false)
	end
	if after >= Tune.LET_GO and not show.HasLetGo then
		show.HasLetGo = true
		dapFx.LetGo(show.At + UP * 0.6)
	end
end

-- Once a frame in real seconds, emotes or none, and in a held match too: what a dap threw outlives the pair.
function Show.Update(dt: number)
	dapFx.Step(dt)
	danceFx.Update(dt)
	if musicBackAt > 0 and os.clock() >= musicBackAt then
		musicBackAt = 0
		MusicController.Duck(1, Tune.DUCK_BACK)
	end
end

return Show
