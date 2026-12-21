-- A weapon won for good on a lobby screen (day 7 of the daily rewards, the free rewards' prize), revealed (UI/RevealScreen):
-- out of its picture on its card, over the darkened screen, and back into it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Reveal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Reveal)
local RevealScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.RevealScreen)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local LAYOUT: RevealScreen.TLayout = table.freeze({
	MIDDLE_Y = 470,
	SIZE = 760,
	CAPTION_Y = -262,
	CAPTION_SIZE = 40,
	NAME_Y = 236,
	NAME_SIZE = 92,
	LINE_Y = 316,
	LINE_SIZE = 34,
	MAX_WIDTH = 1500,
	NO_CARD_Y = 470,
})
-- The card lets go as the claim is answered: a breath, and it is out.
local LEAD = 0.06
local DARK = 0.9
-- Over every lobby screen, the level plate and the Gems counter, under the notices.
local DISPLAY_ORDER = 10

local weaponReveal = {}

-- The picture `gun` is struck in and its white twin: one pair, taken for one box (rendered/guns/even.py).
local function picturesOf(gun: TData.TGun): (string, string?)
	local names = EIcons :: { [string]: string }
	local even, white = names[`{gun.Icon}Even`], names[`{gun.Icon}EvenWhite`]
	if not even or not white then return gun.Icon, nil end
	return even, white
end

-- Fetches what `gun`'s reveal is drawn from, ahead of a claim that may come.
function weaponReveal.Warm(gun: TData.TGun)
	local picture, white = picturesOf(gun)
	Reveal.Warm({ picture, white or picture })
end

-- How long Play takes for `gun`, to the moment it is back on its card.
function weaponReveal.Seconds(gun: TData.TGun): number
	return RevealScreen.Seconds(LEAD, gun.Rarity)
end

-- What `gun` is revealed as out of `picture`, the box GunPicture.Gun drew it in on its card, `scale` px a design px.
function weaponReveal.SpecOf(gun: TData.TGun, picture: GuiObject, scale: number): RevealScreen.TSpec
	local shown, white = picturesOf(gun)
	local render = picture:FindFirstChild("Render") :: GuiObject
	local size = render.AbsoluteSize.X / scale
	local function cardAt(): Vector2?
		return if render:IsDescendantOf(game) then render.AbsolutePosition + render.AbsoluteSize / 2 else nil
	end

	return {
		Layout = LAYOUT,
		Lead = LEAD,
		Rarity = gun.Rarity,
		Material = "Metal",
		Picture = shown,
		White = white,
		Lean = render.Rotation,
		Caption = Translate.Mark("NEW WEAPON"),
		Name = Translate.T(string.upper(gun.Name)),
		Lines = { { Text = Translate.T("EQUIP IT IN WEAPONS"), Color = Theme.Palette.Green } },
		CardAt = cardAt,
		HomeAt = cardAt,
		CardSize = size,
		HomeSize = size,
		Dark = "Room",
		DarkAlpha = DARK,
	}
end

function weaponReveal.Play(gun: TData.TGun, picture: GuiObject, onEnd: () -> ())
	local scale = Theme.FitScale(Workspace.CurrentCamera.ViewportSize.Y)
	RevealScreen.Play(weaponReveal.SpecOf(gun, picture, scale), DISPLAY_ORDER, onEnd)
end

return weaponReveal
