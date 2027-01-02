-- Rescue Bravo's group hug at the rest after the boss, the four all out, and GOOBER's new photo of everybody (Bravo.md;
-- the film it was made as: Assets/cinematics/bravo_home, README.md), played: HugScene is what is acted, this puts it
-- together with its lens and its print from bodies its caller made (ReunionController; a film's stand-ins), and steps
-- it. Each client's own.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local HugScene = require(script.Parent.HugScene)
local Snapshot = require(script.Parent.Snapshot)
local Stage = require(script.Parent.Stage)
local bravoFace = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bravoFace)
local bravoSquad = require(script.Parent.Parent.bravoSquad)
local cameraPath = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.cameraPath)
local fingerHands = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fingerHands)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local bravoOut = require(ReplicatedStorage.Shared.Utils.bravoOut)

local Hug = {}

export type TRobot = HugScene.TRobot
export type TCast = HugScene.TCast
export type TOptions = {
	-- The ring's middle on the sand.
	At: Vector3,
	Folder: Instance,
	Cast: TCast,
	-- The players' bodies by name (Double's), and the four's by number.
	Bodies: { [string]: Model },
	Troopers: { bravoSquad.TTrooper },
	Robot: TRobot?,
	-- What the flash's white and the print are drawn in: the whole screen; and its letterbox's bar, a share of its
	-- height.
	Screen: Instance,
	Bar: number,
}

export type THug = {
	Stage: Stage.TStage,
	Snapshot: Snapshot.TSnapshot,
	Path: cameraPath.TPath,
	Follow: cameraPath.TFollow,
	-- The lens now, in the scene's space, and what it looks at.
	Eye: Vector3,
	Look: Vector3,
	-- The last blow's push of the view: the scene's second, degrees, and seconds.
	Punched: { At: number, Degrees: number, Seconds: number },
	Heard: { Sound },
}

-- The faces they come into it with.
local FIRST_MOODS = table.freeze({ "Determined", "Neutral", "Neutral", "Worried" })
-- The flash's own light has died this long after it: the scene stands still from there, its picture held so much
-- longer.
local LIT = 0.3
local STILL = 1.2
-- Seconds on by which every effect of it is over.
local PAST = 60

-- The hug standing on its first frame, played on by Step.
function Hug.New(options: TOptions): THug
	local heard: { Sound } = {}
	local snapshot = Snapshot.New(options.Screen, options.Bar, LIT + STILL)
	local punched = { At = -math.huge, Degrees = 0, Seconds = 1 }
	local stage: Stage.TStage
	bravoFace.Stage(function(): number
		return if stage then stage.Clock else 0
	end, FIRST_MOODS :: any)
	stage = Stage.New(function(): any
		return HugScene(options.Cast)
	end, {
		Origin = CFrame.new(options.At),
		Folder = options.Folder,
		IsAlone = true,
		Extra = { Robot = options.Robot, Snapshot = snapshot },
		Body = function(name: string): (Model?, bravoSquad.TTrooper?)
			local index = table.find(bravoOut.NAMES, name)
			local trooper = if index then options.Troopers[index] else nil
			return if trooper then trooper.Model else options.Bodies[name], trooper
		end,
	})
	local keys = stage.Scene.LensKeys
	local follow = cameraPath.From(keys[1].Eye, keys[1].Look, keys[1].Fov, 0)
	local hug: THug = {
		Stage = stage,
		Snapshot = snapshot,
		Path = cameraPath.new({ keys }),
		Follow = follow,
		Eye = follow.Eye,
		Look = follow.Look,
		Punched = punched,
		Heard = heard,
	}
	-- Its own lens, never the last frame's shaken one; its view pushed here, since nothing else writes a scene's; and
	-- its sounds kept, for a skip.
	stage.Lens = function(): Vector3
		return stage.Origin * hug.Eye
	end
	stage.Punch = function(degrees: number, seconds: number)
		punched.At, punched.Degrees, punched.Seconds = stage.Clock, degrees, seconds
	end
	stage.Sound = function(name: string)
		local sound = SoundsCore.PlayFlatNamed("BravoHome", name)
		if sound then table.insert(heard, sound) end
	end
	return hug
end

-- A frame of it, `dt` real seconds on: its picture, in the world.
function Hug.Step(hug: THug, dt: number): (CFrame, number)
	local stage, snapshot, follow = hug.Stage, hug.Snapshot, hug.Follow
	stage.Step(dt)
	local t = stage.Clock
	snapshot.Step(dt)
	-- Still once the flash's own light has died: nobody has moved behind the white.
	stage.Rate = if snapshot.IsHeld and t >= stage.Scene.Flash + LIT then 0 else 1
	bravoFace.Step()

	cameraPath.Step(hug.Path, follow, t)
	hug.Eye, hug.Look = follow.Eye, follow.Look
	local punched = hug.Punched
	local push = punched.Degrees * math.max(1 - (t - punched.At) / punched.Seconds, 0) ^ 2
	return stage.Origin * CFrame.lookAt(follow.Eye, follow.Look), follow.Fov + push
end

function Hug.IsOver(hug: THug): boolean
	return hug.Stage.IsOver
end

-- What it plays that rings past it, kept to be faded with the rest should it be skipped.
function Hug.Hear(hug: THug, sound: Sound?)
	if sound then table.insert(hug.Heard, sound) end
end

-- All that is still heard of it goes out over `seconds` (a skip's).
function Hug.Hush(hug: THug, seconds: number)
	for _, sound in hug.Heard do
		if not sound.Parent then continue end
		TweenService:Create(sound, TweenInfo.new(seconds), { Volume = 0 }):Play()
	end
	table.clear(hug.Heard)
end

-- Over: the faces given back, the print gone. The bodies are nobody's from here, for its caller to put away as it
-- likes.
function Hug.End(hug: THug)
	local stage = hug.Stage
	local hand = stage.Hand
	if hand then fingerHands.Remove(hand) end
	for name in table.clone(stage.Actors) do
		stage.LetGo(name)
	end
	stage.Destroy()
	hug.Snapshot.Destroy()
	bravoFace.Stage(nil)
end

-- What its effects still have in the world (a light, the flash's grade) taken to its end, once a frame after End; true
-- once there is nothing left of them.
function Hug.Settle(hug: THug): boolean
	local runs = hug.Stage.KitRuns
	if not runs then return true end
	local late = hug.Stage.Clock + PAST
	for i = #runs, 1, -1 do
		if runs[i](late, 0) then table.remove(runs, i) end
	end
	return #runs == 0
end

return Hug
