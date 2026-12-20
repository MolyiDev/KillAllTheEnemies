--!nonstrict
-- The "RESET ALL SETTINGS?" modal over the settings screen (UIMatt.md, Settings - Reset Confirm): the shared Dialog with
-- the warning tile, CANCEL and RESET. A click on the dim is CANCEL.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Dialog = require(script.Parent.Parent.Dialog)
local Controls = require(script.Parent.Controls)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

-- The warning's red, off his tile's edge and triangle.
local WARNING = Color3.fromRGB(230, 51, 64)
local WARNING_EDGE = Color3.fromRGB(205, 47, 61)
-- Broken where his is: left to wrap, the first line takes one word more.
local BODY_TEXT = "Audio, camera and interface settings will go back to\ntheir default values. This can't be undone."

local Confirm = {}

function Confirm.Build(state: Types.TSettingsState, actions: Types.TActions): Frame
	return Dialog.Build({
		Name = "Confirm",
		IsOpen = state.IsConfirmOpen,
		ToggledAt = state.ConfirmToggledAt,
		Now = state.Now,
		Tile = { Picture = EIcons.Warning, Accent = WARNING, Edge = WARNING_EDGE },
		Title = "RESET ALL SETTINGS?",
		Body = BODY_TEXT,
		Back = "CANCEL",
		OnBack = actions.CancelResetAll,
		Answer = function(props)
			return Controls.ResetSlab("RESET", state.IsConfirmOpen, actions.ConfirmResetAll, props)
		end,
	})
end

return Confirm
