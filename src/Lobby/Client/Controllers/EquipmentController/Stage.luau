--!nonstrict
-- The equipment page's middle (UIMatt.md, Equipment › Stage Container and Wearing Container), on his drawn rects at
-- 1080 with x from the screen's middle: the art behind the avatar (his rings, or the classes stage's Showcase look in
-- the picked thing's rarity), the floor, the player's avatar drawn as the page says each slot is (avatarTurntable),
-- and one column of slots down its left, level with the grid's title row: WEARING (what each slot holds) on EQUIPMENT,
-- COSMETICS (what each slot is drawn as, the Aura last) on COSMETICS. An aura is not drawn on the avatar: a
-- ViewportFrame draws no particles, so its slot and its card show its picture.
--
-- The avatar is a bare copy (init's takeAvatar) drawn as the class worn (classAvatar) and dressed here, so a look put
-- on drops onto it the moment the server answers, as EquipmentWearController drops it onto the body in the world, and
-- the avatar cheers as it lands. A piece put in a
-- slot that draws something else (a cosmetic, or bare) drops on as a ghost in its rarity's colour, which melts away as
-- the look already there settles again under it: the stats changed, the look did not. The pieces' motion runs on
-- PreRender only while one moves. A look with colour slots is painted in its swatches (lookPaint.Live) and repainted
-- with the paint wave the moment a colour is picked (COLORS), the look knocked.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local equipmentPieces = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.equipmentPieces)
local lookPaint = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.lookPaint)
local avatarTurntable = require(script.Parent.Parent.Parent.Utils.avatarTurntable)
local classAvatar = require(script.Parent.Parent.Parent.Utils.classAvatar)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Progress = Motion.Progress
local Label = Parts.Label
local PIECES = DataCore.Equipment.ById
local LOOKS = EquipmentCore.LookById
-- A dressed look's key is its slot's name, and the piece drawn under an overlaid cosmetic's is that with this after it.
local UNDER = "Under"
local STAND = avatarTurntable.STAND

-- His drawn rects, x from the screen's middle: the rings' middle and radii, the floor's size (the avatar and its floor
-- stand where every tab's do, STAND); WEARING's middle, and the column of slots under it: its
-- left, each slot's top and their size, and inside a slot its word, its picture and EMPTY.
local Layout = table.freeze({
	-- His rings round the avatar as he drew them: their middle 230 over the floor.
	RINGS_Y = STAND.FLOOR_Y - 230,
	OUTER_RADIUS = 250,
	INNER_RADIUS = 180,
	SHOWCASE = 560,
	FLOOR_SIZE = Vector2.new(440, 80),
	EDGE = 2,
	-- WEARING or COSMETICS (a section title, Heading) over the grid's title row, as high as four slots need, its rule
	-- SECTION_RULE_GAP under its top. The column stands between the grid and the avatar, clear of both; under a press a
	-- slot's brackets reach 13 px up, stopping 2 px under the rule.
	WEARING_Y = 214,
	COLUMN_LEFT = -366,
	-- Slots from 40 under the title, 22 apart: an Operate slot's brackets reach 11 px out at a press's peak, past the
	-- next one's at rest (UI.md, "Brackets, picked and side by side"). WEARING's four end at 776; COSMETICS' fifth (the
	-- Aura) at 912, still left of EXIT and its brackets.
	SLOT_TOPS = { 254, 390, 526, 662, 798 },
	SLOT = Vector2.new(140, 114),
	SLOT_WORD_Y = 10,
	SLOT_WORD_TEXT = 21,
	SLOT_PICTURE = Vector2.new(70, 67),
	SLOT_PICTURE_BOX = 72,
	SLOT_EMPTY_TEXT = 20,
})

-- A column's slots: WEARING's four (the pieces' slots) or COSMETICS' five (the looks', the Aura last).
local function slotsOf(isCosmetic: boolean): { string }
	return if isCosmetic then EquipmentCore.LOOK_SLOTS else EquipmentCore.SLOTS
end

-- An empty slot's edge: his violet, this much of it kept. A COSMETICS slot drawing what its slot holds shows it this
-- faded, under its own word.
local EMPTY_SHARE = 0.6
local AS_WORN_TRANSPARENCY = 0.55

local Timing = table.freeze({
	-- The rings grow from this share of their size as the page comes up, the avatar drops from this far above (px), as
	-- every screen's pieces come in from above (ScreenMotion).
	RINGS_FROM = 0.85,
	AVATAR_FROM = ScreenMotion.Timing.SUBJECT_DROP,
	AVATAR_DELAY = 0.06,
	-- WEARING and its slots come in after the grid's cards begin, one after another. WEARING is a title: it slides in
	-- from the left and fades (ScreenMotion.Title).
	WEARING = 0.14,
	-- A change answered this recently was the hand's: the stage plays it. Older (a copy just taken), it is set there.
	BY_HAND = 0.2,
	SLOT = 0.18,
	SLOT_STAGGER = 0.06,
	SLOT_IN = 0.34,
	-- A piece put in a slot: its picture falls in from this far over (px) and this much bigger, the slot flashes and
	-- throws one ring this far; taken out, the picture is flicked up and fades.
	DROP_FROM = 34,
	DROP_SCALE = 0.5,
	DROP = 0.32,
	FLASH = 0.4,
	RING = 0.5,
	RING_REACH = 22,
	LIFT = 0.24,
	LIFT_TO = 26,
	-- A piece put in a slot whose look stays: that look's slot answers with a kick, a faint flash and one ring.
	KEEP_KICK = 0.12,
	KEEP_PERIOD = 0.3,
	KEEP_DAMPING = 0.4,
	KEEP_FLASH = 0.45,
	-- HIDDEN is stamped down from this much bigger as the flicked piece goes.
	STAMP_FROM = 1.7,
	STAMP = 0.26,
})

-- The ghost of a piece put in a slot that draws something else: as see-through as this while it falls, then gone over
-- MELT once it lands, this much bigger than the look it lands on so the two never share a face.
local Ghost = table.freeze({
	TRANSPARENCY = 0.4,
	MELT = 0.42,
	GROW = 1.06,
})

local Stage = {}

type TDressed = {
	Item: any,
	Parts: { equipmentPieces.TPiece },
	At: number,
	IsLeaving: boolean,
	HasLanded: boolean,
	-- A ghost lands, melts and goes; the slot it lands on, whose look settles again under it.
	IsGhost: boolean,
	Slot: string,
	-- A repaintable look's painting and the swatches it is drawn in.
	Live: lookPaint.TLive?,
	Picks: { number }?,
}

-- A ghost's parts drawn in one colour, its textures gone, and a touch bigger than the piece they copy.
local function haunt(entry: TDressed, color: Color3)
	for _, part in entry.Parts do
		local handle = part.Handle
		for _, child in handle:GetChildren() do
			if child:IsA("SurfaceAppearance") then child:Destroy() end
		end
		if part.Mesh then part.Mesh.TextureId = "" end
		if handle:IsA("MeshPart") then handle.TextureID = "" end
		handle.Material = Enum.Material.Neon
		handle.Color = color
		handle.Transparency = Ghost.TRANSPARENCY
		handle.CastShadow = false
		part.BaseScale *= Ghost.GROW
		part.BaseSize *= Ghost.GROW
	end
end

-- Dresses the avatar copy as the page says each slot is drawn, and keeps it dressed: a look put on by the hand drops on
-- and the avatar cheers as it lands; one taken off is flicked away, and one changed is both. A piece put in a slot that
-- draws something else drops on as a ghost (haunt) that melts as the look under it settles again. A copy just taken is
-- dressed at once. `avatar` is the copy as the class worn draws it (Stage.Build).
local function dress(state: Types.TEquipmentState, avatar: () -> Model?, celebrate: () -> ())
	local dressed: { [string]: TDressed } = {}
	local moving: { TDressed } = {}
	local model: Model? = nil
	local folder: Folder? = nil
	local stepper: RBXScriptConnection? = nil
	-- The answer the last ghost was for: an answer drops one ghost, however often the dressing runs after it.
	local hauntedAt = -math.huge

	local function destroy(entry: TDressed)
		if entry.Live then entry.Live:Destroy() end
		for _, part in entry.Parts do
			part.Accessory:Destroy()
		end
	end

	-- The avatar's own accessories under the looks on and still flicking off are hidden: a hat comes back once the
	-- helm that hid it is gone.
	local function cover()
		if not model then return end
		local attachments = {}
		local function mark(entry: TDressed)
			for _, part in entry.Parts do
				attachments[part.Attachment.Name] = true
			end
		end
		for _, entry in dressed do
			mark(entry)
		end
		for _, entry in moving do
			if entry.IsLeaving then mark(entry) end
		end
		equipmentPieces.CoverAvatar(model, attachments)
	end

	local function frame()
		local now = UiClock.Now()
		for index = #moving, 1, -1 do
			local entry = moving[index]
			local elapsed = now - entry.At
			local isDone = true
			for _, part in entry.Parts do
				if not equipmentPieces.Step(part, elapsed, entry.IsLeaving) then isDone = false end
			end
			if not entry.IsLeaving and not entry.HasLanded and elapsed >= equipmentPieces.ARRIVE_SECONDS then
				entry.HasLanded = true
				celebrate()
				-- The look the ghost lands on takes the knock as if it had just landed itself.
				local under = if entry.IsGhost then dressed[entry.Slot] else nil
				if under and not table.find(moving, under) then
					under.At = now - equipmentPieces.ARRIVE_SECONDS
					table.insert(moving, under)
				end
			end
			if entry.IsGhost then
				local melted = Progress(now, entry.At + equipmentPieces.ARRIVE_SECONDS, Ghost.MELT)
				local transparency = Ghost.TRANSPARENCY + (1 - Ghost.TRANSPARENCY) * Motion.Out(melted)
				for _, part in entry.Parts do
					part.Handle.Transparency = transparency
				end
				isDone = melted >= 1
			end
			if not isDone then continue end
			moving[index] = moving[#moving]
			moving[#moving] = nil
			if not entry.IsLeaving and not entry.IsGhost then continue end
			destroy(entry)
			cover()
		end
		if #moving == 0 and stepper then
			stepper:Disconnect()
			stepper = nil
		end
	end

	local function move(entry: TDressed)
		entry.At = UiClock.Now()
		if not table.find(moving, entry) then table.insert(moving, entry) end
		if not stepper then stepper = RunService.PreRender:Connect(frame) end
	end

	-- The knock of a look landing, on a look already on: paint thrown at it.
	local function knock(entry: TDressed)
		move(entry)
		entry.At -= equipmentPieces.ARRIVE_SECONDS
		entry.HasLanded = true
	end

	-- Each repaintable look on the avatar painted as the page draws it: with the wave once it has been drawn
	-- (`isWaved`), at once as it goes on.
	local function paint(entry: TDressed, isWaved: boolean)
		local look = entry.Item
		if entry.IsGhost or entry.IsLeaving or not Parts.CanPaint(look) then return end
		local picks = Parts.DrawnPaint(state, look.Id)
		local drawn = entry.Picks
		if drawn and #drawn == #picks then
			local isSame = true
			for index, swatch in picks do
				if drawn[index] ~= swatch then isSame = false end
			end
			if isSame then return end
		end
		entry.Picks = table.clone(picks)
		if entry.Live then
			entry.Live:Set(picks, isWaved)
			return
		end
		local handles = table.create(#entry.Parts)
		for _, part in entry.Parts do
			table.insert(handles, part.Handle)
		end
		entry.Live = lookPaint.Live(handles, look.ModelName, picks)
	end

	local function putOn(look: EquipmentCore.TLook, slotName: string, isMoved: boolean): TDressed?
		if not model or not folder then return nil end
		local parts = {}
		for _, accessory in equipmentPieces.CloneModel(look.ModelName) do
			local part = equipmentPieces.Attach(model, accessory, folder)
			if part then
				table.insert(parts, part)
			else
				accessory:Destroy()
			end
		end

		local entry: TDressed = {
			Item = look,
			Parts = parts,
			At = 0,
			IsLeaving = false,
			HasLanded = not isMoved,
			IsGhost = false,
			Slot = slotName,
		}
		if isMoved then
			for _, part in parts do
				equipmentPieces.Step(part, 0, false)
			end
			move(entry)
		end

		return entry
	end

	local function clear()
		for _, entry in dressed do
			destroy(entry)
		end
		for _, entry in moving do
			if not entry.IsLeaving and not entry.IsGhost then continue end
			destroy(entry)
		end
		table.clear(dressed)
		table.clear(moving)
	end

	vide.effect(function()
		local copy = avatar()
		-- What each slot is drawn as (a look), and the piece under an overlaid cosmetic by its slot's UNDER key: read
		-- here, so any change dresses the copy again.
		local wanted: { [string]: EquipmentCore.TLook } = {}
		for _, slotName in EquipmentCore.SLOTS do
			local look = LOOKS[Parts.DrawnOf(state, slotName)]
			if look then wanted[slotName] = look end
			local under = LOOKS[Parts.DrawnUnder(state, slotName)]
			if under then wanted[slotName .. UNDER] = under end
		end
		vide.untrack(function()
			if copy ~= model then
				clear()
				model = copy
				folder = nil
				-- The class's marks hang in it too: one folder, which the turntable leaves out when it measures the body.
				if copy then folder = classAvatar.WornFolder(copy) :: Folder end
			end
			if not model then return end

			-- A look changed by the hand moves; anything else (a copy just taken, a Sync) is set straight there.
			local changedAt = state.ChangedAt()
			local isByHand = UiClock.Now() - changedAt < Timing.BY_HAND
			for key, entry in dressed do
				if wanted[key] == entry.Item then continue end
				dressed[key] = nil
				if isByHand then
					entry.IsLeaving = true
					move(entry)
				else
					destroy(entry)
				end
			end
			for key, look in wanted do
				if dressed[key] then continue end
				local entry = putOn(look, look.Slot, isByHand)
				dressed[key] = entry
				if entry then paint(entry, false) end
			end
			cover()

			-- A piece put in a slot that draws something else.
			local put = PIECES[state.ChangedItem()]
			if not isByHand or state.Change() ~= "Equip" or not put or changedAt == hauntedAt then return end
			local putLook = EquipmentCore.LookOfPiece[put.Id]
			if wanted[put.Slot] == putLook or wanted[put.Slot .. UNDER] == putLook then return end
			hauntedAt = changedAt
			local ghost = putOn(putLook, put.Slot, true)
			if not ghost then return end
			ghost.IsGhost = true
			haunt(ghost, Parts.RARITIES[put.Rarity].Accent)
		end)
	end)

	-- Repainted as what the page draws them in changes: a throw's paint landing, painting left, a Sync.
	vide.effect(function()
		state.IsPainting()
		state.SelectedLook()
		state.Brushed()
		state.Paints()
		local isWaved = state.IsShown()
		vide.untrack(function()
			for _, entry in dressed do
				paint(entry, isWaved)
			end
		end)
	end)
	-- A pick knocks the look it paints; the avatar does not cheer for it (the user's, 2026-12-07).
	vide.effect(function()
		local at = state.BrushedAt()
		vide.untrack(function()
			if UiClock.Now() - at > Timing.BY_HAND then return end
			local look = Parts.PaintedLook(state)
			local entry = if look then dressed[look.Slot] else nil
			if entry and entry.Item == look then knock(entry) end
		end)
	end)

	vide.cleanup(function()
		clear()
		if stepper then stepper:Disconnect() end
	end)
end

-- One slot of WEARING (the piece it holds) or of COSMETICS (what it is drawn as): his card in the shown thing's rarity
-- (his dim violet empty), its slot's word, its picture or EMPTY. A COSMETICS slot drawing what its slot holds shows it
-- faded; one drawn bare says HIDDEN. A piece or look put in falls into it, the slot flashes and throws one ring; one
-- taken out is flicked up. A COSMETICS slot whose look stays as a piece goes in under it answers with a kick and a
-- faint flash. Pressing a slot picks what it shows, or its slot's cards when it is empty, and a double press takes it
-- out (WEARING) or off (COSMETICS), as the grid's cards and the slab do. Each column is drawn only on its own tab.
local function slot(state: Types.TEquipmentState, actions: Types.TEquipmentActions, index: number, isCosmetic: boolean)
	local slotName = slotsOf(isCosmetic)[index]
	local hand = Hand.React("Operate")
	local isDoubled = Hand.Doubled()
	local delay = Timing.SLOT + Timing.SLOT_STAGGER * (index - 1)
	local dealt = Parts.Dealt(state, delay, Timing.SLOT_IN)
	local landed = Parts.Landing(state, delay)
	local isHidden = derive(function(): boolean
		return isCosmetic and state.Hidden()[slotName] == true
	end)
	-- A COSMETICS slot with no look of its own, drawing what the slot holds.
	local isAsWorn = derive(function(): boolean
		return isCosmetic and not isHidden() and Parts.LookOf(state, slotName) == 0
	end)
	-- What it shows: a piece's Id (WEARING) or a look's (COSMETICS; a piece's Id is its own look's), 0 for nothing.
	local shown = derive(function(): number
		if not isCosmetic then return state.Equipped()[slotName] or 0 end
		return Parts.DrawnOf(state, slotName)
	end)
	-- What was last shown, held while its picture is flicked away.
	local held = source(shown())
	vide.effect(function()
		local key = shown()
		vide.untrack(function()
			if key ~= 0 then held(key) end
		end)
	end)
	-- What the last answer did to this slot: "Drop" (a piece fell in), "Lift" (flicked out), "Keep" (a piece went in
	-- under a look that stays), or "" for nothing.
	local gesture = derive(function(): string
		if state.ChangedSlot() ~= slotName then return "" end
		local change = state.Change()
		if not isCosmetic then
			return if change == "Equip" then "Drop" elseif change == "Unequip" then "Lift" else ""
		end
		if change == "Equip" then return if isAsWorn() then "Drop" else "Keep" end
		if change == "Unequip" then return if isAsWorn() then "Lift" else "" end
		if change == "Hide" then return "Lift" end
		-- The slot's picture stays the cosmetic: the piece going under it or coming out is a kick.
		if change == "Overlap" or change == "Replace" then return "Keep" end
		return if shown() ~= 0 then "Drop" else "Lift"
	end)
	local since = function(seconds: number): number
		return Progress(state.Now(), state.ChangedAt(), seconds)
	end
	-- 0 to 1 as a piece falls in; 1 otherwise.
	local dropped = derive(function(): number
		return if gesture() == "Drop" then since(Timing.DROP) else 1
	end)
	-- 0 to 1 as a piece is flicked out; 1 once it is gone, 0 while one is in.
	local lifted = derive(function(): number
		if shown() ~= 0 then return 0 end
		return if gesture() == "Lift" then since(Timing.LIFT) else 1
	end)
	local flash = derive(function(): number
		local current = gesture()
		if current == "Drop" then return Motion.Fade(state.Now(), state.ChangedAt(), Timing.FLASH) end
		if current == "Keep" then
			return Timing.KEEP_FLASH * Motion.Fade(state.Now(), state.ChangedAt(), Timing.FLASH)
		end
		return 0
	end)
	local ring = derive(function(): number
		local current = gesture()
		return if current == "Drop" or current == "Keep" then since(Timing.RING) else 1
	end)
	-- 0 to 1 as HIDDEN is stamped down once the piece is flicked out; 1 otherwise.
	local stamped = derive(function(): number
		if not isHidden() or gesture() ~= "Lift" then return 1 end
		return Progress(state.Now(), state.ChangedAt() + Timing.LIFT * 0.6, Timing.STAMP)
	end)
	local kick, strikeKick = Hand.Kick(Timing.KEEP_PERIOD, Timing.KEEP_DAMPING)
	-- Struck once on the answer's stamp: never as the page is built.
	vide.effect(function()
		local at = state.ChangedAt()
		vide.untrack(function()
			if gesture() == "Keep" and UiClock.Now() - at < Timing.BY_HAND then strikeKick(Timing.KEEP_KICK) end
		end)
	end)
	local accent = derive(function(): Color3
		local look = LOOKS[shown()]
		if not look or isAsWorn() then return Parts.Shade(Palette.Violet, EMPTY_SHARE) end
		return Parts.RARITIES[look.Rarity].Accent
	end)
	-- The ring of a look that stays is the cosmetics' violet: the slot's own look answering.
	local ringColor = function(): Color3
		return if gesture() == "Keep" then Palette.Violet else accent()
	end
	local isLit = function(): boolean
		return shown() ~= 0 and not isAsWorn()
	end
	local size = Layout.SLOT
	local left = Layout.COLUMN_LEFT

	return Components.Button({
		Name = slotName,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, left + size.X / 2, 0, Layout.SLOT_TOPS[index] + size.Y / 2),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		Visible = function()
			return Parts.IsLooks(state) == isCosmetic
		end,
		ZIndex = 4,
		Activated = function()
			hand.Commit()
			local isDouble = isDoubled()
			actions.PickSlot(slotName)
			if isDouble then actions.TakeOffSlot(slotName) end
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return Motion.Decelerate(dealt()) * (hand.Scale() + kick())
			end,
		}),
		create("Frame")({
			Name = "Burst",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local grow = math.round(Timing.RING_REACH * Motion.Out(ring()))
				return UDim2.new(1, 2 * grow, 1, 2 * grow)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return ring() < 1
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			create("UIStroke")({ Color = ringColor, Thickness = 3, Transparency = ring }),
		}),
		Components.Card({
			Accent = function()
				return Parts.EdgeOf(accent())
			end,
			Glow = accent,
			GlowTransparency = function()
				return 0.75 - 0.35 * math.max(hand.Light(), flash())
			end,
			Tint = function()
				return if isLit() then 0.35 else 0.15
			end,
			Marks = true,
			Brackets = hand.Rise,
			BracketLength = 20,
			BracketTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 2),
			Components.Sheen(Hand.Sheen(hand, landed), 3),
			Label({
				Name = "Word",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(size.X / 2, Layout.SLOT_WORD_Y),
				Size = UDim2.fromOffset(size.X, Layout.SLOT_WORD_TEXT),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextSize = Layout.SLOT_WORD_TEXT,
				TextColor3 = function()
					return if isLit() then Palette.White else Palette.Lavender
				end,
				Text = string.upper(slotName),
			}),
			-- Faded out with the flick, eased so it is all but gone before Visible cuts it.
			Parts.Picture(held, {
				Paint = Parts.PaintOf(held, function(lookId: number): { number }
					return Parts.DrawnPaint(state, lookId)
				end),
				Transparency = function()
					local base = if isAsWorn() then AS_WORN_TRANSPARENCY else 0
					return 1 - (1 - base) * (1 - Motion.Out(lifted()))
				end,
			}, {
				Name = "Picture",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local fall = Timing.DROP_FROM * (1 - dropped()) ^ 2
					local rise = Timing.LIFT_TO * Motion.Out(lifted())
					return UDim2.fromOffset(Layout.SLOT_PICTURE.X, Layout.SLOT_PICTURE.Y - math.round(fall + rise))
				end,
				Size = UDim2.fromOffset(Layout.SLOT_PICTURE_BOX, Layout.SLOT_PICTURE_BOX),
				Visible = function()
					return lifted() < 1
				end,
				ZIndex = 4,
				create("UIScale")({
					Scale = function()
						local grown = 1 + Timing.DROP_SCALE * (1 - Motion.Decelerate(dropped()))
						return grown * (1 - 0.4 * lifted()) * (1 + 0.08 * hand.Rise())
					end,
				}),
			}),
			Label({
				Name = "Empty",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.SLOT_PICTURE.X, Layout.SLOT_PICTURE.Y),
				Size = UDim2.fromOffset(size.X, Layout.SLOT_EMPTY_TEXT),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextSize = Layout.SLOT_EMPTY_TEXT,
				TextColor3 = Palette.Lavender,
				Text = function()
					return if isHidden() then "HIDDEN" else "EMPTY"
				end,
				Visible = function()
					return shown() == 0 and lifted() >= 0.6 and stamped() > 0
				end,
				create("UIScale")({
					Scale = function()
						return 1 + (Timing.STAMP_FROM - 1) * (1 - Motion.Decelerate(stamped()))
					end,
				}),
			}),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 7,
				Visible = function()
					return flash() > 0.01
				end,
				BackgroundTransparency = function()
					return 1 - 0.7 * flash()
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			}),
		}),
	}) :: TextButton
end

-- A column's section title (Heading) and its rule over the slots: WEARING, or COSMETICS on its own tab.
local function columnTitle(state: Types.TEquipmentState, isCosmetic: boolean): Frame
	local titleIn = Parts.Dealt(state, Timing.WEARING, ScreenMotion.Timing.FADE)
	local titleSlid = Parts.Dealt(state, Timing.WEARING, ScreenMotion.Timing.TITLE)
	local ruleDrawn = Parts.Dealt(state, Timing.WEARING + ScreenMotion.Timing.RULE_LAG, ScreenMotion.Timing.RULE)
	local left = Layout.COLUMN_LEFT

	return create("Frame")({
		Name = if isCosmetic then "CosmeticsTitle" else "WearingTitle",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = function()
			return Parts.IsLooks(state) == isCosmetic
		end,
		ZIndex = 3,
		Heading.Title("Section", {
			Text = if isCosmetic then "COSMETICS" else "WEARING",
			Glyph = if isCosmetic then EIcons.Hanger else EIcons.Player,
			Align = "Left",
			Slide = function()
				return -math.round(ScreenMotion.Timing.TITLE_SLIDE * (1 - Motion.Decelerate(titleSlid())))
			end,
			Shown = function()
				return Motion.Out(titleIn())
			end,
		}, {
			Name = if isCosmetic then "Cosmetics" else "Wearing",
			Position = UDim2.new(0.5, left, 0, Layout.WEARING_Y),
		}),
		Heading.Rule({
			Width = Layout.SLOT.X,
			Drawn = function()
				return Motion.Decelerate(ruleDrawn())
			end,
			Scale = panelTop.Scale,
		}, {
			Position = UDim2.new(
				0.5,
				left,
				0,
				Layout.WEARING_Y - Heading.Look.SECTION_TITLE / 2 + Heading.Look.SECTION_RULE_GAP
			),
			ZIndex = 4,
		}),
	})
end

function Stage.Build(state: Types.TEquipmentState, actions: Types.TEquipmentActions): { Instance }
	local look = Showcase.Looks.Equipment
	local isRings = look == "Rings"
	local shown = Parts.Shown(state)
	local body = Parts.Shown(state, Timing.AVATAR_DELAY)
	local isActive = function(): boolean
		return state.IsShown()
	end
	-- The copy as the class worn draws it (its size, its marks, its glide or broom), made again as the class, its SHOW
	-- / HIDE or the avatar change, and destroyed once the page is no longer drawn: a gliding or seated one is posed
	-- every frame (BodyPoseController, rideFx).
	local isDrawn = Parts.IsDrawn(state)
	local avatar = source(nil :: Model?)
	vide.effect(function()
		local base = if isDrawn() then state.Avatar() else nil
		local class = DataCore.Classes.ById[state.BodyClass()]
		local areMarksHidden = state.AreMarksHidden()
		vide.untrack(function()
			local old = avatar()
			local copy = nil
			if base then copy = if class then (classAvatar.Dress(base, class, areMarksHidden)) else base:Clone() end
			avatar(copy)
			if old then old:Destroy() end
		end)
	end)
	vide.cleanup(function()
		local last = avatar()
		if last then last:Destroy() end
	end)
	local view, celebrate = avatarTurntable.Build({
		Avatar = avatar,
		IsActive = isActive,
		Shown = body,
		Frame = {
			FloorSize = Layout.FLOOR_SIZE,
			Edge = Layout.EDGE,
			DropFrom = Timing.AVATAR_FROM,
		},
		HasFloorRing = isRings,
	})
	dress(state, avatar, celebrate)

	local art = shown
	local grown = function(): number
		return Timing.RINGS_FROM + (1 - Timing.RINGS_FROM) * art()
	end
	-- The art cheers as a piece or a look is put on: a reveal, as the weapons stage's does for a purchase.
	local cheeredAt = derive(function(): number
		local change = state.Change()
		local changed = if change == "Equip" or change == "Cosmetic" then state.ChangedAt() else -math.huge
		return math.max(changed, state.BrushedAt())
	end)
	local accent = function(): Color3
		local subject = Parts.Subject(state)
		return if subject then Parts.RARITIES[subject.Rarity].Accent else Palette.Grey
	end

	local back, front = avatarTurntable.Art({
		Look = look,
		RingsY = Layout.RINGS_Y,
		OuterRadius = Layout.OUTER_RADIUS,
		InnerRadius = Layout.INNER_RADIUS,
		Diameter = Layout.SHOWCASE,
		FloorSize = Layout.FLOOR_SIZE,
		Edge = Layout.EDGE,
		Shown = art,
		Grown = grown,
		Accent = accent,
		CheeredAt = cheeredAt,
		IsActive = isActive,
	})

	local slots = table.create(#EquipmentCore.SLOTS + #EquipmentCore.LOOK_SLOTS)
	for _, isCosmetic in { false, true } do
		for index in slotsOf(isCosmetic) do
			table.insert(slots, slot(state, actions, index, isCosmetic))
		end
	end

	return {
		-- Under the grid and the panels: the avatar's view spans the whole page (avatarTurntable).
		create("Frame")({
			Name = "Stage",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 1,
			back,
			view,
			front,
		}),
		-- The slots are the pad's to walk (LobbyController's List names this frame), and only theirs: their titles and
		-- rules stand beside them.
		create("Frame")({
			Name = "Columns",
			BackgroundTransparency = 1,
			Visible = Parts.ArePanelsUp(state),
			Size = UDim2.fromScale(1, 1),
			ZIndex = 3,
			columnTitle(state, false),
			columnTitle(state, true),
			create("Frame")({
				Name = "EquipmentSlots",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 3,
				slots,
			}),
		}),
	}
end

return Stage
