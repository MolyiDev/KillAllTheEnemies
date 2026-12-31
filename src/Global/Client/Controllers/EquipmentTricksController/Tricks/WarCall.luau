-- The War Horn drawn (EquipmentTricksController/Tricks): its marks catch one by one from the cup to the bell as its wearer kills, the next one
-- smouldering up before it does; with the fifth the throat lights and the horn holds its breath, trembling. Then the call:
--   0.00  its light goes down and air is drawn in at the cup, the horn squeezed into its rest, the wearer's chest filling
--   0.18  the marks run back up it, one after another, as it rears
--   0.50  it BLOWS: the note out of the bell, the front off round its wearer (warHornFx), the wearer bowed under it, the weapon caught
--   0.93  the note ends: the horn is kicked down into its rest, bounces and settles (WarHorn)
-- and its marks are the rally's clock, going out one by one from the bell.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local BodyPoseController = require(script.Parent.Parent.Parent.BodyPoseController)
local EquipmentWearController = require(script.Parent.Parent.Parent.EquipmentWearController)
local ViewmodelController = require(script.Parent.Parent.Parent.ViewmodelController)
local fovPunch = require(script.Parent.Parent.Parent.Parent.Utils.fovPunch)
local warHornFx = require(script.Parent.Parent.Parent.Parent.Utils.warHornFx)
local wornEquipment = require(script.Parent.Parent.Parent.Parent.Utils.wornEquipment)
local Local = require(script.Parent.Parent.Local)
local HornCore = require(ReplicatedStorage.GlobalShared.Core.HornCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local CALL = TricksCore.TRICKS.WarCall
local FIRED = TricksCore.FIRED
local MARKS = HornCore.MARKS

local Tune = table.freeze({
	-- A mark's light (its mask's strength): out, about to catch, lit, and the fifth; its flare as it catches and how long that takes to go.
	SMOULDER = 1.1,
	LIT = 9,
	LAST = 13,
	CATCH = 16,
	CATCH_SECONDS = 0.5,
	-- Full: the throat's light and how much it breathes.
	THROAT = 14,
	THROAT_PULSE = 4,
	MOTES = 7,
	-- The breath in: what the light goes down to, and grains of air a second.
	DRAWN = 1.4,
	GATHER = 40,
	GATHER_ENDS = 0.36,
	-- The run back up: when the first mark takes it, and the next each so long after.
	RUN_AT = 0.17,
	RUN_EVERY = 0.055,
	RUN_FLARE = 20,
	-- The blow: the throat's flare over this long, its light while the note is held.
	BLOW_FLARE = 46,
	BLOW_SECONDS = 0.55,
	NOTE = 22,
	NOTE_ENDS = CALL.WINDUP + 0.43,
	NOTE_EVERY = 0.055,
	-- The rally: a mark still to go, the one going now down to this, and the throat's.
	RALLY = 11,
	GOING = 3.5,
	RALLY_THROAT = 4,
	-- What catches it is the middle of the weapon, this share of the way to its muzzle (nearer the hand in first person, clear of the sights) and this far over that; so far ahead of the grip where
	-- there is none.
	MIDDLE = 0.5,
	MIDDLE_CLOSE = 0.25,
	OVER = 0.02,
	NO_MUZZLE = 0.9,
	-- The clock in first person, its runes along the weapon: how far over it, how far apart, how big.
	CLOCK_OVER = 0.17,
	CLOCK_EVERY = 0.165,
	CLOCK_SIZE = 0.115,
	-- The view: held this much wider through the breath and closed on the blow; felt as { magnitude, seconds }.
	WIDE = 4,
	SHAKE = { 2.3, 0.5 },
	-- The wearer's body: the chest filled and thrown back, then bowed under the blow (radians, studs).
	FILLED = { math.rad(8), 0, math.rad(5) },
	BOWED = { math.rad(-11), 0.24, math.rad(-7) },
	BOWED_SECONDS = 0.16,
	-- Where its sounds are (Assets/sounds/Review/WarHorn).
	SOUNDS = "Equipment.WarHorn",
	-- The fifth mark's catch is cut by the breath, which may follow it in the same frame: let be this long, then gone over this long.
	FULL_LEFT = 0.14,
	FULL_CUT = 0.12,
	-- A cue this late (a frozen frame) is dropped: the clock's would all sound at once.
	LATE = 0.25,
})

local FULL_CUT =
	TweenInfo.new(Tune.FULL_CUT, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, Tune.FULL_LEFT)

type TCue = {
	Name: string,
	-- Seconds after the blow that it is started: its beat, less how long before it the file begins.
	At: number,
	-- What is heard of a teammate's; nil: nothing.
	Mate: string?,
	-- Of what is not seen in first person, nor heard there.
	IsOutside: boolean?,
}

-- What follows the blow, in order. The fifth mark to go out is the end of the banner, one sound for both.
local AFTER: { TCue } = {
	{ Name = "BannerOut", At = 0.3 - 0.26, IsOutside = true },
	{ Name = "Thrown", At = 0.07, Mate = "ThrownMate" },
	{ Name = "Kick", At = 0.55 - 0.12, IsOutside = true },
}
for mark = 1, MARKS - 1 do
	table.insert(AFTER, { Name = `Tick{mark}`, At = CALL.SECONDS * mark / MARKS - 0.34 })
end
table.insert(AFTER, { Name = "BannerEnd", At = CALL.SECONDS - 0.36 })
table.freeze(AFTER)

type THorn = {
	Root: BasePart,
	IsSelf: boolean,
	-- The marks lit (-1: out of play).
	Lit: number,
	IsFull: boolean,
	-- On warHornFx's clock: when the breath began, nil while it is not blowing; the beats of it that are past.
	BlowAt: number?,
	Run: number,
	HasBlown: boolean,
	IsBowed: boolean,
	Left: number,
	Owed: number,
	NoteAt: number,
	-- The next of AFTER to be heard.
	Cue: number,
	-- The fifth mark's catch while it may still have to be cut.
	FullSound: Sound?,
}

local WarCall = {}

local horns: { [Model]: THorn } = {}

local function hornOf(character: Model, root: BasePart, isSelf: boolean): THorn
	local horn = horns[character]
	if not horn then
		horn = {
			Root = root,
			IsSelf = isSelf,
			Lit = -1,
			IsFull = false,
			BlowAt = nil,
			Run = 0,
			HasBlown = false,
			IsBowed = false,
			Left = 0,
			Owed = 0,
			NoteAt = 0,
			Cue = 1,
			FullSound = nil,
		}
		horns[character] = horn
	end
	return horn
end

-- A cue of the horn's, riding its wearer.
local function play(horn: THorn, name: string): Sound?
	return SoundsCore.PlayNamedOnPart(Tune.SOUNDS, name, horn.Root)
end

local function cutFull(horn: THorn)
	local sound = horn.FullSound
	horn.FullSound = nil
	if not sound or not sound.Parent then return end
	local tween = TweenService:Create(sound, FULL_CUT, { Volume = 0 })
	tween.Completed:Once(function()
		sound:Destroy()
	end)
	tween:Play()
end

-- What is heard after the blow, `since` seconds after it. Of a teammate's horn only the crowd thrown, quieter.
local function follow(horn: THorn, since: number, isClose: boolean)
	while horn.Cue <= #AFTER and since >= AFTER[horn.Cue].At do
		local cue = AFTER[horn.Cue]
		horn.Cue += 1
		local name = if horn.IsSelf then cue.Name else cue.Mate
		if not name or since > cue.At + Tune.LATE or (isClose and cue.IsOutside) then continue end
		play(horn, name)
	end
end

-- Runs `run` (the kit's calls for one wearer) in the colour their horn is painted.
local function painted(character: Model, run: () -> ())
	warHornFx.Painted(Local.GlowOf(character, "WarCall"), run)
end

local function hold(character: Model, mark: number, level: number, pulse: number?)
	local handle, at = EquipmentWearController.HornSpot(character, mark)
	if handle and at then
		painted(character, function()
			-- Through the rally the banner says it.
			warHornFx.Halo(handle, at, level >= Tune.LIT and (horns[character] == nil or not horns[character].HasBlown))
		end)
	end
	Local.Hold(character, "WarCall", level, pulse or 0, `Mark{mark}`)
end

-- The Handle of the weapon in `character`'s hands as it is drawn, and its middle in it.
local function weaponOf(character: Model, isClose: boolean): (BasePart?, CFrame?)
	local handle: Instance? = nil
	local muzzle: Instance? = nil
	if isClose then
		handle, muzzle = ViewmodelController.GetHandlePart(), ViewmodelController.GetMuzzle()
	else
		local tool = character:FindFirstChildOfClass("Tool")
		handle = if tool then tool:FindFirstChild("Handle") else nil
		muzzle = if handle then handle:FindFirstChild("Muzzle", true) else nil
	end
	if not handle or not handle:IsA("BasePart") then return nil, nil end
	local tip = if muzzle and muzzle:IsA("Attachment")
		then handle.CFrame:PointToObjectSpace(muzzle.WorldPosition)
		else Vector3.new(0, 0, -Tune.NO_MUZZLE / Tune.MIDDLE)
	return handle, CFrame.new(tip * (if isClose then Tune.MIDDLE_CLOSE else Tune.MIDDLE) + Vector3.yAxis * Tune.OVER)
end

-- The local player's attacks by the rally, as the server counts them; 0 once it is over.
local function hasten(horn: THorn, share: number)
	if horn.IsSelf then wornEquipment.SetTrick("FireRate", share) end
end

local function throat(character: Model, level: number, pulse: number?)
	Local.Hold(character, "WarCall", level, pulse or 0, "Breath")
end

-- How full it is (0 to 1, under 0 out of play): told in two steps a mark.
local function told(character: Model, horn: THorn, fill: number)
	if horn.BlowAt and fill >= 0 then return end
	if fill < 0 then
		horn.Lit, horn.IsFull, horn.BlowAt, horn.FullSound = -1, false, nil, nil
		hasten(horn, 0)
		warHornFx.EndRally(character)
		warHornFx.EndClock(character)
		warHornFx.EndBanner(character)
		EquipmentWearController.HornFull(character, false)
		fovPunch.Hold("WarHorn", 0, 0.1)
		for mark = 1, MARKS do
			hold(character, mark, Tune.LIT * 0.5)
		end
		throat(character, 0)
		return
	end

	local now = os.clock()
	local lit = math.floor(fill * MARKS + 1e-4)
	local isFirst = horn.Lit < 0
	for mark = 1, MARKS do
		local isLit = mark <= lit
		hold(
			character,
			mark,
			if isLit
				then (if mark == MARKS then Tune.LAST else Tune.LIT)
				elseif mark == lit + 1 and fill * MARKS > lit + 0.4 then Tune.SMOULDER
				else 0
		)
		if not isLit or mark <= horn.Lit or isFirst then continue end
		-- One word may light two (a nuke): each has its own beat.
		Local.Flare(character, "WarCall", Tune.CATCH, Tune.CATCH_SECONDS, now, `Mark{mark}`)
		EquipmentWearController.HornNod(character, mark == MARKS)
		local at, out = EquipmentWearController.HornMark(character, mark)
		if at and out and not (horn.IsSelf and Local.IsFirstPerson(character)) then
			painted(character, function()
				warHornFx.Lit(at, out)
				local handle, spot = EquipmentWearController.HornSpot(character, mark)
				if handle and spot then warHornFx.Leap(mark, handle, spot) end
			end)
		end
	end
	-- One sound for a word that lights two, the last of them; the fifth's is the horn full, below.
	if horn.IsSelf and not isFirst and lit > horn.Lit and lit < MARKS then play(horn, `Rune{lit}`) end
	horn.Lit = lit
	if lit >= MARKS - 1 then warHornFx.Warm() end
	local isFull = lit >= MARKS
	throat(character, if isFull then Tune.THROAT else 0, if isFull then Tune.THROAT_PULSE else 0)
	if isFull and not horn.IsFull then
		EquipmentWearController.HornFull(character, true)
		if horn.IsSelf and not isFirst then horn.FullSound = play(horn, "Full") end
		local mouth = EquipmentWearController.HornMouth(character)
		if mouth and not isFirst then
			Local.Flare(character, "WarCall", Tune.CATCH * 1.6, Tune.CATCH_SECONDS, now, "Breath")
			painted(character, function()
				warHornFx.Full(mouth, horn.IsSelf and Local.IsFirstPerson(character))
			end)
		end
	end
	horn.IsFull = isFull
end

local function breathe(character: Model, horn: THorn)
	horn.BlowAt = warHornFx.Clock()
	horn.Run, horn.HasBlown, horn.IsBowed, horn.Left, horn.Owed, horn.NoteAt = 0, false, false, MARKS, 0, 0
	horn.IsFull, horn.Cue = false, 1
	EquipmentWearController.HornBlow(character)
	cutFull(horn)
	if horn.IsSelf then play(horn, "Breath") end
	for mark = 1, MARKS do
		hold(character, mark, Tune.DRAWN)
	end
	throat(character, Tune.DRAWN)
	BodyPoseController.Stance(character, Tune.FILLED[1], Tune.FILLED[2], Tune.FILLED[3])
	if horn.IsSelf then fovPunch.Hold("WarHorn", Tune.WIDE, 0.16) end
end

function WarCall.Fired(what: number, character: Model, root: BasePart, at: Vector3, isSelf: boolean)
	local horn = hornOf(character, root, isSelf)
	if what == FIRED.HornBlow then
		breathe(character, horn)
	else
		told(character, horn, at.X)
	end
end

local function blow(character: Model, horn: THorn, isClose: boolean)
	horn.HasBlown = true
	play(horn, if horn.IsSelf then "Blow" else "BlowMate")
	hasten(horn, CALL.RATE)
	local mouth = EquipmentWearController.HornMouth(character) or horn.Root.CFrame
	local feet = horn.Root.Position - Vector3.yAxis * 3
	Local.Flare(character, "WarCall", Tune.BLOW_FLARE, Tune.BLOW_SECONDS, os.clock(), "Breath")
	throat(character, Tune.NOTE)
	for mark = 1, MARKS do
		hold(character, mark, Tune.RALLY)
	end
	painted(character, function()
		warHornFx.Blow(mouth, feet, isClose, horn.IsSelf)
		warHornFx.Rally(character, function()
			return weaponOf(character, isClose)
		end, isClose, horn.IsSelf)
		if not isClose then
			warHornFx.Banner(character, function()
				return EquipmentWearController.HornMouth(character)
			end)
			return
		end
		-- By its wearer's own eye the horn is behind them: the clock stands along the weapon and goes out from the muzzle to the hand,
		-- so that what is left is what is nearest.
		warHornFx.StartClock(character, function(mark: number): (BasePart?, CFrame?)
			local handle, middle = weaponOf(character, true)
			return handle,
				if middle
					then middle * CFrame.new(Vector3.new(0, Tune.CLOCK_OVER, Tune.CLOCK_EVERY * (mark - 3)))
					else nil
		end, Tune.CLOCK_SIZE)
	end)
	Local.Shake(horn.Root.Position, Tune.SHAKE, if horn.IsSelf then 1 else 0.5)
	BodyPoseController.Stance(character, Tune.BOWED[1], Tune.BOWED[2], Tune.BOWED[3])
	if horn.IsSelf then fovPunch.Hold("WarHorn", 0, 0.05) end
end

-- The rally's clock on the horn, `since` seconds after the blow; true once the last mark is out.
local function count(character: Model, horn: THorn, since: number, isClose: boolean): boolean
	local left, share = HornCore.MarksAt(since)
	while horn.Left > left do
		local mark = horn.Left
		horn.Left -= 1
		hold(character, mark, 0)
		local at, out = EquipmentWearController.HornMark(character, mark)
		painted(character, function()
			if at and out and not isClose then warHornFx.Out(at, out) end
		end)
	end
	if left <= 0 then return true end
	-- (Its level alone, each frame: its halo is off since the blow.)
	local level = Tune.GOING + (Tune.RALLY - Tune.GOING) * (if share == 0 then 1 else share)
	Local.Hold(character, "WarCall", level, 0, `Mark{left}`)
	return false
end

local function stepBlow(character: Model, horn: THorn, dt: number)
	local t = warHornFx.Clock() - (horn.BlowAt :: number)
	local isClose = horn.IsSelf and Local.IsFirstPerson(character)
	if t < Tune.GATHER_ENDS and not isClose then
		horn.Owed += Tune.GATHER * dt
		local cup = EquipmentWearController.HornCup(character)
		painted(character, function()
			while horn.Owed >= 1 do
				horn.Owed -= 1
				if cup then warHornFx.Gather(cup) end
			end
		end)
	end
	while horn.Run < MARKS and t >= Tune.RUN_AT + horn.Run * Tune.RUN_EVERY do
		horn.Run += 1
		hold(character, horn.Run, Tune.LAST)
		Local.Flare(character, "WarCall", Tune.RUN_FLARE, 0.3, os.clock(), `Mark{horn.Run}`)
		local at, out = EquipmentWearController.HornMark(character, horn.Run)
		painted(character, function()
			if at and out and not isClose then warHornFx.Lit(at, out) end
		end)
	end
	if t < CALL.WINDUP then return end

	if not horn.HasBlown then blow(character, horn, isClose) end
	follow(horn, t - CALL.WINDUP, isClose)
	if t < Tune.NOTE_ENDS then
		if t >= horn.NoteAt then
			horn.NoteAt = t + Tune.NOTE_EVERY
			local mouth = EquipmentWearController.HornMouth(character)
			painted(character, function()
				if mouth then warHornFx.Note(mouth, isClose) end
			end)
		end
	elseif horn.NoteAt < math.huge then
		horn.NoteAt = math.huge
		throat(character, Tune.RALLY_THROAT, 1)
	end
	if not horn.IsBowed and t >= CALL.WINDUP + Tune.BOWED_SECONDS then
		horn.IsBowed = true
		BodyPoseController.Stance(character, 0, 0, 0)
	end
	if not count(character, horn, t - CALL.WINDUP, isClose) then return end

	horn.BlowAt, horn.HasBlown = nil, false
	horn.Lit = 0
	hasten(horn, 0)
	throat(character, 0)
end

-- The local player's `character` fired out of `muzzle`: through the rally its shots carry the call.
function WarCall.Shot(character: Model, muzzle: Attachment)
	local horn = horns[character]
	if not horn or not horn.BlowAt or not horn.HasBlown then return end
	painted(character, function()
		warHornFx.Volley(character, muzzle.WorldCFrame, horn.IsSelf and Local.IsFirstPerson(character))
	end)
end

function WarCall.Step(dt: number, _now: number)
	warHornFx.Step(dt)
	for character, horn in horns do
		if not character.Parent then
			horns[character] = nil
			hasten(horn, 0)
			warHornFx.EndRally(character)
			warHornFx.EndClock(character)
			warHornFx.EndBanner(character)
			continue
		end
		if horn.BlowAt then
			stepBlow(character, horn, dt)
		elseif horn.IsFull and not (horn.IsSelf and Local.IsFirstPerson(character)) then
			horn.Owed += Tune.MOTES * dt
			local mouth = if horn.Owed >= 1 then EquipmentWearController.HornMouth(character) else nil
			if not mouth then continue end
			horn.Owed %= 1
			painted(character, function()
				warHornFx.Mote(mouth)
			end)
		end
	end
end

return WarCall
