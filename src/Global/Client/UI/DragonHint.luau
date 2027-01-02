--!nonstrict
-- What a dragon is told once it is on its feet: HOLD [Q] TO BREATHE FIRE, low in the middle of the screen, in the words with
-- the key among them every prompt has (HoldButton.Words). Up until they have breathed, or it has been said long enough.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local KeybindsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.KeybindsController)
local HoldButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HoldButton)
local HudScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HudScreen)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local EKeybindsPlatform = require(ReplicatedStorage.Types.Enums.EKeybindsPlatform)

local create = vide.create
local source = vide.source
local spring = vide.spring

local Tune = table.freeze({
	-- From the screen's foot at 1080, clear of the hotbar; how far it rises as it comes.
	FOOT = 268,
	RISE = 26,
	TEXT = 30,
	TRACKING = 1,
	PERIOD = 0.32,
	DAMPING = 0.82,
})

local TEXT = Translate.Mark("HOLD {key} TO BREATHE FIRE")
local PLAIN = Translate.Mark("HOLD THE FIRE BUTTON TO BREATHE FIRE")

local DragonHint = {}

local isShown = source(false)
local isBuilt = false

local function build()
	isBuilt = true
	vide.mount(function()
		local shown = spring(function(): number
			return if isShown() then 1 else 0
		end, Tune.PERIOD, Tune.DAMPING)
		local words = HoldButton.Words({
			Text = TEXT,
			Plain = PLAIN,
			Key = KeybindsController.Key(EKeybinds.AbilityOne, EKeybindsPlatform.PC),
			PadKey = KeybindsController.Key(EKeybinds.AbilityOne, EKeybindsPlatform.Gamepad),
			Size = Tune.TEXT,
			Tracking = Tune.TRACKING,
			Color = Theme.Palette.White,
			ZIndex = 2,
		})
		return create("ScreenGui")({
			Name = "DragonHint",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			Enabled = function(): boolean
				return shown() > 0.01
			end,
			create("CanvasGroup")({
				Name = "Hint",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function(): UDim2
					local down = (Tune.FOOT + Tune.RISE * (shown() - 1)) * HudScreen.Scale()
					return UDim2.new(0.5, 0, 1, -down)
				end,
				Size = UDim2.fromOffset(900, 64),
				BackgroundTransparency = 1,
				GroupTransparency = function(): number
					return 1 - math.clamp(shown(), 0, 1)
				end,
				create("UIScale")({ Scale = HudScreen.Scale }),
				words,
			}),
		})
	end, Players.LocalPlayer:WaitForChild("PlayerGui"))
end

-- Built ahead of its first time: 60 ms of a phone's, in the frame a dragon lands.
function DragonHint.Ready()
	if not isBuilt then build() end
end

function DragonHint.Show(shouldShow: boolean)
	if shouldShow then DragonHint.Ready() end
	isShown(shouldShow)
end

return DragonHint
