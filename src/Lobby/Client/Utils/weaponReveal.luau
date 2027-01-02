-- A weapon, a piece of equipment, a cosmetic or a class won for good on a lobby screen (a day of the daily rewards, the
-- free rewards' prize, a level's), revealed (UI/RevealScreen): out of its picture on its card, over the darkened screen, and back into
-- it. One that is not on yet waits there for EQUIP or AWESOME! (TOptions.Choice).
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
-- Its buttons' middle and their note's, under the name.
local BUTTONS_Y = 846
local NOTE_Y = 924
-- The card lets go as the claim is answered: a breath, and it is out.
local LEAD = 0.06
local DARK = 0.9
-- Over every lobby screen, the level plate and the Gems counter, under the notices.
local DISPLAY_ORDER = 10

-- What is revealed: a gun, a day's top prize (DailyRewardsCore.TTop) or a class, whose Kind says which; none is a gun.
export type TWon = { Name: string, Rarity: TData.TRarity, Icon: string, Kind: string? }
-- By Kind: the words over it and under it (Note under its buttons, Line with none), what it lands as, and the white
-- twin's name after its picture's.
type TKindLook = { Caption: string, Line: string, Note: string, Material: TData.TWornMaterial, White: string }
local KINDS: { [string]: TKindLook } = table.freeze({
	Gun = {
		Caption = Translate.Mark("NEW WEAPON"),
		Line = Translate.Mark("EQUIP IT IN WEAPONS"),
		Note = Translate.Mark("CHANGE IT ANY TIME IN WEAPONS"),
		Material = "Metal",
		White = "White",
	},
	Equipment = {
		Caption = Translate.Mark("NEW EQUIPMENT"),
		Line = Translate.Mark("EQUIP IT IN EQUIPMENT"),
		Note = Translate.Mark("WEAR IT OR TAKE IT OFF IN CHARACTER > EQUIPMENT"),
		Material = "Bone",
		White = "White",
	},
	Cosmetic = {
		Caption = Translate.Mark("NEW COSMETIC"),
		Line = Translate.Mark("WEAR IT IN COSMETICS"),
		Note = Translate.Mark("WEAR IT OR TAKE IT OFF IN CHARACTER > COSMETICS"),
		Material = "Metal",
		White = "Shape",
	},
	Class = {
		Caption = Translate.Mark("NEW CLASS"),
		Line = Translate.Mark("PLAY IT IN CLASSES"),
		Note = Translate.Mark("CHANGE IT ANY TIME IN CHARACTER > CLASSES"),
		Material = "Bone",
		White = "White",
	},
})
-- How big what has no card up leaves and lands, in design px.
local NO_CARD_SIZE = 96

local WORN = Translate.Mark("EQUIPPED")

export type TOptions = {
	-- What gave it put it on as well: it says so.
	IsWorn: boolean?,
	-- EQUIP was pressed, and whether its buttons can be pressed (RevealScreen.TChoice). Without it, its line says where it
	-- is put on and it goes back by itself.
	Choice: { Equip: () -> (), OnAsking: (isAsking: boolean) -> () }?,
}

local weaponReveal = {}

local function lookOf(won: TWon): TKindLook
	return KINDS[won.Kind or "Gun"]
end

-- The picture `won` is struck in and its white twin: a gun's one pair, taken for one box (rendered/guns/even.py).
local function picturesOf(gun: TWon): (string, string?)
	local names = EIcons :: { [string]: string }
	if gun.Kind and gun.Kind ~= "Gun" then return gun.Icon, names[gun.Icon .. lookOf(gun).White] end
	local even, white = names[`{gun.Icon}Even`], names[`{gun.Icon}EvenWhite`]
	if not even or not white then return gun.Icon, nil end
	return even, white
end

-- Fetches what `gun`'s reveal is drawn from, ahead of a claim that may come.
function weaponReveal.Warm(gun: TWon)
	local picture, white = picturesOf(gun)
	Reveal.Warm({ picture, white or picture })
end

-- What `gun` is revealed as out of `picture`, its card's: the box GunPicture.Gun drew it in, or the picture itself (nil:
-- its card is not up). `scale` px a design px.
local function specOf(gun: TWon, picture: GuiObject?, scale: number, options: TOptions): RevealScreen.TSpec
	local look = lookOf(gun)
	local choice = options.Choice
	local shown, white = picturesOf(gun)
	local render = if picture then (picture:FindFirstChild("Render") or picture) :: GuiObject else nil
	local size = if render then render.AbsoluteSize.X / scale else NO_CARD_SIZE
	local function cardAt(): Vector2?
		return if render and render:IsDescendantOf(game) then render.AbsolutePosition + render.AbsoluteSize / 2 else nil
	end

	return {
		Layout = LAYOUT,
		Lead = LEAD,
		Rarity = gun.Rarity,
		Material = look.Material,
		Picture = shown,
		White = white,
		Lean = if render then render.Rotation else 0,
		Caption = look.Caption,
		Name = Translate.T(string.upper(gun.Name)),
		Lines = if choice
			then {}
			else { { Text = Translate.T(if options.IsWorn then WORN else look.Line), Color = Theme.Palette.Green } },
		CardAt = cardAt,
		HomeAt = cardAt,
		CardSize = size,
		HomeSize = size,
		Dark = "Room",
		DarkAlpha = DARK,
		Choice = if choice
			then {
				Note = look.Note,
				ButtonsY = BUTTONS_Y,
				NoteY = NOTE_Y,
				Equip = choice.Equip,
				OnAsking = choice.OnAsking,
			}
			else nil,
	}
end

-- Reveals `gun` out of `picture`; `onEnd` as it is back on its card. Returns what sends it back unanswered.
function weaponReveal.Play(gun: TWon, picture: GuiObject?, onEnd: () -> (), options: TOptions?): () -> ()
	local scale = Theme.FitScale(Workspace.CurrentCamera.ViewportSize.Y)
	return RevealScreen.Play(specOf(gun, picture, scale, options or {}), DISPLAY_ORDER, onEnd)
end

return weaponReveal
