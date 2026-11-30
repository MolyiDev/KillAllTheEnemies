-- A gun glowing hotter the longer it fires, and a minigun's barrels turning while it does. The heat is every gun's:
-- the model's SurfaceAppearances carry an emissive mask over the front of the barrel, and each shot raises their
-- EmissiveStrength; once the shots stop it cools. The turn is the `Spin` Weld buildGunTool leaves on the Handle of a
-- gun whose model has a `Spin` Model: each shot spins it up, and it coasts down after. A gun is also spun, cold,
-- while its holder holds the aim (`Drive`: the local player's from the button, everybody else's from
-- Weapons.Focused). A picture and its sounds only, written on this client for every gun it sees fire or aimed: the
-- barrels' start, loop and stop (TGun.SpinSound), riding the gun's Handle. The first-person copy reads the same
-- state (`Get`).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TData = require(ReplicatedStorage.Types.TData)

local gunSpin = {}

gunSpin.Tune = table.freeze({
	-- Degrees a second at full speed. Six barrels repeat every 60 degrees, so a frame must turn well under 30 or the
	-- eye reads them going backwards: 900 is 15 a frame at 60 fps.
	TOP_SPEED_DEG = 900,
	-- Seconds from rest to full speed, and from full speed back to rest once the shots stop.
	SPIN_UP_SECONDS = 0.3,
	SPIN_DOWN_SECONDS = 1.1,
	-- A shot (or a frame of held aim) keeps the barrels driven this long: past the gun's interval, so a stream never
	-- lets them coast.
	DRIVE_SECONDS = 0.15,
	-- Seconds of a gun's steady fire to the hottest: a shot adds its FireInterval's share of them (80 shots of the
	-- Minigun's stream, 6 of a shotgun's).
	HEAT_SECONDS = 4,
	-- After the last shot the heat holds this long, or COOL_DELAY_SHOTS of the gun's FireInterval when that is
	-- longer (a slow gun does not cool between its own shots), then halves every COOL_HALF_LIFE seconds.
	COOL_DELAY_SECONDS = 0.35,
	COOL_DELAY_SHOTS = 1.5,
	COOL_HALF_LIFE = 0.9,
	-- EmissiveStrength at full heat, and the curve to it: little glow for a short burst, red fast in a long one.
	MAX_STRENGTH = 18,
	STRENGTH_POWER = 1.8,
	-- A strength change smaller than this is not written (a write re-renders the surface).
	STRENGTH_STEP = 0.05,
	-- The spin's start is baked to reach full speed in SPIN_UP_SECONDS and fades out under the loop, which comes in
	-- then. A voice cut short (the start or loop let go, the stop driven again) fades out over this, never stops dead.
	SOUND_CUT_SECONDS = 0.06,
})

local Tune = gunSpin.Tune
local TOP_SPEED = math.rad(Tune.TOP_SPEED_DEG)
local SOUND_GROUP = "Guns"

type TSpinSounds = { Start: Sound, Loop: Sound, Stop: Sound }

type TSpin = {
	Weld: Weld?,
	-- Read once, when the gun first fires: a C0 read later may be mid-turn.
	Rest: CFrame,
	Surfaces: { SurfaceAppearance },
	HeatPerShot: number,
	CoolDelay: number,
	Angle: number,
	Speed: number,
	Heat: number,
	Strength: number,
	-- os.clock of the last shot (its heat), and of the last shot or held aim (its drive).
	ShotAt: number,
	DrivenAt: number,
	SteppedAt: number,
	IsActive: boolean,
	Handle: BasePart?,
	Sounds: TSpinSounds?,
	-- The barrels' sound has started and not been let go.
	IsSounding: boolean,
	LoopAt: number,
	StartVoice: Sound?,
	LoopVoice: Sound?,
	StopVoice: Sound?,
}

-- false: a gun already looked at that has neither a spinning piece nor a surface to heat
local spins: { [Tool]: TSpin | false } = {}
local active: { TSpin } = {}
-- Voices cut short, fading out (SOUND_CUT_SECONDS) and then destroyed.
local fading: { { Sound: Sound, From: number, At: number } } = {}

-- The gun's spin cues, or nil when it names none or the bank lacks one.
local function findSounds(gun: TData.TGun?): TSpinSounds?
	if not (gun and gun.SpinSound) then return nil end

	local group = `{SOUND_GROUP}.{gun.SpinSound}`
	local start = SoundsCore.FindNamed(group, "Start")
	local loop = SoundsCore.FindNamed(group, "Loop")
	local stop = SoundsCore.FindNamed(group, "Stop")
	if not (start and loop and stop) then return nil end
	return { Start = start, Loop = loop, Stop = stop }
end

local function find(tool: Tool): TSpin | false
	local handle = tool:FindFirstChild("Handle")
	local found = if handle then handle:FindFirstChild("Spin") else nil
	local weld = if found and found:IsA("Weld") then found else nil
	local model = tool:FindFirstChild("Model")
	-- Only a surface with a mask can glow: writing one without (a minigun's body) re-renders it for nothing.
	local surfaces = {}
	if model then
		for _, item in model:GetDescendants() do
			if item:IsA("SurfaceAppearance") and item.EmissiveMaskContent ~= Content.none then
				surfaces[#surfaces + 1] = item
			end
		end
	end
	if not weld and #surfaces == 0 then return false end

	local gun = GunsCore.FromToolName(tool.Name)
	local interval = if gun then gun.FireInterval else 0
	return {
		Weld = weld,
		Rest = if weld then weld.C0 else CFrame.identity,
		Surfaces = surfaces,
		HeatPerShot = math.max(interval, 0.01) / Tune.HEAT_SECONDS,
		CoolDelay = math.max(Tune.COOL_DELAY_SECONDS, interval * Tune.COOL_DELAY_SHOTS),
		Angle = 0,
		Speed = 0,
		Heat = 0,
		Strength = 0,
		ShotAt = 0,
		DrivenAt = 0,
		SteppedAt = 0,
		IsActive = false,
		Handle = if handle and handle:IsA("BasePart") then handle else nil,
		Sounds = findSounds(gun),
		IsSounding = false,
		LoopAt = 0,
	}
end

-- The turn (radians) of `tool`'s spinning piece and its glow (EmissiveStrength) now, for a copy drawn elsewhere.
function gunSpin.Get(tool: Tool): (number, number)
	local spin = spins[tool]
	if not spin then return 0, 0 end
	return spin.Angle, spin.Strength
end

-- `tool`'s spin and heat, looked for once.
local function spinOf(tool: Tool): TSpin?
	local spin = spins[tool]
	if spin == nil then
		spin = find(tool)
		spins[tool] = spin
		tool.Destroying:Once(function()
			spins[tool] = nil
		end)
	end

	return spin or nil
end

-- Stepped from now until it is still and cold again.
local function wake(spin: TSpin, now: number)
	if spin.IsActive then return end
	spin.IsActive = true
	spin.SteppedAt = now
	active[#active + 1] = spin
end

-- A shot: the gun takes its heat, and barrels that turn are driven.
function gunSpin.Kick(tool: Tool)
	local spin = spinOf(tool)
	if not spin then return end

	local now = os.clock()
	wake(spin, now)
	spin.DrivenAt = now
	spin.ShotAt = now
	spin.Heat = math.min(1, spin.Heat + spin.HeatPerShot)
end

-- The barrels are driven with no shot (the aim held): called every frame it is, they wind up and stay up, cold. A
-- gun with none is left asleep: the aim is held on every gun.
function gunSpin.Drive(tool: Tool)
	local spin = spinOf(tool)
	if not spin or not spin.Weld then return end

	local now = os.clock()
	wake(spin, now)
	spin.DrivenAt = now
end

-- How far up to speed (0 to 1) reads as how fast: eased both ways, so it winds up and coasts out.
local function ease(speed: number): number
	return speed * speed * (3 - 2 * speed)
end

-- A voice let go mid-play: faded out by stepFades, then destroyed.
local function cut(voice: Sound?, now: number)
	if not voice then return end
	fading[#fading + 1] = { Sound = voice, From = voice.Volume, At = now }
end

local function stepFades(now: number)
	for index = #fading, 1, -1 do
		local fade = fading[index]
		local share = (now - fade.At) / Tune.SOUND_CUT_SECONDS
		if share < 1 then
			fade.Sound.Volume = fade.From * (1 - share)
			continue
		end
		fade.Sound:Destroy()
		fading[index] = fading[#fading]
		fading[#fading] = nil
	end
end

-- The barrels' sounds on the edges of their drive, played as authored on the Handle. A gun put away (its Handle out
-- of the Workspace, where a Sound plays flat) goes silent at once; only a held gun is driven, so none starts there.
local function stepSounds(spin: TSpin, sounds: TSpinSounds, handle: BasePart, isDriven: boolean, now: number)
	local hasVoice = spin.IsSounding or spin.StopVoice ~= nil
	if hasVoice and not handle:IsDescendantOf(Workspace) then
		spin.IsSounding = false
		if spin.StartVoice then spin.StartVoice:Destroy() end
		if spin.LoopVoice then spin.LoopVoice:Destroy() end
		if spin.StopVoice then spin.StopVoice:Destroy() end
		spin.StartVoice, spin.LoopVoice, spin.StopVoice = nil, nil, nil
		return
	end

	if isDriven and not spin.IsSounding then
		spin.IsSounding = true
		cut(spin.StopVoice, now)
		spin.StopVoice = nil
		spin.StartVoice = SoundsCore.PlaySoundOnPart(sounds.Start, handle)
		spin.LoopAt = now + Tune.SPIN_UP_SECONDS
	elseif isDriven and not spin.LoopVoice and now >= spin.LoopAt then
		local loop = sounds.Loop:Clone()
		loop.Parent = handle
		loop:Play()
		spin.LoopVoice = loop
	elseif not isDriven and spin.IsSounding then
		spin.IsSounding = false
		cut(spin.StartVoice, now)
		cut(spin.LoopVoice, now)
		spin.StartVoice, spin.LoopVoice = nil, nil
		spin.StopVoice = SoundsCore.PlaySoundOnPart(sounds.Stop, handle)
	end
end

function gunSpin.Step(now: number)
	stepFades(now)
	for index = #active, 1, -1 do
		local spin = active[index]
		local dt = now - spin.SteppedAt
		spin.SteppedAt = now
		-- Only a gun with barrels that turn has a speed: the rest are here for their heat alone.
		local weld = spin.Weld
		if weld then
			local isDriven = now - spin.DrivenAt < Tune.DRIVE_SECONDS
			spin.Speed = if isDriven
				then math.min(1, spin.Speed + dt / Tune.SPIN_UP_SECONDS)
				else math.max(0, spin.Speed - dt / Tune.SPIN_DOWN_SECONDS)
			spin.Angle = (spin.Angle + TOP_SPEED * ease(spin.Speed) * dt) % (2 * math.pi)
			weld.C0 = spin.Rest * CFrame.Angles(spin.Angle, 0, 0)

			local handle, sounds = spin.Handle, spin.Sounds
			if handle and sounds then stepSounds(spin, sounds, handle, isDriven, now) end
		end

		if now - spin.ShotAt > spin.CoolDelay then
			spin.Heat *= 0.5 ^ (dt / Tune.COOL_HALF_LIFE)
			if spin.Heat < 0.005 then spin.Heat = 0 end
		end

		local strength = Tune.MAX_STRENGTH * spin.Heat ^ Tune.STRENGTH_POWER
		if math.abs(strength - spin.Strength) >= Tune.STRENGTH_STEP or (strength == 0 and spin.Strength ~= 0) then
			spin.Strength = strength
			for _, surface in spin.Surfaces do
				surface.EmissiveStrength = strength
			end
		end
		if spin.Speed > 0 or spin.Heat > 0 then continue end

		spin.IsActive = false
		active[index] = active[#active]
		active[#active] = nil
	end
end

return gunSpin
