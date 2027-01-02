--!nonstrict
-- OUTFITS (PlanCosmetics.md section 4): the looks saved, three across, each card a picture of the avatar wearing it
-- (what each slot draws, painted and moved, never the class), the empty ones a + to save the look worn into; the one
-- the avatar wears now has the hanger badge. The foot: WEAR the one picked (the avatar changes in a puff), SAVE OVER
-- it (SAVE HERE on an empty one), which flashes the card as the save comes back, and DELETE, pressed twice (the card
-- turns red and trembles, the button's fuse burns down), which blows the picture away. A card pressed twice (a double
-- click or tap, the pad's A twice) wears its outfit, or saves the look worn into an empty one: never SAVE OVER, which
-- only the foot does.
--
-- One slot is everybody's, two only a level's reward opens (EquipmentCore.REWARD_OUTFITS: a padlock with the level),
-- and the rest are sold one at a time (EquipmentCore.OUTFITS, EProducts.OutfitSlot; ForSale has how one is drawn, calls
-- and breaks open): the next is under a padlock with its price, the ones after it dim, and any of them buys the next. A
-- slot bought cools to an empty one, its + growing in, picked.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local ItemCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ItemCard)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local lookPaint = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.lookPaint)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local classAvatar = require(script.Parent.Parent.Parent.Parent.Utils.classAvatar)
local Bits = require(script.Parent.Bits)
local ForSale = require(script.Parent.ForSale)
local Parts = require(script.Parent.Parent.Parts)
local Types = require(script.Parent.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Layout = Bits.Layout
local Timing = Bits.Timing
local Progress = Motion.Progress

-- MYTHIC's red (Theme.Rarities): DELETE armed.
local RED = Theme.Rarities.Mythic.Accent
local Open = ForSale.Open

-- His mock's: cards three across 24 apart, the first row 24 under the header's rule; the picture's box in a card, and
-- how the camera looks at the avatar in it (from its front left, a little above).
local Look = table.freeze({
	CARD = Vector2.new(196, 236),
	STEP = Vector2.new(220, 260),
	TOP = 88,
	CARD_TOP = 18,
	-- Inside the card's room over its band (a card 196 x 236, its band 48).
	PICTURE = 168,
	COLUMNS = 3,
	FOV = 30,
	YAW = 25,
	-- The framed height (studs at an avatar's size: the body and a tall hat over it) and where its middle stands over
	-- the root: the pieces are not where they are worn until the viewport's world has solved their welds, so the body
	-- frames it, never its bounds.
	FRAME_HEIGHT = 7.4,
	LIFT = 0.9,
	-- The foot: WEAR and SAVE share what DELETE leaves.
	DELETE_WIDTH = 148,
	FOOT_GAP = 22,
})

-- DELETE: how long the second press may come, and how long the deleted picture takes to blow away (up, bigger,
-- fading) with the card's pop, flash and ring and a puff of dust off its outline; the armed card's tremble in px.
local Delete = table.freeze({
	ARM = 2.5,
	SECONDS = 0.55,
	GROW = 0.25,
	RISE = 30,
	KICK = 0.14,
	TREMBLE = 1.5,
	TREMBLE_HZ = 7,
	FUSE_TRANSPARENCY = 0.2,
	GLOW_TRANSPARENCY = 0.3,
	-- The red comes in and goes on a spring this long (never in one frame), and starts going this long before the
	-- fuse is out, so it is back to its colour as the fuse ends.
	BLEND_PERIOD = 0.22,
	BLEND_LEAD = 0.3,
	SPARKS = 10,
})

local Outfits = {}

Outfits.ARM_SECONDS = Delete.ARM
-- A delete's whole gesture: the picture blowing away and the last of its sparks.
Outfits.DELETE_SECONDS = math.max(Delete.SECONDS, ForSale.SPARK_SECONDS)

-- A still picture of the avatar in `dress`: a copy of `base` at the class worn's size, dressed (painted at the
-- picture's scale, nothing moving) in a viewport whose camera fits the body from its front left. The copy stands in a
-- WorldModel, its root anchored and the rest held by their joints and welds: in a bare viewport no weld is solved, and
-- every piece stayed where it was cloned (a hat inside the body). `fade` is the picture's transparency.
local function picture(base: Model, classId: number, dress: EquipmentCore.TDress, fade: () -> number): ViewportFrame
	local copy = base:Clone()
	local class = DataCore.Classes.ById[classId]
	local size = if class then class.BodySize or 1 else 1
	if math.abs(copy:GetScale() - size) > 1e-3 then copy:ScaleTo(size) end
	for _, part in copy:GetDescendants() do
		if part:IsA("BasePart") then part.Anchored = part.Name == "HumanoidRootPart" end
	end
	classAvatar.PutOn(copy, dress, lookPaint.THUMB_SCALE)

	local root = copy:FindFirstChild("HumanoidRootPart")
	local middle = if root and root:IsA("BasePart") then root.CFrame else copy:GetPivot()
	local height = Look.FRAME_HEIGHT * size
	local distance = (height / 2) / math.tan(math.rad(Look.FOV / 2))
	local facing = middle * CFrame.Angles(0, math.rad(Look.YAW), 0)
	local eye = facing.Position + facing.LookVector * distance + Vector3.yAxis * Look.LIFT * size
	local camera = Instance.new("Camera")
	camera.FieldOfView = Look.FOV
	camera.CFrame = CFrame.lookAt(eye, middle.Position + Vector3.yAxis * Look.LIFT * size)

	local viewport = create("ViewportFrame")({
		Name = "Avatar",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Look.PICTURE, Look.PICTURE),
		BackgroundTransparency = 1,
		ImageTransparency = fade,
		Ambient = Color3.fromRGB(170, 160, 200),
		LightColor = Color3.fromRGB(255, 245, 235),
		LightDirection = Vector3.new(-0.4, -1, -0.6),
		CurrentCamera = camera,
		ZIndex = 4,
	}) :: ViewportFrame
	camera.Parent = viewport
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	copy.Parent = world
	return viewport
end

-- 0 to 1: how red an armed DELETE has turned what `isArmed` says it is about, eased in as it is armed and out as its
-- time runs out, it is done or another outfit is picked.
local function armedBlend(state: Types.TEquipmentState, isArmed: () -> boolean): () -> number
	return Hand.Spring(function(): number
		local isHeld = isArmed() and state.Now() - state.DeleteArmedAt() < Delete.ARM - Delete.BLEND_LEAD
		return if isHeld then 1 else 0
	end, Delete.BLEND_PERIOD)
end

local function card(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	index: number,
	dealt: () -> number,
	room: () -> number
): TextButton
	local hand = Hand.React("Take")
	local outfit = derive(function(): EquipmentCore.TDress?
		return state.Outfits()[index]
	end)
	-- The card pops as a slot opens and as an outfit is deleted.
	local pop, strikePop = Hand.Kick(Timing.POP_PERIOD, Timing.POP_DAMPING)
	local slot = ForSale.Slot({
		Now = state.Now,
		-- The next one is for sale, those after it wait for it.
		KindOf = function(at: number): ForSale.TKind
			local open = state.OutfitsOpen()
			if open[at] then return "Open" end
			if EquipmentCore.OutfitLevelOf(at) then return "Reward" end
			return if at == EquipmentCore.NextOutfitForSale(open) then "Buy" else "Locked"
		end,
		OpenedAt = state.OpenedAt,
		IsBuying = state.IsBuyingSlot,
		CallAt = state.SlotCallAt,
	}, index, strikePop)
	local kind = slot.Kind
	local popped = slot.Popped
	local isPicked = derive(function(): boolean
		return kind() == "Open" and state.Outfit() == index
	end)
	local isWorn = derive(function(): boolean
		local saved = outfit()
		return saved ~= nil and classAvatar.IsSame(saved, state.Dress())
	end)
	local isArmed = derive(function(): boolean
		return isPicked() and outfit() ~= nil and state.Now() - state.DeleteArmedAt() < Delete.ARM
	end)
	local armed = armedBlend(state, isArmed)
	local isDoubled = Hand.Doubled()

	-- The outfit just deleted, while its picture blows away, and how far it has gone (0 to 1).
	local deleted = derive(function()
		return state.Deleted()[index]
	end)
	local leaving = function(): number
		local gone = deleted()
		return if gone then Progress(state.Now(), gone.At, Delete.SECONDS) else 1
	end
	local isLeaving = derive(function(): boolean
		return leaving() < 1 and outfit() == nil
	end)
	local deletedSince = function(): number?
		local gone = deleted()
		return if gone then state.Now() - gone.At else nil
	end

	-- Flashes and rings as a save over it comes back (its look changed while it is picked).
	local savedAt = source(-math.huge)
	local key = derive(function(): string
		local saved = outfit()
		if not saved then return "" end
		local bytes = {}
		EquipmentCore.PackDress(saved, bytes)
		return table.concat(bytes, ",")
	end)
	local wasKey = key()
	vide.effect(function()
		local now = key()
		vide.untrack(function()
			if now ~= wasKey and now ~= "" and isPicked() then
				savedAt(UiClock.Now())
				actions.Stir(Timing.RING)
			end
			wasKey = now
		end)
	end)

	vide.effect(function()
		if not isLeaving() then return end
		vide.untrack(function()
			strikePop(Delete.KICK)
		end)
	end)

	-- The picture, made again as the look saved or the avatar change, and only while OUTFITS is up; a deleted one is
	-- kept while it blows away.
	local avatarFade = function(): number
		return if isLeaving() then Motion.Out(leaving()) else 0
	end
	local avatar = derive(function()
		local shown = if state.Section() == "Outfits" then outfit() else nil
		if not shown and isLeaving() then
			local gone = deleted()
			shown = if gone then gone.Dress else nil
		end
		local base = state.Avatar()
		local classId = state.BodyClass()
		key()
		return vide.untrack(function()
			if not shown or not base then return {} end
			debug.profilebegin("OutfitPicture")
			local view = picture(base, classId, shown, avatarFade)
			debug.profileend()
			vide.cleanup(function()
				task.defer(view.Destroy, view)
			end)
			return { view }
		end)
	end)
	local column = (index - 1) % Look.COLUMNS
	local row = (index - 1) // Look.COLUMNS
	local first = Layout.HEADER.X + Look.CARD.X / 2
	local last = Layout.HEADER.X + (Look.COLUMNS - 1) * Look.STEP.X + Look.CARD.X / 2
	local corner = ItemCard.TopRight(Look.CARD.X)

	local accent = function(): Color3
		local resting = slot.Accent(if outfit() then Palette.Violet else Palette.Grey)
		local red = armed()
		return if red > 0 then resting:Lerp(RED, red) else resting
	end

	-- Over its neighbours while it throws sparks, which would go under the cards after it.
	local isBursting = derive(function(): boolean
		local opened = popped()
		local gone = deletedSince()
		return (opened ~= nil and opened < ForSale.SPARK_SECONDS) or (gone ~= nil and gone < ForSale.SPARK_SECONDS)
	end)

	return ItemCard.Build({
		Name = `Outfit{index}`,
		Size = Look.CARD,
		ZIndex = function(): number
			return if isBursting() then 4 else 3
		end,
		Position = function()
			local x = Scrollbar.Spread(Layout.HEADER.X + column * Look.STEP.X + Look.CARD.X / 2, first, last, room())
			local red = armed()
			if red > 0 then
				local since = state.Now() - state.DeleteArmedAt()
				x += math.round(red * Delete.TREMBLE * math.sin(since * Delete.TREMBLE_HZ * 2 * math.pi))
			end
			return UDim2.fromOffset(x, Look.CARD_TOP + row * Look.STEP.Y + Look.CARD.Y / 2)
		end,
		Hand = hand,
		Accent = accent,
		Title = function(): string
			local word = slot.Title()
			if word then return word end
			if isArmed() then return "DELETE?" end
			return if outfit() then Translate.F("OUTFIT {number}", { number = index }) else "SAVE HERE"
		end,
		Lit = function(): number
			return if outfit() or kind() == "Buy" or kind() == "Reward" then 1 else 0
		end,
		IsSelected = isPicked,
		Grown = function()
			return Motion.Decelerate(dealt())
		end,
		-- The light crosses it as it is dealt, and on each call while it is for sale.
		Sheen = function(): number
			return slot.Sheen() or dealt()
		end,
		Pop = pop,
		GlowLift = slot.GlowLift,
		Flash = function()
			local gone = deletedSince()
			local deleting = if gone then Motion.Fade(gone, 0, Timing.FLASH) else 0
			return math.max(Motion.Fade(state.Now(), savedAt(), Timing.FLASH), slot.Flash(), deleting)
		end,
		Ring = function()
			local opened = slot.Ring()
			if opened then return opened end
			local gone = deletedSince()
			if gone and gone < Timing.RING then return Progress(gone, 0, Timing.RING) end
			return Progress(state.Now(), savedAt(), Timing.RING)
		end,
		Picture = create("Frame")({
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Look.PICTURE, Look.PICTURE),
			BackgroundTransparency = 1,
			ZIndex = 4,
			-- A deleted picture goes up and grows as it fades.
			create("Frame")({
				Name = "AvatarHolder",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local rise = if isLeaving() then Delete.RISE * Motion.Decelerate(leaving()) else 0
					return UDim2.new(0.5, 0, 0.5, -math.round(rise))
				end,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIScale")({
					Scale = function()
						return 1 + (if isLeaving() then Delete.GROW * Motion.Out(leaving()) else 0)
					end,
				}),
				avatar,
			}),
			Bits.Label({
				Name = "Plus",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(90, 90),
				Text = "+",
				TextSize = 80,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = Palette.Lavender,
				TextTransparency = function()
					local since = popped()
					local grown = if since then Progress(since, 0, Open.PLUS) else 1
					return 1 - 0.8 * grown
				end,
				Visible = function()
					local seconds = slot.Opening()
					return kind() == "Open"
						and outfit() == nil
						and not isLeaving()
						and (not seconds or seconds >= Open.POP)
				end,
				create("UIScale")({
					Scale = function()
						local since = popped()
						return if since then Motion.OutBack(Progress(since, 0, Open.PLUS)) else 1
					end,
				}),
			}),
			ForSale.Lock(
				slot,
				EquipmentCore.OUTFIT_SLOT_ROBUX,
				EquipmentCore.OutfitLevelOf(index),
				Look.PICTURE,
				hand.Rise
			),
		}),
		Children = {
			Parts.Badge("Cosmetic", ItemCard.BADGE, {
				Name = "Worn",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(corner.X, corner.Y),
				Visible = function()
					return isWorn() and kind() == "Open"
				end,
				ZIndex = 6,
			}),
			ForSale.Burst(slot, index, Look.CARD, accent),
			ForSale.Sparks(
				deletedSince,
				{ Palette.Lavender, Palette.White, RED },
				Delete.SPARKS,
				100 + index,
				Look.CARD
			),
		},
		Activated = function()
			if kind() == "Open" then
				actions.PickOutfit(index)
				if not isDoubled() then return end
				if outfit() then
					actions.WearOutfit()
				else
					actions.SaveOutfit()
				end
				return
			end
			slot.Strike()
			if kind() == "Reward" then
				actions.Refuse()
			else
				actions.BuyOutfitSlot()
			end
		end,
	})
end

-- The foot: WEAR the one picked (dim on an empty one), SAVE OVER it (or SAVE HERE), and DELETE it, armed by the first
-- press (red, SURE?, its fuse burning down) and done by a second.
local function foot(state: Types.TEquipmentState, actions: Types.TEquipmentActions, isOn: () -> boolean): { Instance }
	local half = (Layout.FOOT.X - Look.DELETE_WIDTH - 2 * Look.FOOT_GAP) / 2
	local y = -Layout.FOOT_FROM_BOTTOM + Layout.FOOT.Y / 2
	local isSaved = function(): boolean
		return state.Outfits()[state.Outfit()] ~= nil
	end
	-- 0 to 1 as an armed DELETE's fuse burns down; 1 when not armed.
	local fuse = function(): number
		if not isSaved() then return 1 end
		return Progress(state.Now(), state.DeleteArmedAt(), Outfits.ARM_SECONDS)
	end
	local isArmed = derive(function(): boolean
		return fuse() < 1
	end)
	local armed = armedBlend(state, isArmed)
	-- The fuse's length, kept where it was as DELETE is disarmed (done, another outfit picked) while its red fades.
	local fill = 0
	local fuseFill = function(): number
		if isArmed() then fill = 1 - fuse() end
		return fill
	end
	local saveHand = Hand.React("Operate")

	return {
		Bits.Pressable({
			Name = "Wear",
			Face = Components.Slab,
			FaceSpec = {
				Kind = function()
					return if isSaved() then "Go" else "Off"
				end,
				Marks = true,
				Brackets = true,
			},
			Hand = Hand.React("Operate", isSaved),
			Dealt = Bits.Dealt(state, 0.1),
			Jolt = Bits.Jolt(state, isOn),
			Activated = actions.WearOutfit,
			Visible = isOn,
			Position = UDim2.new(0, Layout.HEADER.X + half / 2, 1, y),
			Size = Vector2.new(half, Layout.FOOT.Y),
			Children = { Bits.GlyphWord(EIcons.Hanger, "WEAR", 30, 30) },
		}),
		Bits.Pressable({
			Name = "Save",
			Face = Components.DarkPlate,
			FaceSpec = { Brackets = true },
			Hand = saveHand,
			Dealt = Bits.Dealt(state, 0.14),
			Activated = actions.SaveOutfit,
			Visible = isOn,
			Position = UDim2.new(0, Layout.HEADER.X + half + Look.FOOT_GAP + half / 2, 1, y),
			Size = Vector2.new(half, Layout.FOOT.Y),
			Children = {
				Bits.GlyphWord(nil, function()
					return if isSaved() then "SAVE OVER" else "SAVE HERE"
				end, 25, 0),
			},
		}),
		Bits.Pressable({
			Name = "Delete",
			Face = Components.DarkPlate,
			FaceSpec = {
				Brackets = true,
				Glow = RED,
				GlowTransparency = function()
					return 1 - (1 - Delete.GLOW_TRANSPARENCY) * armed()
				end,
			},
			Hand = Hand.React("Operate", isSaved),
			Dealt = Bits.Dealt(state, 0.18),
			Flash = function()
				return if isSaved() then Motion.Fade(state.Now(), state.DeleteArmedAt(), Timing.FLASH) else 0
			end,
			Activated = actions.DeleteOutfit,
			Visible = isOn,
			Position = UDim2.new(0, Layout.HEADER.X + 2 * (half + Look.FOOT_GAP) + Look.DELETE_WIDTH / 2, 1, y),
			Size = Vector2.new(Look.DELETE_WIDTH, Layout.FOOT.Y),
			Children = {
				-- The fuse: red over the plate, burning down from the right as the second press's time runs out.
				create("Frame")({
					Name = "Fuse",
					Size = function()
						return UDim2.fromScale(fuseFill(), 1)
					end,
					BackgroundColor3 = RED,
					BackgroundTransparency = function()
						return 1 - (1 - Delete.FUSE_TRANSPARENCY) * armed()
					end,
					BorderSizePixel = 0,
					Visible = derive(function(): boolean
						return armed() > 0.01 and fuseFill() > 0
					end),
					ZIndex = 4,
					create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
				}),
				Bits.GlyphWord(
					nil,
					function()
						return if isArmed() then "SURE?" else "DELETE"
					end,
					25,
					0,
					{
						Word = {
							Color = function(): Color3
								return if isSaved() then RED else Palette.Lavender
							end,
							TextTransparency = function()
								return if isSaved() then 0 else 0.45
							end,
						},
					}
				),
			},
		}),
	}
end

function Outfits.Build(state: Types.TEquipmentState, actions: Types.TEquipmentActions, height: () -> number): Frame
	local isOn = function(): boolean
		return state.Section() == "Outfits"
	end
	-- Its gestures run only while it is drawn (Parts.WhileOn).
	state = Parts.WhileOn(state, isOn)
	local room = source(1)
	local cards = table.create(EquipmentCore.OUTFITS)
	for index = 1, EquipmentCore.OUTFITS do
		local delay = ScreenMotion.Deal(0, (index - 1) // Look.COLUMNS + 1, (index - 1) % Look.COLUMNS + 1)
		cards[index] = vide.show(Kept.InTurn(), function(): Instance
			return card(state, actions, index, Bits.Dealt(state, delay), room)
		end)
	end
	local rows = math.ceil(EquipmentCore.OUTFITS / Look.COLUMNS)
	local top = Look.TOP - Look.CARD_TOP

	local firstDealt = Bits.Dealt(state, 0)
	local holder, window = Scrollbar.Window({
		Name = "OutfitCards",
		Width = Layout.PANEL_SIZE.X,
		Top = top,
		Height = function()
			return height() - Layout.FOOT_FROM_BOTTOM - 20 - top
		end,
		Canvas = Look.CARD_TOP + (rows - 1) * Look.STEP.Y + Look.CARD.Y + Scrollbar.Room.UNDER,
		-- Drawn out once the first card has landed, each time the page or the section comes up.
		Shown = function(): number
			return if isOn() then firstDealt() else 0
		end,
		Room = room,
	}, cards)

	-- A slot opening is brought into view (with the one for sale after it) before its padlock breaks.
	local wasOpened = state.OpenedAt()
	vide.effect(function()
		local opened = state.OpenedAt()
		vide.untrack(function()
			local newest = 0
			for index in opened do
				if wasOpened[index] == nil and index > newest then newest = index end
			end
			wasOpened = opened
			if newest == 0 or not isOn() then return end
			local shown = math.min(newest + 1, EquipmentCore.OUTFITS)
			local firstRow = (newest - 1) // Look.COLUMNS
			local lastRow = (shown - 1) // Look.COLUMNS
			Scrollbar.Follow(
				window,
				firstRow * Look.STEP.Y,
				Look.CARD_TOP + lastRow * Look.STEP.Y + Look.CARD.Y + Scrollbar.Room.UNDER
			)
		end)
	end)

	return create("Frame")({
		Name = "Outfits",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = isOn,
		ZIndex = 3,
		holder,
		foot(state, actions, isOn),
	})
end

return Outfits
