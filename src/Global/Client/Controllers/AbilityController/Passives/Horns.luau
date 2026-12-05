-- The Horns passive as every client sees it: each time a holder shoulders bodies aside, a bar of light and a kick of
-- dust thrown from their side toward the body (minotaurFx's `Shoulder`), heard, and felt in the holder's own hands.
-- Small, since it happens all the time: no ring, nothing on the floor.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local minotaurFx = require(script.Parent.Parent.Parent.Parent.Utils.minotaurFx)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	SHOULDER = { Bar = NumberRange.new(1, 2), Sparks = NumberRange.new(2, 4), Puffs = NumberRange.new(1, 2) },
	-- Thrown from the holder's side at this height over the shoved body's feet, SHARE of the way out to it.
	HEIGHT = 2.6,
	SHARE = 0.55,
	BUZZ = 0.2,
	BUZZ_SECONDS = 0.06,
})

local Horns = {}

ServerNetworkAbilities.HornsShoved.On(function(casterId: number, at: Vector3, size: number)
	local model = Cues.ModelOf(casterId)
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then return end
	local out = Vector3.new(at.X - root.Position.X, 0, at.Z - root.Position.Z)
	if out.Magnitude < 0.1 then return end
	local from = Vector3.new(root.Position.X, at.Y + Tune.HEIGHT * size, root.Position.Z) + out * Tune.SHARE
	minotaurFx.Burst("Shoulder", Tune.SHOULDER, from, out.Unit, minotaurFx.Sized(size))
	Cues.Play("HornsShove", from)
	if casterId == Local.Id then GamepadController.Rumble(Tune.BUZZ, Tune.BUZZ_SECONDS) end
end)

return Horns :: Types.TPassive
