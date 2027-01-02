--!nonstrict
-- The classes screen's stage (UIMatt.md, Classes › Stage Container), on his drawn rects at 1080 with x from the
-- screen's middle: the class's name and rarity tag, the art behind the avatar (his two rings, or a Showcase look), the
-- floor, and the player's own avatar standing on it as the class would draw it (its size, its marks: the Minotaur's
-- horns and tail, and how it carries itself: the Lich's glide, the Witch's broom, the Gargoyle's flight on its beating
-- wings) in the looks it wears now (classAvatar), still until the player turns it (avatarTurntable).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local avatarTurntable = require(script.Parent.Parent.Parent.Parent.Utils.avatarTurntable)
local classAvatar = require(script.Parent.Parent.Parent.Parent.Utils.classAvatar)
local EquipmentController = require(script.Parent.Parent.Parent.EquipmentController)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local create = vide.create
local source = vide.source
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

-- What a preview of `class` wears of what it comes with: its own parts whether it is owned yet or not (the card shows
-- what buying it gives), its bundle's looks only once owned (the class's Gems price never buys them).
local function wearsFor(class: TData.TClass): (EquipmentCore.TLook) -> boolean
	return function(look: EquipmentCore.TLook): boolean
		local cosmetic = look.Cosmetic
		if cosmetic and cosmetic.Class == class.Name then return true end
		return EquipmentController.Owns(look)
	end
end

-- A mount that covers its rider, and what is shown here in its place: this page is about the class, so it is seen flying on
-- its own wings. The equipment pages show what is worn.
local RIDE_SHOWN_AS = table.freeze({
	["Dragon Ride"] = "Dragon Flight",
})

-- `dress` as this page shows it: itself, or a copy with its mount changed (RIDE_SHOWN_AS), and whether it is one.
local function shownOf(dress: EquipmentCore.TDress): (EquipmentCore.TDress, boolean)
	local worn = EquipmentCore.LookById[dress.Slots.Movement or 0]
	local instead = if worn then EquipmentCore.LookByName[RIDE_SHOWN_AS[worn.Name] or ""] else nil
	if not instead then return dress, false end
	local shown = EquipmentCore.CloneDress(dress)
	EquipmentCore.TakeOff(shown, "Movement")
	if EquipmentController.Owns(instead) then
		EquipmentCore.PutOn(shown, instead, "Movement", EquipmentController.Owns)
	end
	EquipmentController.FillSaved(shown)
	return shown, true
end

-- A class rarity's colour, word, and whether its tag is lettered in ink (Theme's).
Stage.RARITIES = Theme.Rarities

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
	-- The class on show's avatar. On the class worn it is the equipment page's own (WornCopy), so changing tabs never
	-- changes it (but for a mount this page takes off: shownOf); on another class a copy of its own in what is worn now as a change to that class would leave it
	-- (EquipmentCore.ChangeClass, through wearsFor; in its saved colours: EquipmentController.FillSaved), made again as
	-- the class, the look or the avatar change, destroyed as it is replaced and once the screen is no longer drawn: a
	-- gliding or seated one is posed every frame (BodyPoseController, rideFx), and the screen takes a fresh avatar each
	-- time it opens.
	local avatar = source(nil :: Model?)
	-- What it wears: the worn dress, or another class's preview of it (its aura is the stage's to wear).
	local dressed = source(nil :: EquipmentCore.TDress?)
	-- Whether its mount is shown as something else (shownOf): another body than the equipment pages', so it steps on in a puff.
	local isRideOff = source(false)
	-- Whether the avatar is this stage's own, to destroy (never the equipment page's).
	local isOwn = false
	vide.effect(function()
		local base = if shown.Drawn() then state.Avatar() else nil
		local class = classOf()
		local dress = state.WornDress()
		local worn = state.WornCopy()
		local wornClass = DataCore.Classes.ById[state.EquippedClass()]
		vide.untrack(function()
			local old, wasOwn = avatar(), isOwn
			local copy = nil
			isOwn = false
			local isWorn = worn ~= nil and worn.Class == class.Id
			local shownDress = if dress then dress else EquipmentCore.EmptyDress()
			if not isWorn then
				shownDress = EquipmentCore.CloneDress(shownDress)
				EquipmentCore.ChangeClass(shownDress, wornClass, class, wearsFor(class))
				EquipmentController.FillSaved(shownDress)
			end
			local isChanged
			shownDress, isChanged = shownOf(shownDress)
			isRideOff(isChanged)
			dressed(if dress or not isWorn then shownDress else nil)
			if base and worn and isWorn and not isChanged then
				copy = worn.Copy
			elseif base then
				copy = classAvatar.Dress(base, class)
				classAvatar.PutOn(copy, shownDress)
				isOwn = true
			end
			avatar(copy)
			if old and wasOwn then old:Destroy() end
		end)
	end)
	vide.cleanup(function()
		local last = avatar()
		if last and isOwn then last:Destroy() end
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
		Hover = classAvatar.HoverOf,
		View = classAvatar.ViewOf,
		Accent = function(): Color3
			return rarity().Accent
		end,
		Aura = function()
			return classAvatar.AuraOf(dressed())
		end,
		Key = function(): string
			return tostring(classOf().Id) .. (if isRideOff() then "Fly" else "")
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
		Lettered.Words({
			Name = "ClassName",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = function()
				return UDim2.new(0.5, -math.round(Arrive.NAME_FROM * (1 - shown.Name())), 0, Layout.NAME_Y)
			end,
			Size = Layout.NAME_TEXT,
			Color = function(): Color3
				return rarity().Accent
			end,
			ZIndex = 4,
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
