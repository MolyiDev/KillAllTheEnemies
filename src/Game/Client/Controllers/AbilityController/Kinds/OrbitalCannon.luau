-- The Orbital Cannon as every client sees it (Utils/orbitalFx): the mark, the beam landing and burning where the server
-- moves it, its loop on the floor under it, and the views it shakes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local TweensController = require(script.Parent.Parent.Parent.TweensController)
local orbitalFx = require(script.Parent.Parent.Parent.Parent.Utils.orbitalFx)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.Shared.Core.TimeCore)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	-- The beam landing shakes every view within SLAM_REACH of it, hardest at SLAM_NEAR or closer, and the caster's
	-- breathes out; burning, it rumbles the views near it.
	SLAM_SHAKE = 5,
	SLAM_SHAKE_SECONDS = 0.6,
	SLAM_NEAR = 30,
	SLAM_REACH = 260,
	SLAM_FOV_PUNCH = 9,
	SLAM_FOV_RETURN = 0.7,
	RUMBLE_SHAKE = 0.9,
	RUMBLE_SECONDS = 0.3,
	RUMBLE_REACH = 90,
})

-- A beam as this client keeps it: when it lands and burns out, whether it has shaken the view for landing, and when it
-- next rumbles. Burning, its loop rides an Attachment at its foot.
type TBeam = {
	FireAt: number,
	EndsAt: number,
	HasLanded: boolean,
	NextRumbleAt: number,
	Burn: Attachment?,
	BurnSound: Sound?,
}

local OrbitalCannon = {}

local beams: { [number]: TBeam } = {}
-- The match is stopped: the beams' loops are paused.
local isFrozen = false

local function endBeam(characterId: number)
	local beam = beams[characterId]
	if not beam then return end
	beams[characterId] = nil
	if beam.Burn then beam.Burn:Destroy() end
	orbitalFx.End(characterId)
	local at = orbitalFx.GroundOf(characterId)
	if at then Cues.Play("OrbitalEnd", at) end
	if characterId ~= Local.Id then return end
	Local.UltimateUntil = 0
end

-- The beam's loop (OrbitalBurn, Looped in the tree) on an Attachment that follows its foot; destroying it stops it.
local function startBurn(at: Vector3): (Attachment?, Sound?)
	local source = SoundsCore.FindNamed(Cues.SOUND_GROUP, "OrbitalBurn")
	if not source then return nil, nil end

	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = at
	anchor.Parent = Workspace.Terrain

	local sound = source:Clone()
	sound.Parent = anchor
	sound:Play()
	-- A clock eased almost to a stop still runs: a beam can land the frame the match is already stopped.
	if isFrozen then sound:Pause() end

	return anchor, sound
end

function OrbitalCannon.CastAhead(_: TData.TAbility, root: BasePart, _: Vector3)
	Cues.PlayOnPart("OrbitalCall", root)
end

function OrbitalCannon.Step(now: number, dt: number)
	for characterId, beam in beams do
		local at = orbitalFx.GroundOf(characterId)
		if not at or now < beam.FireAt then continue end

		local burn = beam.Burn
		if burn then burn.WorldPosition = at end

		if not beam.HasLanded then
			beam.HasLanded = true
			Cues.Play("OrbitalFire", at)
			Cues.Play("OrbitalBurnStart", at)
			beam.Burn, beam.BurnSound = startBurn(at)
			Cues.ShakeBy(at, Tune.SLAM_SHAKE, Tune.SLAM_SHAKE_SECONDS, Tune.SLAM_NEAR, Tune.SLAM_REACH)
			if characterId == Local.Id then TweensController.PunchFov(Tune.SLAM_FOV_PUNCH, Tune.SLAM_FOV_RETURN) end
		elseif now >= beam.NextRumbleAt then
			beam.NextRumbleAt = now + Tune.RUMBLE_SECONDS * 0.5
			Cues.ShakeBy(at, Tune.RUMBLE_SHAKE, Tune.RUMBLE_SECONDS, Tune.SLAM_NEAR, Tune.RUMBLE_REACH)
		end

		-- The server's end is the word; this is for one that never came.
		if now >= beam.EndsAt + 1 then endBeam(characterId) end
	end

	orbitalFx.Step(dt)
end

function OrbitalCannon.SelfRemoving()
	if Local.Id ~= 0 then endBeam(Local.Id) end
end

ServerNetworkAbilities.OrbitalCalled.On(
	function(casterId: number, position: Vector3, targetSeconds: number, burnSeconds: number)
		local now = TimeCore.GameClock
		orbitalFx.Call(casterId, position, targetSeconds, burnSeconds)
		beams[casterId] = {
			FireAt = now + targetSeconds,
			EndsAt = now + targetSeconds + burnSeconds,
			HasLanded = false,
			NextRumbleAt = 0,
		}
		Cues.Play("OrbitalMark", position)
		if casterId ~= Local.Id then return end
		Local.UltimateUntil = now + targetSeconds + burnSeconds
		Local.UltimateSeconds = targetSeconds + burnSeconds
	end
)

ServerNetworkAbilities.OrbitalMoved.On(orbitalFx.Aim)

ServerNetworkAbilities.OrbitalEnded.On(endBeam)

-- The beams' loops are paused with the match, never slowed.
TimeCore.OnTimeScaleChange:Connect(function()
	if TimeCore.IsPaused == isFrozen then return end
	isFrozen = TimeCore.IsPaused
	for _, beam in beams do
		local sound = beam.BurnSound
		if not sound then continue end
		if isFrozen then
			sound:Pause()
		else
			sound:Resume()
		end
	end
end)

return OrbitalCannon :: Types.TKind
