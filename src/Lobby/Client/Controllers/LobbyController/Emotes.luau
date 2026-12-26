-- What the lobby's own screen has to do with the emotes: which of its pad buttons the wheel's key is too (LAB's, by
-- default), and the line at the top for a lucky dap, which here is only a show.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local KeybindsCore = require(ReplicatedStorage.GlobalShared.Core.KeybindsCore)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local luckyDap = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.luckyDap)
local Types = require(script.Parent.Types)
local EDapLuck = require(ReplicatedStorage.Types.Enums.EDapLuck)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)

local LocalPlayer = Players.LocalPlayer

local Emotes = {}

-- A dap this near the player is told to them too, in studs.
local SEEN = 60

local wheel: any = nil
-- The button held that opens the wheel too: its card acts as a tap of it is let go.
local sharedKey: Enum.KeyCode? = nil

-- `isTaken`: whether one of the lobby's cards or slabs has that pad button. `notice` puts a line at the top.
function Emotes.Build(isTaken: (key: Enum.KeyCode) -> boolean, notice: (kind: Types.TNoticeKind, text: string) -> ())
	-- Here, not at the top: the HUD's stories load this module, and offline no controller runs.
	local EmotesController = require(LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController) :: any
	wheel = EmotesController.Wheel
	wheel.IsTaken = isTaken
	luckyDap.OnBlast(EmotesController, function(pair, names: string)
		local character = LocalPlayer.Character
		local root = if character then character.PrimaryPart else nil
		local isNear = root ~= nil and (root.Position - pair.Middle).Magnitude <= SEEN
		if not pair.IsMine and not isNear then return end
		if pair.Luck == EDapLuck.Mega then
			notice("DapMega", Translate.F("{names} HIT A 1 IN 1,000 DAP!", { names = names }))
		else
			notice("DapSuper", Translate.F("{names} HIT A 1 IN 100 DAP!", { names = names }))
		end
	end)
end

-- Whether this change of one of the lobby's pad buttons is the moment its card opens: at once as it goes down, or for the
-- wheel's own key as a tap of it is let go.
function Emotes.Acts(inputState: Enum.UserInputState, key: Enum.KeyCode): boolean
	if inputState == Enum.UserInputState.Begin then
		if not KeybindsCore.IsBound(EKeybinds.Emotes, key.Value) then return true end
		sharedKey = key
		return false
	end
	if sharedKey ~= key then return false end
	sharedKey = nil
	return inputState == Enum.UserInputState.End and wheel.IsTap()
end

return Emotes
