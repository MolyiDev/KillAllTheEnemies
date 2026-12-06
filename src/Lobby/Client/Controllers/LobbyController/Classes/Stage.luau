--!nonstrict
-- The classes screen's stage (UIMatt.md, Classes › Stage Container), on his drawn rects at 1080 with x from the
-- screen's middle: the class's name and rarity tag, the art behind the avatar (his two rings, or a Showcase look), the
-- floor, and the player's own avatar standing on it as the class would draw it (its size, its marks: the Minotaur's
-- horns and tail, and how it carries itself: the Lich's glide, the Witch's broom), still until the player turns it
-- (avatarTurntable).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local equipmentPieces = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.equipmentPieces)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local rideFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.rideFx)
local avatarTurntable = require(script.Parent.Parent.Parent.Parent.Utils.avatarTurntable)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local create = vide.create
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font

-- His drawn rects: the name's top, the tag, the rings' middle and radii, the floor; and the avatar's frame: its top
-- and side, where the feet stand in it and how tall the body is.
local Layout = table.freeze({
	NAME_Y = 216,
	NAME_TEXT = 92,
	TAG = Vector2.new(-60, 312),
	TAG_SIZE = Vector2.new(120, 34),
	TAG_PAD = 15,
	TAG_TEXT = 20,
	RINGS_Y = 560,
	OUTER_RADIUS = 260,
	INNER_RADIUS = 190,
	-- The art behind the avatar when it is not his rings.
	SHOWCASE = 580,
	FLOOR_Y = 830,
	FLOOR_SIZE = Vector2.new(461, 84),
	EDGE = 2,
	VIEW_TOP = 330,
	VIEW = 520,
	FEET = 500,
	-- The equipment page's body, so the two stages show one size.
	BODY = 380,
})

-- The pieces' way in: the rings and the floor grow from this share of their size, the name slides in from the left as
-- every title does (ScreenMotion.Title), the avatar drops from this far above (px) as a stage's subject does, and the
-- tag stamps down from this much bigger.
local Arrive = table.freeze({
	RINGS_FROM = 0.82,
	NAME_FROM = ScreenMotion.Timing.TITLE_SLIDE,
	AVATAR_FROM = ScreenMotion.Timing.SUBJECT_DROP,
	STAMP = 0.4,
})

-- How far in each piece is, 0 to 1: the rings and floor, the name (its slide, decelerated, and its fade, on its own
-- clock), the tag, the avatar; and whether the screen is drawn at all (open or leaving).
export type TShown = {
	Rings: () -> number,
	Name: () -> number,
	NameShown: () -> number,
	Tag: () -> number,
	Body: () -> number,
	Drawn: () -> boolean,
}

local Stage = {}

-- A class rarity's colour, word, and whether its tag is lettered in ink (Theme's).
Stage.RARITIES = Theme.Rarities

-- The folder `copy`'s worn pieces hang in, which the stage leaves out when it measures the body (avatarTurntable).
local function wornFolder(copy: Model): Instance
	local folder = copy:FindFirstChild(avatarTurntable.WORN_FOLDER)
	if folder then return folder end
	local made = Instance.new("Folder")
	made.Name = avatarTurntable.WORN_FOLDER
	made.Parent = copy
	return made
end

-- A copy of `base` (the avatar at its own size, without marks) as `class` draws it: grown to its BodySize, wearing its
-- marks, and gliding or seated on a broom as its players' bodies are. Those follow what the match keys them on (the
-- Doom passive's client glides a Lich, the Midnight Ride kind's seats a Witch), so a class gets them by its abilities.
local function dressed(base: Model, class: TData.TClass): Model
	local copy = base:Clone()
	local size = class.BodySize or 1
	if math.abs(copy:GetScale() - size) > 1e-3 then copy:ScaleTo(size) end

	if class.Marks then
		local folder = wornFolder(copy)
		for _, modelName in class.Marks do
			for _, accessory in equipmentPieces.CloneModel(modelName) do
				if not equipmentPieces.Attach(copy, accessory, folder) then accessory:Destroy() end
			end
		end
	end

	local isGliding = class.Passive ~= nil and class.Passive.Kind == "Doom"
	local isRiding = class.Ultimate.Kind == "MidnightRide"
	if not isGliding and not isRiding then return copy end
	BodyPoseController.Adopt(copy)
	if isGliding then BodyPoseController.Glide(copy, true) end
	if isRiding then rideFx.Stage(copy, wornFolder(copy)) end

	return copy
end

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		ZIndex = 4,
		props,
	})
end

-- The stage for the class `classOf` gives (the one picked), its pieces as far in as `shown` says, its avatar taking the
-- hand while `isActive` (its page is on show), `pieces` laid on it (the class's passive). Returns the stage and the
-- avatar's cheer, which the class's card calls too.
function Stage.Build(
	state: Types.TLobbyState,
	classOf: () -> TData.TClass,
	shown: TShown,
	isActive: () -> boolean,
	pieces: { any }?
): (Frame, () -> ())
	local look = Showcase.Looks.Classes
	local isRings = look == "Rings"
	local rarity = vide.derive(function()
		return Stage.RARITIES[classOf().Rarity]
	end)
	-- The class on show's copy, made again as the class or the avatar changes; the last one is destroyed, and so is the
	-- copy once the screen is no longer drawn: a gliding or seated one is posed every frame (BodyPoseController,
	-- rideFx), and the screen takes a fresh avatar each time it opens.
	local avatar = source(nil :: Model?)
	vide.effect(function()
		local base = if shown.Drawn() then state.Avatar() else nil
		local class = classOf()
		vide.untrack(function()
			local old = avatar()
			avatar(if base then dressed(base, class) else nil)
			if old then old:Destroy() end
		end)
	end)
	vide.cleanup(function()
		local last = avatar()
		if last then last:Destroy() end
	end)

	local view, celebrateAvatar = avatarTurntable.Build({
		Avatar = avatar,
		IsActive = isActive,
		Shown = shown.Body,
		Frame = {
			ViewTop = Layout.VIEW_TOP,
			View = Layout.VIEW,
			Feet = Layout.FEET,
			Body = Layout.BODY,
			FloorY = Layout.FLOOR_Y,
			FloorSize = Layout.FLOOR_SIZE,
			Edge = Layout.EDGE,
			DropFrom = Arrive.AVATAR_FROM,
		},
		HasFloorRing = isRings,
	})
	local grown = function(): number
		return Arrive.RINGS_FROM + (1 - Arrive.RINGS_FROM) * shown.Rings()
	end
	local cheeredAt = source(-math.huge)
	local function celebrate()
		celebrateAvatar()
		cheeredAt(UiClock.Now())
	end

	-- The art behind the avatar, and the look's particles over it.
	local art, front = avatarTurntable.Art({
		Look = look,
		RingsY = Layout.RINGS_Y,
		OuterRadius = Layout.OUTER_RADIUS,
		InnerRadius = Layout.INNER_RADIUS,
		Diameter = Layout.SHOWCASE,
		FloorY = Layout.FLOOR_Y,
		FloorSize = Layout.FLOOR_SIZE,
		Edge = Layout.EDGE,
		Shown = shown.Rings,
		Grown = grown,
		Accent = function(): Color3
			return rarity().Accent
		end,
		CheeredAt = cheeredAt,
		IsActive = isActive,
	})

	local stage = create("Frame")({
		Name = "Stage",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
		art,
		view,
		front,
		label({
			Name = "ClassName",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = function()
				return UDim2.new(0.5, -math.round(Arrive.NAME_FROM * (1 - shown.Name())), 0, Layout.NAME_Y)
			end,
			Size = UDim2.fromOffset(Layout.VIEW + 180, Layout.NAME_TEXT),
			TextSize = Layout.NAME_TEXT,
			TextTransparency = function()
				return 1 - shown.NameShown()
			end,
			Text = function()
				return string.upper(classOf().Name)
			end,
		}),
		Components.Tag({
			Accent = function(): Color3
				return rarity().Accent
			end,
			Text = function(): string
				return rarity().Text
			end,
			IsInk = function(): boolean
				return rarity().IsInk
			end,
			Transparency = function()
				return 1 - shown.Tag()
			end,
			Height = Layout.TAG_SIZE.Y,
			-- As wide as its word: his COMMON's 120, a longer word's more.
			TextSize = Layout.TAG_TEXT,
			Pad = Layout.TAG_PAD,
		}, {
			Name = "Rarity",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, Layout.TAG.X + Layout.TAG_SIZE.X / 2, 0, Layout.TAG.Y + Layout.TAG_SIZE.Y / 2),
			create("UIScale")({
				Scale = function()
					return 1 + Arrive.STAMP * (1 - shown.Tag())
				end,
			}),
		}),
		pieces,
	})

	return stage, celebrate
end

return Stage
