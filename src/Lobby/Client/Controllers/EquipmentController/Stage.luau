--!nonstrict
-- The equipment pages' middle (UIMatt.md, Equipment › Stage Container and Wearing Container), on his drawn rects at
-- 1080 with x from the screen's middle: the art behind the avatar (his rings, or the classes stage's Showcase look in
-- the picked thing's rarity, Parts.Accent), the floor, the player's avatar in what the page's dress draws
-- (avatarTurntable), and on EQUIPMENT one column of slots down its left, level with the grid's title row: WEARING (what
-- each slot holds). The avatar stands in the dressing room (dressingRoom) wearing its aura; in a story it stands in a
-- ViewportFrame, which draws no particles, so there an aura is not seen.
--
-- The avatar is a bare copy (init's takeAvatar) grown as the class worn (classAvatar) and dressed here in
-- `state.Dress` on every tab, so a look put on drops onto it the moment it changes, as EquipmentWearController drops it
-- onto the body in the world, and the avatar cheers as it lands. A piece put in a slot whose look is not drawn drops on
-- as a ghost in its rarity's colour, which melts away as the look already there settles again under it: the stats
-- changed, the look did not. The pieces' motion runs on PreRender only while one moves. A painted look is drawn in its
-- paints (lookPaint.Live) and repainted with the paint wave the moment they change, the look knocked.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local equipmentPieces = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.equipmentPieces)
local lookPaint = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.lookPaint)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local animalBox = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.animalBox)
local avatarTurntable = require(script.Parent.Parent.Parent.Utils.avatarTurntable)
local classAvatar = require(script.Parent.Parent.Parent.Utils.classAvatar)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Progress = Motion.Progress
local PIECES = DataCore.Equipment.ById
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
	-- What takes the hand over the body: the stage's own (avatarTurntable's), and on COSMETICS the room from the rail's
	-- right to the panel's left round the body at x 682 (the rail ends at 280, the panel starts at 1180).
	GRAB = 312,
	LOCKER_GRAB = 800,
	FLOOR_SIZE = Vector2.new(440, 80),
	EDGE = 2,
	-- WEARING (a section title, Heading) over the grid's title row, as high as four slots need, its rule
	-- SECTION_RULE_GAP under its top. The column stands between the grid and the avatar, clear of both; under a press a
	-- slot's brackets reach 13 px up, stopping 2 px under the rule.
	WEARING_Y = 214,
	COLUMN_LEFT = -366,
	-- Slots from 40 under the title, 22 apart: an Operate slot's brackets reach 11 px out at a press's peak, past the
	-- next one's at rest (UI.md, "Brackets, picked and side by side"). The four end at 776.
	SLOT_TOPS = { 254, 390, 526, 662 },
	SLOT = Vector2.new(140, 114),
	SLOT_WORD_Y = 10,
	SLOT_WORD_TEXT = 21,
	SLOT_PICTURE = Vector2.new(70, 67),
	SLOT_PICTURE_BOX = 72,
	SLOT_EMPTY_TEXT = 20,
	-- The rect WEARING and its slots stand in (from over its title to under its last slot's brackets), what its fade's
	-- CanvasGroup covers.
	COLUMN_TOP = 160,
	COLUMN_HEIGHT = 660,
})
-- His page, and how far past the column its fade reaches (a slot's brackets at a press).
local PAGE = Vector2.new(1920, 1080)
local COLUMN_MARGIN = 30

-- An empty slot's edge: his violet, this much of it kept.
local EMPTY_SHARE = 0.6
-- The avatar turned further off the front than this (degrees) lights FRONT.
local FRONT_DEG = 1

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
})

-- The ghost of a piece put in a slot whose look is not drawn: as see-through as this while it falls, then gone over
-- MELT once it lands, this much bigger than the look it lands on so the two never share a face.
local Ghost = table.freeze({
	TRANSPARENCY = 0.4,
	MELT = 0.42,
	GROW = 1.06,
})

local Stage = {}

-- Each equipment slot's look slot: the one that draws its piece while the save never set it (EquipmentCore.FOLLOWS).
local FOLLOWED_BY: { [string]: string } = {}
for lookSlot, slotName in EquipmentCore.FOLLOWS do
	FOLLOWED_BY[slotName] = lookSlot
end
table.freeze(FOLLOWED_BY)

type TDressed = {
	Look: EquipmentCore.TLook,
	Parts: { equipmentPieces.TPiece },
	At: number,
	IsLeaving: boolean,
	HasLanded: boolean,
	-- A ghost lands, melts and goes; the look Id it lands on, which settles again under it (0 for none).
	IsGhost: boolean,
	Under: number,
	-- Whether it hides the avatar's own accessories where it is worn (EquipmentCore.Covers).
	Covers: boolean,
	-- The ADJUST values it was put on with, and its painting and the paints it is drawn in.
	Adjust: { number },
	Live: lookPaint.TLive?,
	Paints: { ColorsCore.TPaint }?,
	-- Its moving parts moved as a player's are (EquipmentWearController.Stage): once it has landed, never while it
	-- falls on or is flicked off (the rig writes the same welds: a wing stood there while one piece of it fell).
	IsStaged: boolean,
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

local function isSameAdjust(one: { number }, other: { number }): boolean
	for index, value in one do
		if other[index] ~= value then return false end
	end

	return #one == #other
end

-- A deep copy of `paints`, so a dress changed in place still reads as a change.
local function copyPaints(paints: { ColorsCore.TPaint }): { ColorsCore.TPaint }
	local copy = table.create(#paints)
	for index, paint in paints do
		copy[index] = table.clone(paint)
	end

	return copy
end

-- Dresses the avatar copy in what `state.Dress` draws, on every tab, and keeps it dressed: a look put on by the hand
-- (TChange On, Whole, or an EQUIPMENT answer) drops on and the avatar cheers as it lands; one taken off is flicked away,
-- and one replaced is both. A look moved (ADJUST) is put on again where it now sits, and one repainted is repainted with
-- the paint wave and knocked (TChange Paint). A piece put in a slot whose look is not drawn drops on as a ghost (haunt)
-- that melts as the look under it settles again. A copy just taken is dressed at once. `avatar` is the copy as the class
-- worn draws it (Stage.Build).
local function dress(state: Types.TEquipmentState, avatar: () -> Model?, celebrate: () -> ())
	-- By look Id.
	local dressed: { [number]: TDressed } = {}
	local moving: { TDressed } = {}
	local model: Model? = nil
	local folder: Folder? = nil
	local stepper: RBXScriptConnection? = nil
	-- The movement the copy was last set to (classAvatar.Move); NO_MOVEMENT before a copy's first.
	local NO_MOVEMENT = "None"
	local movement: string? = NO_MOVEMENT
	-- The answer the last ghost was for, and the change the last knock was for: each plays once, however often the
	-- dressing runs after it.
	local hauntedAt = -math.huge
	local knockedAt = -math.huge

	local function destroy(entry: TDressed)
		if entry.Live then entry.Live:Destroy() end
		for _, part in entry.Parts do
			part.Accessory:Destroy()
		end
		local animal = EquipmentCore.AnimalOf(entry.Look)
		if animal and model then animalBox.Shed(model, animal) end
	end

	-- The avatar's own accessories under the looks on and still flicking off are hidden, where those looks cover them:
	-- a hat comes back once the helm that hid it is gone.
	local function cover()
		if not model then return end
		local attachments = {}
		local sitsOn = {}
		local lift: number? = nil
		local function mark(entry: TDressed)
			lift = EquipmentCore.LiftOf(entry.Look) or lift
			for _, part in entry.Parts do
				sitsOn[part.Attachment.Name] = true
				if entry.Covers then attachments[part.Attachment.Name] = true end
			end
			-- An animal worn as a hat covers what a hat does.
			local isHat = EquipmentCore.AnimalOf(entry.Look) ~= nil and entry.Look.Place == "Head"
			if isHat and entry.Covers then attachments.HatAttachment = true end
		end
		for _, entry in dressed do
			mark(entry)
		end
		for _, entry in moving do
			if entry.IsLeaving then mark(entry) end
		end
		equipmentPieces.CoverAvatar(model, attachments, sitsOn, nil, lift)
	end

	-- `entry`'s moving parts (a tail, a jaw, wings, a crown, a jar) moved as a player's are, a rig of its own; or no
	-- longer (`isOn` false), as it goes.
	local function stage(entry: TDressed, isOn: boolean)
		if not model or entry.IsGhost or entry.IsStaged == isOn then return end
		entry.IsStaged = isOn
		EquipmentWearController.Stage(
			model,
			entry.Look.Id,
			if isOn then entry.Parts else nil,
			EquipmentCore.GlowOf(entry.Look, entry.Paints)
		)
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
				local under = if entry.IsGhost then dressed[entry.Under] else nil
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
			if not entry.IsLeaving and not entry.IsGhost then
				stage(entry, true)
				continue
			end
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
		if not stepper then stepper = RunService.PreRender:Connect(frameLabel("EquipmentController.Stage", frame)) end
	end

	-- The knock of a look landing, on a look already on: paint thrown at it.
	local function knock(entry: TDressed)
		move(entry)
		entry.At -= equipmentPieces.ARRIVE_SECONDS
		entry.HasLanded = true
	end

	-- `entry` painted in `paints` (nil: its own colours): with the wave once it has been drawn (`isWaved`), at once as it
	-- goes on. A look in its own colours with no painting yet keeps the model's own texture.
	local function paint(entry: TDressed, paints: { ColorsCore.TPaint }?, isWaved: boolean)
		local drawn = entry.Paints
		if ColorsCore.SamePaints(drawn or {}, paints or {}) then return end
		entry.Paints = if paints then copyPaints(paints) else nil
		if entry.IsStaged and model then
			EquipmentWearController.StageGlow(model, entry.Look.Id, EquipmentCore.GlowOf(entry.Look, entry.Paints))
		end
		if entry.Live then
			entry.Live:Set(paints or {}, isWaved)
			return
		end
		if not paints or ColorsCore.IsAllOwn(paints) then return end
		local handles = table.create(#entry.Parts)
		for _, part in entry.Parts do
			table.insert(handles, part.Handle)
		end
		entry.Live = lookPaint.Live(handles, entry.Look.ModelName, paints)
	end

	local function putOn(look: EquipmentCore.TLook, values: { number }, isMoved: boolean): TDressed?
		if not model or not folder then return nil end
		local adjust, size, spread = EquipmentCore.AdjustFrame(values, equipmentPieces.BodyScale(model))
		local parts = {}
		-- One of the Animal Box's hangs on the body's joints and moves by itself: it is on at once, never falling.
		local animal = EquipmentCore.AnimalOf(look)
		if animal then animalBox.Stage(model, animal, folder, equipmentPieces.BodyScale(model)) end
		for _, accessory in if animal then {} else equipmentPieces.CloneModel(look.ModelName) do
			local part = equipmentPieces.Attach(model, accessory, folder, adjust, size, spread)
			if part then
				table.insert(parts, part)
			else
				accessory:Destroy()
			end
		end

		local entry: TDressed = {
			Look = look,
			Parts = parts,
			At = 0,
			IsLeaving = false,
			HasLanded = not isMoved,
			IsGhost = false,
			Under = 0,
			Covers = EquipmentCore.Covers(look),
			Adjust = table.clone(values),
			IsStaged = false,
		}
		if isMoved and animal then
			entry.HasLanded = true
			celebrate()
		elseif isMoved then
			for _, part in parts do
				equipmentPieces.Step(part, 0, false)
			end
			move(entry)
		end

		return entry
	end

	local function clear()
		for _, entry in dressed do
			stage(entry, false)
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
		local now = state.Dress()
		debug.profilebegin("LockerDress")
		-- An EQUIPMENT answer: what it changes is the hand's, and its ghost is read here.
		local answeredAt = state.ChangedAt()
		vide.untrack(function()
			if copy ~= model then
				clear()
				model = copy
				folder = nil
				movement = NO_MOVEMENT
				-- The class's marks hang in it too: one folder, which the turntable leaves out when it measures the body.
				if copy then folder = classAvatar.WornFolder(copy) :: Folder end
			end
			if not model then return end

			local looks = EquipmentCore.SeenOf(EquipmentCore.DressLooks(now))
			local wanted: { [number]: EquipmentCore.TLook } = {}
			for _, look in looks do
				-- An animal that is ridden is the movement's (classAvatar.Move).
				local isAnimal = EquipmentCore.AnimalOf(look) ~= nil and look.Place ~= "Movement"
				if look.ModelName ~= "" or isAnimal then wanted[look.Id] = look end
			end
			-- A look put on or taken off by the hand moves; a move (ADJUST), a repaint and anything else (a copy just
			-- taken, a Sync) are set straight there.
			local changed = state.Changed()
			local clock = UiClock.Now()
			local isChangeByHand = changed ~= nil and clock - changed.At < Timing.BY_HAND
			local kind = if changed and isChangeByHand then changed.Kind else nil
			local isAnswerByHand = clock - answeredAt < Timing.BY_HAND
			local isMoved = kind == "On" or kind == "Off" or kind == "Whole" or isAnswerByHand
			-- A colour dragged on the picker repaints at once: the wave and the knock wait for it to be let go.
			local isDone = changed == nil or changed.IsDone
			local isWaved = state.IsShown() and kind ~= "Adjust" and isDone

			local scale = equipmentPieces.BodyScale(model)
			for lookId, entry in dressed do
				local values = now.Adjusts[lookId] or EquipmentCore.RestAdjust()
				if wanted[lookId] and isSameAdjust(entry.Adjust, values) then continue end
				if wanted[lookId] then
					-- Moved by ADJUST: its welds and its size written where it now sits.
					local adjust, size, spread = EquipmentCore.AdjustFrame(values, scale)
					local _, wasSize = EquipmentCore.AdjustFrame(entry.Adjust, scale)
					for _, part in entry.Parts do
						equipmentPieces.Readjust(part, adjust, size / wasSize, spread)
					end
					entry.Adjust = table.clone(values)
					-- Its moving parts are measured as its rig is made: a new size makes it again.
					if math.abs(size - wasSize) > 1e-4 and entry.IsStaged and not entry.IsGhost then
						EquipmentWearController.Restage(
							model,
							entry.Look.Id,
							entry.Parts,
							EquipmentCore.GlowOf(entry.Look, entry.Paints)
						)
					end
					continue
				end
				dressed[lookId] = nil
				stage(entry, false)
				if isMoved and #entry.Parts > 0 then
					entry.IsLeaving = true
					move(entry)
				else
					destroy(entry)
				end
			end
			for lookId, look in wanted do
				local entry = dressed[lookId]
				if not entry then
					local values = now.Adjusts[lookId] or EquipmentCore.RestAdjust()
					-- One put on again for ADJUST is not new: it is set straight there.
					entry = putOn(look, values, isMoved and kind ~= "Adjust")
					if not entry then continue end
					dressed[lookId] = entry
					paint(entry, now.Paints[lookId], false)
					-- One falling on is moved once it has landed (frame).
					if not table.find(moving, entry) then stage(entry, true) end
					continue
				end
				paint(entry, now.Paints[lookId], isWaved)
			end
			cover()
			local wantedMovement = EquipmentCore.MovementOf(looks)
			if wantedMovement ~= movement then
				movement = wantedMovement
				classAvatar.Move(model, wantedMovement)
			end

			-- A repaint by the hand knocks the look it paints; the avatar does not cheer for it (the user's, 2026-12-07).
			if changed and kind == "Paint" and isDone and changed.At ~= knockedAt then
				knockedAt = changed.At
				local entry = dressed[changed.Look]
				if entry and not entry.IsLeaving then knock(entry) end
			end

			-- A piece put in a slot whose look is not drawn.
			local put = PIECES[state.ChangedItem()]
			if not isAnswerByHand or state.Change() ~= "Equip" or not put or answeredAt == hauntedAt then return end
			local putLook = EquipmentCore.LookOfPiece[put.Id]
			if table.find(looks, putLook) then return end
			hauntedAt = answeredAt
			local ghost = putOn(putLook, EquipmentCore.RestAdjust(), true)
			if not ghost then return end
			ghost.IsGhost = true
			local followed = FOLLOWED_BY[put.Slot]
			ghost.Under = if followed then now.Slots[followed] or 0 else 0
			haunt(ghost, Parts.RARITIES[put.Rarity].Accent)
		end)
		debug.profileend()
	end)

	vide.cleanup(function()
		clear()
		if stepper then stepper:Disconnect() end
	end)
end

-- One slot of WEARING (the piece it holds): his card in the piece's rarity (his dim violet empty), its slot's word, its
-- picture or EMPTY. A piece put in falls into it, the slot flashes and throws one ring; one taken out is flicked up.
-- Pressing a slot picks what it holds, or its slot's cards when it is empty, and a double press takes it out, as the
-- grid's cards and the slab do.
local function slot(state: Types.TEquipmentState, actions: Types.TEquipmentActions, index: number)
	local slotName = EquipmentCore.SLOTS[index]
	local hand = Hand.React("Operate")
	local isDoubled = Hand.Doubled()
	local delay = Timing.SLOT + Timing.SLOT_STAGGER * (index - 1)
	local dealt = Parts.Dealt(state, delay, Timing.SLOT_IN)
	local landed = Parts.Landing(state, delay)
	-- The piece's Id it holds, 0 for nothing.
	local shown = derive(function(): number
		return state.Equipped()[slotName] or 0
	end)
	-- What was last shown, held while its picture is flicked away.
	local held = source(shown())
	vide.effect(function()
		local key = shown()
		vide.untrack(function()
			if key ~= 0 then held(key) end
		end)
	end)
	-- What the last answer did to this slot: "Drop" (a piece fell in), "Lift" (flicked out), or "" for nothing.
	local gesture = derive(function(): string
		if state.ChangedSlot() ~= slotName then return "" end
		local change = state.Change()
		return if change == "Equip" then "Drop" elseif change == "Unequip" then "Lift" else ""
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
		if gesture() ~= "Drop" then return 0 end
		return Motion.Fade(state.Now(), state.ChangedAt(), Timing.FLASH)
	end)
	local ring = derive(function(): number
		return if gesture() == "Drop" then since(Timing.RING) else 1
	end)
	local accent = derive(function(): Color3
		local piece = PIECES[shown()]
		if not piece then return Parts.Shade(Palette.Violet, EMPTY_SHARE) end
		return Parts.RARITIES[piece.Rarity].Accent
	end)
	local isLit = function(): boolean
		return shown() ~= 0
	end
	local size = Layout.SLOT
	local left = Layout.COLUMN_LEFT

	return Components.Button({
		Name = slotName,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, left + size.X / 2, 0, Layout.SLOT_TOPS[index] + size.Y / 2),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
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
				return Motion.Decelerate(dealt()) * hand.Scale()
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
			create("UIStroke")({ Color = accent, Thickness = 3, Transparency = ring }),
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
			-- Fitted to the card in the player's language.
			Lettered.Words({
				Name = "Word",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(size.X / 2, Layout.SLOT_WORD_Y + Layout.SLOT_WORD_TEXT / 2),
				Size = Layout.SLOT_WORD_TEXT,
				MaxWidth = size.X - 8,
				Color = function(): Color3
					return if isLit() then accent() else Palette.Lavender
				end,
				Text = string.upper(slotName),
				ZIndex = 4,
			}),
			-- Faded out with the flick, eased so it is all but gone before Visible cuts it. The piece's own look (a
			-- piece's Id is its look's), painted as it is worn.
			Parts.Picture(held, {
				Paint = Parts.PaintOf(held, function(lookId: number)
					return state.Saved().Paints[lookId]
				end),
				Transparency = function()
					return Motion.Out(lifted())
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
			Lettered.Words({
				Name = "Empty",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.SLOT_PICTURE.X, Layout.SLOT_PICTURE.Y),
				Size = Layout.SLOT_EMPTY_TEXT,
				MaxWidth = size.X - 8,
				Color = Palette.Lavender,
				Text = "EMPTY",
				ZIndex = 4,
				Visible = function()
					return shown() == 0 and lifted() >= 0.6
				end,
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

-- WEARING (a section title, Heading) and its rule over the slots.
local function columnTitle(state: Types.TEquipmentState): Frame
	local titleIn = Parts.Dealt(state, Timing.WEARING, ScreenMotion.Timing.FADE)
	local titleSlid = Parts.Dealt(state, Timing.WEARING, ScreenMotion.Timing.TITLE)
	local ruleDrawn = Parts.Dealt(state, Timing.WEARING + ScreenMotion.Timing.RULE_LAG, ScreenMotion.Timing.RULE)
	local left = Layout.COLUMN_LEFT

	return create("Frame")({
		Name = "WearingTitle",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Heading.Title("Section", {
			Text = "WEARING",
			Glyph = EIcons.Player,
			Align = "Left",
			Slide = function()
				return -math.round(ScreenMotion.Timing.TITLE_SLIDE * (1 - Motion.Decelerate(titleSlid())))
			end,
			Shown = function()
				return Motion.Out(titleIn())
			end,
		}, {
			Name = "Wearing",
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
	-- The copy as the class worn draws it (its size, its marks, its glide or broom), made again as the class or the
	-- avatar change, and destroyed once the screen is no longer drawn: a gliding or seated one is posed every frame
	-- (BodyPoseController, rideFx). It lives as long as the screen, whatever its tab: the CLASSES page stands it too
	-- on the class worn (StageCopy), so changing tabs never changes the avatar.
	local isDrawn = derive(function(): boolean
		if state.IsScreenUp() then return true end
		return state.Now() - state.ScreenAt() < Parts.Timing.CLOSE
	end)
	local avatar = state.StageCopy
	vide.effect(function()
		local base = if isDrawn() then state.Avatar() else nil
		local class = DataCore.Classes.ById[state.BodyClass()]
		vide.untrack(function()
			local old = avatar()
			local copy = nil
			if base then copy = if class then classAvatar.Dress(base, class) else base:Clone() end
			avatar(copy)
			if old then old:Destroy() end
		end)
	end)
	vide.cleanup(function()
		local last = avatar()
		if last then last:Destroy() end
	end)
	local accent = function(): Color3
		return Parts.Accent(state)
	end
	local view, celebrate, turntable = avatarTurntable.Build({
		Avatar = avatar,
		IsActive = isActive,
		Shown = body,
		Frame = {
			FloorSize = Layout.FLOOR_SIZE,
			Edge = Layout.EDGE,
			DropFrom = Timing.AVATAR_FROM,
		},
		HasFloorRing = isRings,
		Hover = classAvatar.HoverOf,
		View = classAvatar.ViewOf,
		Accent = accent,
		-- The aura the page's dress draws, in its paints.
		Aura = function()
			return classAvatar.AuraOf(state.Dress())
		end,
		Key = function(): string
			return tostring(state.BodyClass())
		end,
		-- On COSMETICS the body stands between the rail and the panel, and all of that takes the hand.
		GrabWidth = function(): number
			return if state.Mode() == "Cosmetics" then Layout.LOCKER_GRAB else Layout.GRAB
		end,
		-- Whatever is put on or painted, the body stays turned as the player left it (the wings turned to be seen).
		IsTurnKept = true,
		-- On COSMETICS it stays turned once let go too, to see a look's back while fitting it, until FRONT.
		KeepsTurn = function(): boolean
			return state.Mode() == "Cosmetics"
		end,
	})
	dress(state, avatar, celebrate)
	-- FRONT, and whether it has anything to do.
	vide.effect(function()
		state.FrontAt()
		vide.untrack(turntable.Home)
	end)
	-- A source skips a write of its own value, so this tells FRONT only as the body crosses the line.
	vide.effect(function()
		local turnDeg = turntable.Turn()
		state.IsTurned(math.abs(turnDeg - 360 * math.round(turnDeg / 360)) > FRONT_DEG)
	end)

	local art = shown
	local grown = function(): number
		return Timing.RINGS_FROM + (1 - Timing.RINGS_FROM) * art()
	end
	-- The art cheers as a piece or a look is put on or repainted: a reveal, as the weapons stage's does for a purchase.
	local cheeredAt = derive(function(): number
		local equipped = if state.Change() == "Equip" then state.ChangedAt() else -math.huge
		local changed = state.Changed()
		local isCheered = changed ~= nil
			and changed.IsDone
			and (changed.Kind == "On" or changed.Kind == "Whole" or changed.Kind == "Paint")
		return math.max(equipped, if changed and isCheered then changed.At else -math.huge)
	end)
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

	-- WEARING's gestures run only while EQUIPMENT's panels are drawn (Parts.ForMode).
	local columnState = Parts.ForMode(state, "Equipment")
	local slots = table.create(#EquipmentCore.SLOTS)
	for index in EquipmentCore.SLOTS do
		slots[index] = slot(columnState, actions, index)
	end
	local arePanelsUp = Parts.ArePanelsUp(state)
	-- WEARING fades and drops as EQUIPMENT comes and goes (Parts.ModeShown).
	local fade, drop = Parts.ModeShown(state, "Equipment")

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
		-- The slots are the pad's to walk (LobbyController's List names this frame), and only theirs: their title and
		-- rule stand beside them. EQUIPMENT's alone: the locker draws its own.
		create("Frame")({
			Name = "Columns",
			BackgroundTransparency = 1,
			Visible = function()
				return arePanelsUp() and fade() > 0
			end,
			Position = function()
				return UDim2.new(0.5, Layout.COLUMN_LEFT - COLUMN_MARGIN, 0, Layout.COLUMN_TOP + drop())
			end,
			Size = UDim2.fromOffset(Layout.SLOT.X + 2 * COLUMN_MARGIN, Layout.COLUMN_HEIGHT),
			ZIndex = 3,
			-- Its own rect only, so the fade's CanvasGroup is no bigger than the column; inside it the page's px.
			create("CanvasGroup")({
				Name = "Fade",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				GroupTransparency = function()
					return 1 - fade()
				end,
				create("Frame")({
					Name = "Page",
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(-(PAGE.X / 2 + Layout.COLUMN_LEFT - COLUMN_MARGIN), -Layout.COLUMN_TOP),
					Size = UDim2.fromOffset(PAGE.X, PAGE.Y),
					columnTitle(columnState),
					create("Frame")({
						Name = "EquipmentSlots",
						BackgroundTransparency = 1,
						Size = UDim2.fromScale(1, 1),
						ZIndex = 3,
						slots,
					}),
				}),
			}),
		}),
	}
end

return Stage
