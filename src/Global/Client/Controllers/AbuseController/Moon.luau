-- MOON GRAVITY: the local body falls at a share of its weight, under a cold light with dust hanging in it.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local bodyPull = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bodyPull)
local houseFire = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.houseFire)
local voxels = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.voxels)
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local AbuseCore = require(ReplicatedStorage.GlobalShared.Core.AbuseCore)
local Types = require(script.Parent.Types)

local Tune = table.freeze({
	FADE = 0.8,
	TINT = Color3.fromRGB(196, 190, 255),
	SATURATION = -0.18,
	DUST = 26,
	-- The dust's longest life: what hangs as it stops settles out before its room goes.
	DUST_SECONDS = 6,
	DUST_ROOM = Vector3.new(70, 24, 70),
})

local grade: ColorCorrectionEffect? = nil
local dust: Part? = nil
local isOn = false
local stoppedAt = 0
-- 0 to 1, on its way to where isOn says.
local shown = 0

local Moon = {}

local function build(): (ColorCorrectionEffect, Part)
	local effect = Instance.new("ColorCorrectionEffect")
	effect.Name = "AbuseMoon"
	effect.Parent = Lighting
	local part = Instance.new("Part")
	part.Name = "AbuseMoonDust"
	part.Size = Tune.DUST_ROOM
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Dust"
	emitter.Texture = houseFire.Sprites.BLOCK
	voxels.Dress(emitter)
	emitter.Color = ColorSequence.new(Color3.fromRGB(226, 222, 255), Color3.fromRGB(140, 90, 255))
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, 0.2),
		NumberSequenceKeypoint.new(0.8, 0.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(Tune.DUST_SECONDS - 2, Tune.DUST_SECONDS)
	emitter.Speed = NumberRange.new(0.4, 1.4)
	emitter.SpreadAngle = Vector2.new(25, 25)
	emitter.LightEmission = 0.6
	emitter.LightInfluence = 0
	emitter.Parent = part

	return effect, part
end

function Moon.Start(_: Types.TStart)
	isOn = true
	if not grade or not dust then
		grade, dust = build()
	end
	local effect, part = grade :: ColorCorrectionEffect, dust :: Part
	effect.Enabled = true
	part.Parent = Workspace
	local emitter = part:FindFirstChild("Dust") :: ParticleEmitter
	emitter.Rate = Tune.DUST * GraphicsQualityController.Scale()
	emitter.Enabled = true
	bodyPull.SetGravity(AbuseCore.MOON_GRAVITY)
end

function Moon.Stop()
	if not isOn then return end
	isOn = false
	stoppedAt = os.clock()
	bodyPull.SetGravity(1)
	if dust then (dust:FindFirstChild("Dust") :: ParticleEmitter).Enabled = false end
end

function Moon.Step(now: number, dt: number): boolean
	local effect, part = grade, dust
	if not effect or not part then return false end
	local was = shown
	shown = math.clamp(shown + (if isOn then dt else -dt) / Tune.FADE, 0, 1)
	if not isOn and shown == 0 then
		if was > 0 then effect.Enabled = false end
		if now - stoppedAt < Tune.DUST_SECONDS then return true end
		part.Parent = nil
		return false
	end
	effect.TintColor = Color3.new(1, 1, 1):Lerp(Tune.TINT, shown)
	effect.Saturation = Tune.SATURATION * shown
	part.CFrame = CFrame.new(Workspace.CurrentCamera.Focus.Position)

	return true
end

return Moon
