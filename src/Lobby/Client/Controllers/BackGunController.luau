-- The gun each player wears on their back (Loadout.Worn, BackGunService), drawn on every character by every client: a
-- copy of the gun's model slung across the back. Put on, it swings over the shoulder, small and turned, lands with a
-- knock and rocks still; taken off, it lifts away rolling and shrinks to nothing. A worn gun held in hand (the range)
-- leaves the back for as long as it is held. The copy is drawn outside the character, in its worn pieces' folder
-- (wornLooks: a glow written inside a Humanoid's model rebuilds the whole avatar, VFX.md 76), with its weld to the torso
-- beside it (a copy of the body clones both), and first person hides it with the worn pieces. A book on the back rests as it does shut in hand: its eye cover lit and breathing, shedding light
-- (eyeBookFx.Idle). A boombox on the back plays on as it does at rest in hand: its notes drift off it, its light in
-- its first lamp, and its idle music (boomboxFx.Held, boomboxSounds.Idle). Lobby only: a match shows no back gun.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local GunPaintController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GunPaintController)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local boomboxFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.boomboxFx)
local boomboxSounds = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.boomboxSounds)
local shownBooks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.shownBooks)
local eyeBookFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.eyeBookFx)
local boomboxMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.boomboxMotion)
local eyeBookMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.eyeBookMotion)
local backGunModel = require(script.Parent.Parent.Utils.backGunModel)
local wornLooks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornLooks)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkLoadout = NetworkMeta.Server.Loadout

local GUNS = DataCore.Weapons.ById

local Tune = table.freeze({
	-- On: from over the right shoulder (torso space, studs), this much smaller, turned this far in the back's plane and
	-- tipped this far off it, it falls onto the back in ARRIVE seconds, still picking up speed as it lands, so it
	-- knocks. Then for SETTLE seconds it rocks this many degrees, jellies this share of its size and bounces this far
	-- off the back over the first BOUNCE_SHARE of it.
	ARRIVE = 0.3,
	FROM = Vector3.new(0.9, 2.2, 1.6),
	FROM_SCALE = 0.25,
	FROM_ROLL_DEG = -120,
	FROM_TIP_DEG = 70,
	SETTLE = 0.5,
	ROCK_DEG = 12,
	JELLY = 0.14,
	BOUNCE = 0.35,
	BOUNCE_SHARE = 0.4,
	-- Off: lifting up and back, rolling and shrinking to MIN_SCALE in LEAVE seconds; quicker drawn into the hand.
	LEAVE = 0.3,
	DRAW = 0.16,
	LEAVE_TO = Vector3.new(0, 1.4, 1.8),
	LEAVE_ROLL_DEG = 70,
	MIN_SCALE = 0.05,
	-- Further from the camera than this a gun goes on and off at once and silently.
	MOTION_RANGE = 120,
	-- A book's eye cover glows as the shut book's in hand does (eyeBookMotion's SHUT_GLOW, at EyeBookController's
	-- strength) plus what its rest adds, written when it moves this much.
	BOOK_GLOW = eyeBookMotion.Tune.SHUT_GLOW * 1.6,
	BOOK_GLOW_STEP = 0.05,
})

type TBack = {
	Character: Model,
	Torso: BasePart,
	Gun: TData.TGun,
	Model: Model,
	Weld: Weld,
	Parts: { BasePart },
	-- Every part's to the Handle: a book's eye is on Welds, which shownBooks moves.
	Welds: { WeldConstraint | Weld },
	-- The handle in the torso's space at rest, and the model's scale at full size.
	Slot: CFrame,
	Scale: number,
	-- When the current motion started, whether it is the way off, and how long the way off takes (into the hand is
	-- quicker).
	At: number,
	IsLeaving: boolean,
	LeaveSeconds: number,
	HasKnocked: boolean,
	-- A book's: its hinge (the Handle, the book's own space), its covers' and spine's surfaces (the leaves lie hidden
	-- inside it) and the strength they were last given. Every gun's: whether it rests on the back (lit) rather than
	-- flying on or off.
	Handle: BasePart,
	Surfaces: { SurfaceAppearance },
	Glow: number,
	IsLit: boolean,
	-- A boombox's body, whose top (its deck) its notes drift off.
	Body: BasePart?,
}

type TWearer = {
	Player: Player,
	Character: Model,
	Torso: BasePart,
	Back: TBack?,
	Connections: { RBXScriptConnection },
}

local BackGunController = {}

-- Each player's worn gun as the server last sent it, in the look it is held in (GunsCore.Look); false for none.
local worn: { [Player]: TData.TGun | false } = {}
local wearers: { [Model]: TWearer } = {}
-- Every back in motion, the leaving ones too: the frame loop runs only while this has any.
local moving: { TBack } = {}
-- Each gun's model built once (backGunModel), cloned for every back, and where it sits. Unparented, so they cost
-- nothing.
local templates: { [TData.TGun]: { Model: Model, Fit: backGunModel.TFit } | false } = {}
-- Every book on a back, lit or not.
local books: { TBack } = {}
-- Every boombox on a back, in motion or not, and the lamp its light takes there (its first, as the box at rest in hand).
local boxes: { TBack } = {}
local BOX_LAMP = boomboxFx.Lamp(1)

local function getTemplate(gun: TData.TGun): { Model: Model, Fit: backGunModel.TFit }?
	local cached = templates[gun]
	if cached == nil then
		local model, fit = backGunModel.Build(gun)
		cached = if model and fit then { Model = model, Fit = fit } else false
		templates[gun] = cached
	end

	return cached or nil
end

local function isNearCamera(part: BasePart): boolean
	local offset = part.Position - Workspace.CurrentCamera.CFrame.Position
	return offset:Dot(offset) < Tune.MOTION_RANGE * Tune.MOTION_RANGE
end

-- A book's outside: the covers' and the spine's surfaces, in the empty charge's colour (the held book's at rest).
local function bookSurfacesOf(model: Model): { SurfaceAppearance }
	local surfaces = {}
	for _, surface in model:GetDescendants() do
		if not surface:IsA("SurfaceAppearance") then continue end
		local part = surface.Parent
		local piece = if part and part.Parent ~= model then part.Parent else part
		if not piece or (piece.Name ~= "Front" and piece.Name ~= "Back" and piece.Name ~= "Spine") then continue end
		surface.EmissiveTint = eyeBookFx.ChargeColor(0)
		surfaces[#surfaces + 1] = surface
	end
	return surfaces
end

-- A gun comes to rest on the back or leaves it: a book starts or stops shedding light (its eye keeps its last glow:
-- stopped, it is on its way off the back or destroyed), a boombox its notes and idle music (playBoxes).
local function setLit(back: TBack, isLit: boolean)
	if back.IsLit == isLit then return end
	back.IsLit = isLit
	if not isLit and back.Gun.Hold == "Book" then eyeBookFx.Empty(back) end
end

-- Moved by hand: in motion every part is anchored and unwelded, since scaling or moving a copy welded into a body
-- would drag the body with it.
local function loosen(back: TBack)
	back.Weld.Enabled = false
	for _, weld in back.Welds do
		weld.Enabled = false
	end
	for _, part in back.Parts do
		part.Anchored = true
	end
end

-- Held still on the back: at full size on its slot, welded together and to the torso, and moved by the body like any
-- part of it. The welds go back on before the parts are let go, all in one frame, so no physics step sees it half done.
local function rest(back: TBack)
	back.Model:ScaleTo(back.Scale)
	back.Model:PivotTo(back.Torso.CFrame * back.Slot)
	for _, weld in back.Welds do
		weld.Enabled = true
	end
	back.Weld.C0 = back.Slot
	back.Weld.Enabled = true
	for _, part in back.Parts do
		part.Anchored = false
	end
	setLit(back, true)
end

local function stop(back: TBack)
	local index = table.find(moving, back)
	if not index then return end
	moving[index] = moving[#moving]
	moving[#moving] = nil
end

-- Where `wearer`'s back gun and its weld are drawn: the character's worn pieces' folder, or the character itself
-- before that folder is made.
local function holderOf(wearer: TWearer): Instance
	return wornLooks.Of(wearer.Character) or wearer.Character
end

local function remove(back: TBack)
	stop(back)
	setLit(back, false)
	local index = table.find(books, back)
	if index then
		books[index] = books[#books]
		books[#books] = nil
	end
	local boxIndex = table.find(boxes, back)
	if boxIndex then
		boxes[boxIndex] = boxes[#boxes]
		boxes[#boxes] = nil
		boomboxFx.Drop(back)
		boomboxSounds.Stop(back)
	end
	back.Model:Destroy()
	back.Weld:Destroy()
end

local function putOn(wearer: TWearer, gun: TData.TGun, isMoved: boolean): TBack?
	local template = getTemplate(gun)
	if not template then return nil end

	local torso = wearer.Torso
	local model = template.Model:Clone()
	local weld = Instance.new("Weld")
	weld.Name = "BackGunWeld"
	weld.Part0 = torso
	weld.Part1 = model.PrimaryPart
	weld.Enabled = false

	local parts, welds = {}, {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(parts, item)
		elseif item:IsA("WeldConstraint") or item:IsA("Weld") then
			table.insert(welds, item)
		end
	end

	local back: TBack = {
		Character = wearer.Character,
		Torso = torso,
		Gun = gun,
		Model = model,
		Weld = weld,
		Parts = parts,
		Welds = welds,
		Slot = backGunModel.Slot(template.Fit, torso),
		Scale = model:GetScale(),
		At = os.clock(),
		IsLeaving = false,
		LeaveSeconds = Tune.LEAVE,
		HasKnocked = false,
		Handle = model.PrimaryPart :: BasePart,
		Surfaces = if gun.Hold == "Book" then bookSurfacesOf(model) else {},
		Glow = 0,
		IsLit = false,
		Body = nil,
	}
	GunPaintController.Track(model, wearer.Player, gun)
	if gun.Hold == "Book" then
		shownBooks.Track(model)
		table.insert(books, back)
	end
	if gun.Hold == "Shoulder" then
		local body = model:FindFirstChild("Body", true)
		back.Body = if body and body:IsA("BasePart") then body else nil
		table.insert(boxes, back)
	end
	-- Straight on: the clone is already whole and unanchored, so only the torso's weld is wanted.
	if not isMoved or not isNearCamera(torso) then
		weld.C0 = back.Slot
		weld.Enabled = true
		weld.Parent = holderOf(wearer)
		model.Parent = holderOf(wearer)
		setLit(back, true)
		return back
	end

	loosen(back)
	weld.Parent = holderOf(wearer)
	model.Parent = holderOf(wearer)
	model:ScaleTo(back.Scale * Tune.FROM_SCALE)
	model:PivotTo(torso.CFrame * CFrame.new(Tune.FROM) * back.Slot)
	table.insert(moving, back)
	return back
end

local function takeOff(back: TBack, seconds: number)
	if not isNearCamera(back.Torso) then
		remove(back)
		return
	end

	loosen(back)
	setLit(back, false)
	back.At = os.clock()
	back.IsLeaving = true
	back.LeaveSeconds = seconds
	if not table.find(moving, back) then table.insert(moving, back) end
end

-- One frame of a back's motion; true once it is over.
local function step(back: TBack, now: number): boolean
	local elapsed = now - back.At
	local slot = back.Slot
	if back.IsLeaving then
		-- Flicked off at once (moving and turning fastest as it leaves the back), shrinking ever faster to nothing, so
		-- it is already small when it goes.
		local t = math.clamp(elapsed / back.LeaveSeconds, 0, 1)
		local flicked = Motion.Out(t)
		back.Model:ScaleTo(back.Scale * Motion.Lerp(1, Tune.MIN_SCALE, t * t))
		local offset = CFrame.new(Tune.LEAVE_TO * flicked)
		back.Model:PivotTo(
			back.Torso.CFrame * offset * slot * CFrame.Angles(0, 0, math.rad(Tune.LEAVE_ROLL_DEG * flicked))
		)
		return t >= 1
	end

	local t = math.clamp(elapsed / Tune.ARRIVE, 0, 1)
	local settled = math.clamp((elapsed - Tune.ARRIVE) / Tune.SETTLE, 0, 1)
	if t >= 1 and not back.HasKnocked then
		back.HasKnocked = true
		SoundsCore.PlayNamedOnPart("Weapons.Revolver", "Holster", back.Torso)
	end
	if settled >= 1 then
		rest(back)
		return true
	end

	-- The fall is t squared: still at the shoulder, fastest at the back. It turns and grows early, so it lands square.
	local fallen = t * t
	local turned = 1 - Motion.Decelerate(t)
	local jelly = Motion.Swing(settled)
	local roll = Tune.FROM_ROLL_DEG * turned + Tune.ROCK_DEG * jelly
	local tip = Tune.FROM_TIP_DEG * turned
	local bounce = Tune.BOUNCE * Motion.Bump(settled / Tune.BOUNCE_SHARE)
	local size = Motion.Lerp(Tune.FROM_SCALE, 1, Motion.Decelerate(t)) + Tune.JELLY * jelly
	back.Model:ScaleTo(back.Scale * size)
	back.Model:PivotTo(
		back.Torso.CFrame
			* CFrame.new(Tune.FROM * (1 - fallen) + Vector3.zAxis * bounce)
			* slot
			* CFrame.Angles(math.rad(tip), 0, math.rad(roll))
	)
	return false
end

local function frame()
	if #moving == 0 then return end
	local now = os.clock()
	for index = #moving, 1, -1 do
		local back = moving[index]
		if not step(back, now) then continue end
		moving[index] = moving[#moving]
		moving[#moving] = nil
		if back.IsLeaving then remove(back) end
	end
end

-- Every book resting on a back: its rest drawn on its cover, carried by the Handle (its hinge), its eye lit by it.
local function lightBooks()
	for _, back in books do
		if not back.IsLit then continue end
		local glow = Tune.BOOK_GLOW + eyeBookFx.Idle(back, CFrame.identity, 0, 1, back.Handle)
		if math.abs(glow - back.Glow) < Tune.BOOK_GLOW_STEP then continue end
		back.Glow = glow
		for _, surface in back.Surfaces do
			surface.EmissiveStrength = glow
		end
	end
end

-- Every boombox on a back: resting there, its notes drift off its deck in its first lamp's light and its idle music
-- plays; on its way on or off, both stop.
local function playBoxes(dt: number)
	for _, back in boxes do
		local body = back.Body
		local deck = if body then body.CFrame * Vector3.new(0, body.Size.Y / 2, 0) else back.Handle.Position
		boomboxFx.Held(back, back.Handle, deck, BOX_LAMP, boomboxMotion.Tune.GLOW, false, back.IsLit)
		boomboxSounds.Idle(back, back.Handle, back.IsLit, dt)
	end
end

local function isHolding(character: Model, gun: TData.TGun): boolean
	local tool = character:FindFirstChild(GunsCore.ToolName(gun))
	return tool ~= nil and tool:IsA("Tool")
end

-- Puts on, swaps or takes off the wearer's back gun to match what they wear and hold. `isMoved` false sets it straight
-- there (a character just in), true plays its motion.
local function refresh(wearer: TWearer, isMoved: boolean)
	local gun = worn[wearer.Player] or nil
	local isHeld = gun ~= nil and isHolding(wearer.Character, gun)
	local wanted = if isHeld then nil else gun
	local back = wearer.Back
	if back and back.Gun == wanted then return end

	if back then
		wearer.Back = nil
		if isMoved then
			takeOff(back, if isHeld then Tune.DRAW else Tune.LEAVE)
		else
			remove(back)
		end
	end
	if wanted then wearer.Back = putOn(wearer, wanted, isMoved) end
end

BackGunController.OnStart = function()
	RunService.PreRender:Connect(frameLabel("BackGunController1", frame))
	RunService.PreRender:Connect(frameLabel("BackGunController2", lightBooks))
	RunService.PreRender:Connect(frameLabel("BackGunController3", playBoxes))
end

BackGunController.OnCharacterAdded = function(character: TCharacter.TCharacter)
	local player = Players:GetPlayerFromCharacter(character)
	local torso = character:FindFirstChild("Torso")
	if not player or not torso or not torso:IsA("BasePart") then return end

	local wearer: TWearer = {
		Player = player,
		Character = character,
		Torso = torso,
		Back = nil,
		Connections = {},
	}
	wearers[character] = wearer
	local function onTool(child: Instance)
		if child:IsA("Tool") then refresh(wearer, true) end
	end
	table.insert(wearer.Connections, character.ChildAdded:Connect(onTool))
	table.insert(wearer.Connections, character.ChildRemoved:Connect(onTool))
	refresh(wearer, false)
end :: TCharacterEvents.OnCharacterAdded

BackGunController.OnCharacterRemoving = function(character: TCharacter.TCharacter)
	local wearer = wearers[character]
	if not wearer then return end
	wearers[character] = nil
	for _, connection in wearer.Connections do
		connection:Disconnect()
	end

	-- Its leaving backs go with it.
	for index = #moving, 1, -1 do
		local back = moving[index]
		if back.Character == character then remove(back) end
	end
	if wearer.Back then remove(wearer.Back) end
end :: TCharacterEvents.OnCharacterRemoving

BackGunController.OnPlayerDisconnected = function(player: Player)
	worn[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

-- The first word for a player is what they wore on joining, not a change: their character is often in before their
-- profile loads, so it goes straight on, silently.
ServerNetworkLoadout.Worn.On(function(player: Player, gunId: number, look: number)
	if not player or player.Parent ~= Players then return end
	local isChange = worn[player] ~= nil
	local gun = GUNS[gunId]
	worn[player] = if gun then GunsCore.Look(gun, look) else false
	for _, wearer in wearers do
		if wearer.Player == player then refresh(wearer, isChange) end
	end
end)

return Ignis.Register(BackGunController)
