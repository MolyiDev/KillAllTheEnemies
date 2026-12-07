--!nonstrict
-- The classes screen's stage (UIMatt.md, Classes › Stage Container), on his drawn rects at 1080 with x from the
-- screen's middle: the class's name and rarity tag, the art behind the avatar (his two rings, or a Showcase look), the
-- floor, and the player's own avatar standing on it as the class would draw it (its size, its marks: the Minotaur's
-- horns and tail, and how it carries itself: the Lich's glide, the Witch's broom, the Gargoyle's flight on its beating
-- wings, each drawn off by SHOW / HIDE) in the looks it wears now (classAvatar), still until the player turns it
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
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local rideFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.rideFx)
local avatarTurntable = require(script.Parent.Parent.Parent.Parent.Utils.avatarTurntable)
local classAvatar = require(script.Parent.Parent.Parent.Parent.Utils.classAvatar)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local create = vide.create
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font

local STAND = avatarTurntable.STAND

-- His drawn rects: the name's top, the tag, the rings' middle and radii, the floor's size (the avatar and its floor
-- stand where every tab's do, STAND). The name and tag stand over his, their letters 32 under the tabs, so a tall hat (2.2 studs over
-- the head) on a body standing on the floor clears the tag.
local Layout = table.freeze({
	NAME_Y = 136,
	NAME_TEXT = 92,
	TAG = Vector2.new(-60, 232),
	TAG_SIZE = Vector2.new(120, 34),
	TAG_PAD = 15,
	TAG_TEXT = 20,
	RINGS_Y = 560,
	OUTER_RADIUS = 260,
	INNER_RADIUS = 190,
	-- The art behind the avatar when it is not his rings.
	SHOWCASE = 580,
	FLOOR_SIZE = Vector2.new(461, 84),
	EDGE = 2,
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
	-- The class on show's copy in the looks worn now, made again as the class, the looks or the avatar change (a look
	-- or a piece put on from the equipment page shows here); the last one is destroyed, and so is the copy once the
	-- screen is no longer drawn: a gliding or seated one is posed every frame (BodyPoseController, rideFx), and the
	-- screen takes a fresh avatar each time it opens.
	local avatar = source(nil :: Model?)
	-- The copy's marks, kept while they are taken off it so they go with it.
	local marks = source(nil :: Folder?)
	vide.effect(function()
		local base = if shown.Drawn() then state.Avatar() else nil
		local class = classOf()
		local looks = state.WornLooks()
		-- The broom also seats the body and the wings fly it, so drawing them off takes a fresh copy (marks only come
		-- off, below).
		local isMountHidden = classAvatar.IsMounted(class) and state.HiddenMarks()[class.Id] == true
		vide.untrack(function()
			local old, oldMarks = avatar(), marks()
			local copy, copyMarks = nil, nil
			if base then
				copy, copyMarks = classAvatar.Dress(base, class, isMountHidden)
				classAvatar.PutOn(copy, looks)
			end
			vide.batch(function()
				avatar(copy)
				marks(copyMarks)
			end)
			if oldMarks then oldMarks:Destroy() end
			if old then old:Destroy() end
		end)
	end)
	-- Drawn off the copy as the class's players' bodies draw them (TProfile.HiddenMarks), the copy and its turn kept.
	vide.effect(function()
		local folder, copy = marks(), avatar()
		local isHidden = state.HiddenMarks()[classOf().Id] == true
		if not folder or not copy then return end
		folder.Parent = if isHidden then nil else classAvatar.WornFolder(copy)
	end)
	vide.cleanup(function()
		local lastMarks, last = marks(), avatar()
		if lastMarks then lastMarks:Destroy() end
		if last then last:Destroy() end
	end)

	local view, celebrateAvatar = avatarTurntable.Build({
		Avatar = avatar,
		IsActive = isActive,
		Shown = shown.Body,
		Frame = {
			FloorSize = Layout.FLOOR_SIZE,
			Edge = Layout.EDGE,
			DropFrom = Arrive.AVATAR_FROM,
		},
		HasFloorRing = isRings,
		Hover = function(copy: Model): number
			return BodyPoseController.HoverOf(copy) + rideFx.HoverOf(copy)
		end,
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

	-- Under the page's panels: the avatar's view spans the whole page (avatarTurntable).
	local stage = create("Frame")({
		Name = "Stage",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 1,
		art,
		view,
		front,
		label({
			Name = "ClassName",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = function()
				return UDim2.new(0.5, -math.round(Arrive.NAME_FROM * (1 - shown.Name())), 0, Layout.NAME_Y)
			end,
			Size = UDim2.fromOffset(STAND.VIEW + 180, Layout.NAME_TEXT),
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
