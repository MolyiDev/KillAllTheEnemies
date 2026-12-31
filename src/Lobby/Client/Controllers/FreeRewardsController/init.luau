-- The free rewards screen on this client, in the lobby (FreeRewardsUI): Roblox's own prompts behind each step, asking
-- FreeRewardsService to pay a step or the prize, and the screen's opening and shutting. Opened through the lobby's
-- swap (Asked) by the plaza's gift and by the prize gun's slab on the weapons screen.
--
-- A claim's Gems are the profile's in the same frame as its answer: they are held back from the HUD's pill (HeldGems)
-- and let through a slice per piece as they fly into it from the step's tag (GemPayout).
local AvatarEditorService = game:GetService("AvatarEditorService")
local ExperienceNotificationService = game:GetService("ExperienceNotificationService")
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local PromptController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.PromptController)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local FreeRewardsCore = require(ReplicatedStorage.Shared.Core.FreeRewardsCore)
local FreeRewardsUI = require(script.FreeRewardsUI)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local weaponReveal = require(StarterPlayer.StarterPlayerScripts.Client.Utils.weaponReveal)
local Types = require(script.FreeRewardsUI.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local ServerNetworkFreeRewards = NetworkMeta.Server.FreeRewards
local ClientNetworkFreeRewards = NetworkMeta.Client.FreeRewards
local LocalPlayer = Players.LocalPlayer
local Status = FreeRewardsCore.Status
local STEPS = FreeRewardsCore.STEPS
local GRAND = FreeRewardsCore.GRAND
local GRAND_GUN = LoadoutCore.ByName[FreeRewardsCore.GRAND_GUN]
local source = vide.source
local create = vide.create

local Tune = table.freeze({
	DESIGN = Vector2.new(1920, 1080),
	-- Over the HUD, under the level plate and the Gems counter (7), as the codes screen: what a step pays is seen
	-- landing in the counter.
	DISPLAY_ORDER = 6,
	MOTION_SECONDS = 1.8,
	LEAVE_SECONDS = FreeRewardsUI.LEAVE_SECONDS,
	-- After a claim is paid, the Gems leave their tag once the card's flash and stamp have landed.
	BURST_DELAY = 0.3,
	-- The last step's Gems are off before the prize lights up.
	READY_DELAY = 0.55,
	-- An answer that never came is given up after this long.
	ANSWER_TIMEOUT = 8,
	-- A Roblox prompt that never answers (the favorite's draw nothing in Studio) lets its step go after this long.
	PROMPT_TIMEOUT = 30,
	-- The plaza's gift: it turns and bobs over its pad while the camera is near, and hops as its prompt is pressed.
	GIFT_TURN_DEG = 40,
	GIFT_BOB = 0.35,
	GIFT_BOB_PERIOD = 2.4,
	GIFT_NEAR = 160,
	GIFT_HOP = 1.6,
	GIFT_HOP_SECONDS = 0.5,
	GIFT_HOP_TURN = 360,
	-- While the screen is up the gift stands open (make_gift.py's OPEN pose, written in the 2.75 units a stud it was first drawn at): the lid and its
	-- bow lifted and tipped about the lid's middle, the big Gem risen out of the box, turning. Eased toward it at
	-- this rate a second, so it opens and shuts smoothly.
	GIFT_LID_MOVE = Vector3.new(0, 4, -0.75) / 2.75,
	GIFT_LID_TURN = Vector3.new(-24, 0, 9),
	GIFT_GEM_RISE = 3.25 / 2.75,
	GIFT_GEM_SPIN = 90,
	GIFT_OPEN_RATE = 7,
})
-- The gift's pieces that open with the lid (make_gift.py's OPEN).
local LID_PIECES = table.freeze({ Lid = true, LoopL = true, LoopR = true })

local MESSAGES = table.freeze({
	Hint = "EVERY STEP PAYS GEMS. DO THEM ALL FOR THE SCAR!",
	Paid = "REWARD CLAIMED!",
	Ready = "EVERY STEP DONE! CLAIM YOUR SCAR!",
	Grand = "THE SCAR IS YOURS! FIND IT IN WEAPONS",
	NotReady = "DO EVERY STEP FIRST",
	FavoriteOff = "FAVORITE THE GAME TO CLAIM IT",
	GroupOff = "JOIN THE GROUP TO CLAIM IT",
	Pending = "YOUR JOIN REQUEST IS PENDING",
	NoAnswer = "NO ANSWER, TRY AGAIN",
	[Status.NotInGroup] = "WE CAN'T SEE YOU IN THE GROUP YET, TRY AGAIN",
	[Status.NotReady] = "DO EVERY STEP FIRST",
	[Status.Failed] = "SOMETHING WENT WRONG, TRY AGAIN",
})

-- What a step whose claim waits for a later visit says: as it is asked for, and pressed again in the same visit.
local ASKED_MESSAGES = table.freeze({
	[FreeRewardsCore.LIKE] = "LEAVE, LIKE THE GAME ON ITS PAGE, THEN COME BACK TO CLAIM",
	[FreeRewardsCore.NOTIFY] = "TURN ON THE BELL ON THE GAME'S PAGE, THEN COME BACK TO CLAIM",
}) :: { [number]: string }
local REJOIN_MESSAGES = table.freeze({
	[FreeRewardsCore.LIKE] = "LIKE THE GAME, THEN REJOIN TO CLAIM IT",
	[FreeRewardsCore.NOTIFY] = "TURN ON THE BELL, THEN REJOIN TO CLAIM IT",
}) :: { [number]: string }

local function buildState(): Types.TFreeRewardsState
	local steps = table.create(#STEPS)
	for index in STEPS do
		steps[index] = {
			Status = source("Go" :: Types.TStepStatus),
			DoneAt = source(-math.huge),
			NudgedAt = source(-math.huge),
		}
	end

	return {
		Scale = source(1),
		Now = source(UiClock.Now()),
		Breath = source(UiClock.Now()),
		IsOpen = source(false),
		ToggledAt = source(-math.huge),
		Steps = steps,
		IsGrandDone = source(false),
		IsGrandWaiting = source(false),
		GrandAt = source(-math.huge),
		IsGunOut = source(false),
		ReadyAt = source(-math.huge),
		GrandNudgedAt = source(-math.huge),
		Message = source(MESSAGES.Hint),
		MessageKind = source("Hint" :: "Hint" | "Bad" | "Good"),
		MessageAt = source(-math.huge),
	}
end

local state = buildState()
local stir = UiClock.Motion(state.Now)

-- The claims last answered by the server (FreeRewardsCore.Mask).
local mask = 0
-- UiClock time the claim out was sent, by index; nil for none out.
local askedAt: { [number]: number } = {}
-- UiClock time each step's Roblox prompt was asked for, by index; nil once it answered.
local promptedAt: { [number]: number } = {}
-- Claims paid whose Gems are still to fly: index -> UiClock time to throw them.
local burstAt: { [number]: number } = {}
-- When the prize lights up after the last step's Gems.
local readyCueAt = math.huge

-- What the HUD's pill is held back by: each claim's Gems still owed, by index.
local owing: { [number]: number } = {}
local heldGems = source(0)
local isLandingGems = source(false)
local gemsTarget: GuiObject? = nil
local payout: GemPayout.TPayout? = nil
local stepGlyphs: { ImageLabel } = {}
local grandGlyph: ImageLabel? = nil
-- The prize's gun as it is drawn on its card: what it is revealed out of.
local gunPicture: GuiObject? = nil

-- Set while Roblox's favorite or community prompt is up: asking again while one is throws.
local isPrompting = false

-- The plaza's gift (FreeRewardsCore.GIFT under the pad), where it rests, and when it last hopped. The lobby streams,
-- so it is looked for again whenever it is gone.
local gift: Model? = nil
local giftRest: CFrame? = nil
local giftHopAt = -math.huge
-- Its pieces (a MeshPart each), each one's place in the model at rest and its Pivot in the model's space, and how
-- open it stands (0 to 1).
local giftParts: { BasePart } = {}
local giftPartRest: { CFrame } = {}
local giftPartPivot: { Vector3 } = {}
local giftPartCFrames: { CFrame } = {}
local giftOpen = 0
local giftSteppedAt = os.clock()

local FreeRewardsController = {}

-- The screen asked for (the plaza's gift): the lobby swaps it in (LobbyController).
FreeRewardsController.Asked = Signal.new()

-- Whether the screen is up. Reads a vide source.
function FreeRewardsController.IsOpen(): boolean
	return state.IsOpen()
end

-- The Gems claims paid that have not flown into the HUD's pill yet. Reads a vide source.
function FreeRewardsController.HeldGems(): number
	return heldGems()
end

-- Whether Gems are landing in the pill now. Reads a vide source.
function FreeRewardsController.IsLandingGems(): boolean
	return isLandingGems()
end

-- Where the Gems fly to: the glyph on the lobby HUD's Gems pill.
function FreeRewardsController.SetGemsTarget(glyph: GuiObject)
	gemsTarget = glyph
end

local function say(text: string, kind: "Hint" | "Bad" | "Good")
	local now = UiClock.Now()
	vide.batch(function()
		state.Message(text)
		state.MessageKind(kind)
		state.MessageAt(now)
	end)
	stir(now + 0.4)
end

local function updateHeld()
	local total = 0
	for _, owed in owing do
		total += owed
	end
	heldGems(total)
end

function FreeRewardsController.Open()
	if state.IsOpen() then return end
	local now = UiClock.Now()
	vide.batch(function()
		state.IsOpen(true)
		state.ToggledAt(now)
		state.Message(
			if FreeRewardsCore.Done(mask) >= #STEPS and not FreeRewardsCore.Has(mask, GRAND)
				then MESSAGES.Ready
				else MESSAGES.Hint
		)
		state.MessageKind("Hint")
		state.MessageAt(-math.huge)
	end)
	if not FreeRewardsCore.Has(mask, GRAND) then weaponReveal.Warm(GRAND_GUN) end
	CameraController.SetMouseFreed("FreeRewards", true)
	stir(now + Tune.MOTION_SECONDS)
	uiSounds.Play("Open")
end

function FreeRewardsController.Close()
	if not state.IsOpen() then return end
	vide.batch(function()
		state.IsOpen(false)
		state.ToggledAt(UiClock.Now())
	end)
	CameraController.SetMouseFreed("FreeRewards", false)
	stir(UiClock.Now() + Tune.MOTION_SECONDS)
end

local function nudge(index: number, text: string?)
	local now = UiClock.Now()
	if index == GRAND then
		state.GrandNudgedAt(now)
	else
		state.Steps[index].NudgedAt(now)
	end
	stir(now + 0.6)
	if text then say(text, "Bad") end
	uiSounds.Play("Back")
end

-- Step `index`'s button back to Go, with `text` (nil for nothing said).
local function calm(index: number, text: string?)
	promptedAt[index] = nil
	local step = state.Steps[index]
	if step.Status() == "Done" then return end
	step.Status("Go")
	if text then nudge(index, text) end
end

-- Step `index` waiting on Roblox's prompt.
local function prompting(index: number)
	promptedAt[index] = UiClock.Now()
	state.Steps[index].Status("Waiting")
end

local function send(index: number)
	promptedAt[index] = nil
	askedAt[index] = UiClock.Now()
	if index == GRAND then
		state.IsGrandWaiting(true)
	else
		state.Steps[index].Status("Waiting")
	end
	ClientNetworkFreeRewards.Claim.Fire(index)
end

-- Roblox has no way for a game to ask for a like or check one: the first press is sent to be written down, and the
-- claim opens in the player's next visit (the server's answer, FreeRewardsCore.Status.Asked). Pressed again in this
-- visit, it says so without asking.
local function claimLike(index: number)
	if state.Steps[index].Status() == "Asked" then
		nudge(index, REJOIN_MESSAGES[index])
		return
	end
	send(index)
end

-- Roblox's own favorite prompt; cancelling it claims nothing. GetFavoriteAsync needs inventory read access, which is
-- asked for every session first: without it, a place favorited before answers PromptSetFavorite with nothing at all.
local function claimFavorite(index: number)
	if isPrompting then return end
	isPrompting = true
	prompting(index)

	local function favorite()
		local connection: RBXScriptConnection? = nil
		connection = AvatarEditorService.PromptSetFavoriteCompleted:Connect(function(result: Enum.AvatarPromptResult)
			if connection then connection:Disconnect() end
			isPrompting = false
			if result == Enum.AvatarPromptResult.Success then
				send(index)
			else
				calm(index, MESSAGES.FavoriteOff)
			end
		end)
		local isAsked = pcall(
			AvatarEditorService.PromptSetFavorite,
			AvatarEditorService,
			EPlaceIds.Lobby,
			Enum.AvatarItemType.Asset,
			true
		)
		if isAsked then return end
		if connection then connection:Disconnect() end
		isPrompting = false
		calm(index, MESSAGES[Status.Failed])
	end

	local access: RBXScriptConnection? = nil
	access = AvatarEditorService.PromptAllowInventoryReadAccessCompleted:Connect(
		function(result: Enum.AvatarPromptResult)
			if access then access:Disconnect() end
			if result == Enum.AvatarPromptResult.Success then
				local isRead, isFavorited = pcall(
					AvatarEditorService.GetFavoriteAsync,
					AvatarEditorService,
					EPlaceIds.Lobby,
					Enum.AvatarItemType.Asset
				)
				if isRead and isFavorited then
					isPrompting = false
					send(index)
					return
				end
			end
			favorite()
		end
	)
	local isAsked = pcall(AvatarEditorService.PromptAllowInventoryReadAccess, AvatarEditorService)
	if isAsked then return end
	if access then access:Disconnect() end
	favorite()
end

-- Roblox's notifications prompt, when it can be shown (not when they are on already, when it was shown in the last 30
-- days, or to an account Roblox shows none to). Either way the server is asked after it: only it can tell whether they
-- are on (FreeRewardsService), so nothing here decides.
local function canPromptNotify(): boolean
	local isAnswered, canPrompt =
		pcall(ExperienceNotificationService.CanPromptOptInAsync, ExperienceNotificationService)
	return isAnswered and canPrompt == true
end

local function claimNotify(index: number)
	prompting(index)
	-- Asked for in an earlier visit: its claim is open, nothing left to ask.
	if FreeRewardsCore.Has(mask, FreeRewardsCore.READY_BITS[index]) or not canPromptNotify() then
		send(index)
		return
	end

	local connection: RBXScriptConnection? = nil
	connection = ExperienceNotificationService.OptInPromptClosed:Connect(function()
		if connection then connection:Disconnect() end
		send(index)
	end)
	local isAsked = pcall(ExperienceNotificationService.PromptOptIn, ExperienceNotificationService)
	if isAsked then return end
	if connection then connection:Disconnect() end
	send(index)
end

-- Roblox's community prompt, which yields until it closes. The server checks the membership again before paying.
local function claimGroup(index: number)
	if isPrompting then return end
	isPrompting = true
	prompting(index)
	local isAsked, result = pcall(GroupService.PromptJoinAsync, GroupService, FreeRewardsCore.GROUP_ID)
	isPrompting = false
	if not isAsked then
		calm(index, MESSAGES[Status.Failed])
		return
	end
	if result == Enum.GroupMembershipStatus.Joined or result == Enum.GroupMembershipStatus.AlreadyMember then
		send(index)
	elseif result == Enum.GroupMembershipStatus.JoinRequestPending then
		calm(index, MESSAGES.Pending)
	else
		calm(index, MESSAGES.GroupOff)
	end
end

local CLAIMS = table.freeze({
	Like = claimLike,
	Favorite = claimFavorite,
	Notify = claimNotify,
	Group = claimGroup,
})

local actions: Types.TFreeRewardsActions = {
	Close = FreeRewardsController.Close,
	-- Checked here first only to answer at once: the server checks it all again.
	Press = function(index: number)
		if index == GRAND then
			if state.IsGrandDone() or state.IsGrandWaiting() then return end
			if FreeRewardsCore.Done(mask) < #STEPS then
				nudge(GRAND, MESSAGES.NotReady)
				return
			end
			send(GRAND)
			return
		end

		local step = STEPS[index]
		local status = state.Steps[index].Status()
		if not step or status == "Done" or status == "Waiting" then return end
		task.spawn(CLAIMS[step.Key], index)
	end,
}

-- Every step, and the prize, as `mask` has them; a claim out keeps its button waiting for its own answer.
local function applyMask()
	vide.batch(function()
		for index, step in state.Steps do
			if step.Status() == "Waiting" and (askedAt[index] or promptedAt[index]) then continue end
			if FreeRewardsCore.Has(mask, index) then
				step.Status("Done")
			elseif
				FreeRewardsCore.ASKED_KEYS[index] and FreeRewardsCore.Has(mask, FreeRewardsCore.READY_BITS[index])
			then
				step.Status("Ready")
			elseif
				FreeRewardsCore.ASKED_KEYS[index] and FreeRewardsCore.Has(mask, FreeRewardsCore.ASKED_BITS[index])
			then
				step.Status("Asked")
			else
				step.Status("Go")
			end
		end
		if not askedAt[GRAND] then state.IsGrandDone(FreeRewardsCore.Has(mask, GRAND)) end
	end)
end

-- Claim `index` done, `status` saying whether just now: its card stamped, or the prize's gun turned, and its Gems thrown
-- after (`canFly`).
local function paid(index: number, status: number, canFly: boolean)
	local now = UiClock.Now()
	vide.batch(function()
		if index == GRAND then
			state.IsGrandWaiting(false)
			state.IsGrandDone(true)
			if status == Status.Paid then state.GrandAt(now) end
		else
			local step = state.Steps[index]
			step.Status("Done")
			if status == Status.Paid then step.DoneAt(now) end
		end
	end)
	applyMask()
	if status ~= Status.Paid then return end

	-- The Gems wait for the stamp, then fly.
	if canFly then burstAt[index] = now + Tune.BURST_DELAY end
	if index == GRAND then
		say(MESSAGES.Grand, "Good")
	else
		local isLast = FreeRewardsCore.Done(mask) >= #STEPS and not FreeRewardsCore.Has(mask, GRAND)
		say(if isLast then MESSAGES.Ready else MESSAGES.Paid, "Good")
		if isLast then readyCueAt = now + Tune.READY_DELAY end
		uiSounds.Reward("Rare")
	end
	stir(now + Tune.MOTION_SECONDS)
end

-- The answer to a claim: a paid step stamps its card and throws its Gems; the prize's gun is
-- revealed (weaponReveal), then turns on its card and throws its own.
local function answer(index: number, status: number, gems: number)
	askedAt[index] = nil
	local now = UiClock.Now()
	-- Written down (the like, notifications not seen on): its claim opens next visit.
	if status == Status.Asked or status == Status.Rejoin then
		applyMask()
		local step = state.Steps[index]
		step.Status("Asked")
		step.NudgedAt(now)
		say(if status == Status.Asked then ASKED_MESSAGES[index] else REJOIN_MESSAGES[index], "Hint")
		stir(now + 0.6)
		if state.IsOpen() then uiSounds.Play("Deal") end
		return
	end
	if status ~= Status.Paid and status ~= Status.Already then
		vide.batch(function()
			if index == GRAND then
				state.IsGrandWaiting(false)
			else
				calm(index)
			end
		end)
		if state.IsOpen() then nudge(index, MESSAGES[status] or MESSAGES[Status.Failed]) end
		applyMask()
		return
	end

	-- Held from the HUD's counter at once: the profile has them already. With the screen shut or no counter, it has them
	-- now.
	local canFly = status == Status.Paid
		and gems > 0
		and state.IsOpen()
		and gemsTarget ~= nil
		and gemsTarget.Parent ~= nil
	if canFly then owing[index] = gems end
	updateHeld()

	local picture = gunPicture
	if index == GRAND and status == Status.Paid and picture and state.IsOpen() then
		-- The gun is revealed out of the prize's card first, which is claimed as it slams back in. Its grant has put it in
		-- its tier (FreeRewardsCore.PrizesOf).
		state.IsGunOut(true)
		weaponReveal.Play(GRAND_GUN, picture, function()
			state.IsGunOut(false)
			paid(index, status, canFly)
		end, { IsWorn = true })
		return
	end
	paid(index, status, canFly)
end

local function throw(index: number, now: number)
	local current = payout
	local glyph = if index == GRAND then grandGlyph else stepGlyphs[index]
	local owed = owing[index]
	if not owed then return end
	if not current or not glyph or not state.IsOpen() then
		owing[index] = nil
		updateHeld()
		return
	end
	isLandingGems(true)
	current.Burst(glyph.AbsolutePosition + glyph.AbsoluteSize / 2, owed, now, function(left: number)
		owing[index] = if left > 0 then left else nil
		updateHeld()
	end)
end

-- Each frame: Gems thrown when their stamp has landed, the prize lit after the last step, a lost answer given up on,
-- and the idle loops' clock while the screen is up.
local function step(now: number)
	for index, at in burstAt do
		if now < at then continue end
		burstAt[index] = nil
		throw(index, now)
	end

	if now >= readyCueAt then
		readyCueAt = math.huge
		state.ReadyAt(now)
		stir(now + Tune.MOTION_SECONDS)
		if state.IsOpen() then uiSounds.Reveal("Legendary") end
	end

	for index, at in promptedAt do
		if now - at <= Tune.PROMPT_TIMEOUT then continue end
		isPrompting = false
		calm(index)
	end

	for index, at in askedAt do
		if now - at <= Tune.ANSWER_TIMEOUT then continue end
		answer(index, Status.Failed, 0)
		say(MESSAGES.NoAnswer, "Bad")
	end

	if state.IsOpen() then state.Breath(now) end
end

local function findGift(): Model?
	if gift and gift.Parent then return gift end
	local lobby = Workspace:FindFirstChild("Lobby")
	local map = if lobby then lobby:FindFirstChild("Map") else nil
	local extra = if map then map:FindFirstChild("Extra") else nil
	local pad = if extra then extra:FindFirstChild(FreeRewardsCore.PAD) else nil
	local found = if pad then pad:FindFirstChild(FreeRewardsCore.GIFT) else nil
	if not found or not found:IsA("Model") then return nil end
	-- Its base, upright: under the Body's middle, level with its lowest part's bottom, read off the parts as they stand
	-- (the model's pivot is not trusted: the uploaded Body carried the FBX importer's turn in its PivotOffset, and
	-- building on it laid the gift on its side).
	local body = found:FindFirstChild("Body")
	if not body or not body:IsA("BasePart") then return nil end
	local bottom = math.huge
	for _, part in found:GetChildren() do
		if part:IsA("BasePart") then bottom = math.min(bottom, part.Position.Y - part.Size.Y / 2) end
	end
	local rest = CFrame.new(body.Position.X, bottom, body.Position.Z)
	gift = found
	giftRest = rest
	table.clear(giftParts)
	table.clear(giftPartRest)
	table.clear(giftPartPivot)
	table.clear(giftPartCFrames)
	local count = 0
	for _, part in found:GetChildren() do
		if not part:IsA("BasePart") then continue end
		count += 1
		giftParts[count] = part
		giftPartRest[count] = rest:ToObjectSpace(part.CFrame)
		local pivot = part:FindFirstChild("Pivot")
		giftPartPivot[count] = if pivot and pivot:IsA("Attachment")
			then rest:PointToObjectSpace(pivot.WorldPosition)
			else Vector3.zero
		giftPartCFrames[count] = part.CFrame
	end
	return found
end

-- Piece `index` of the gift in the model's space, `open` (0 to 1) of the way to the OPEN pose at `clock`.
local function giftPiece(index: number, open: number, clock: number): CFrame
	local rest = giftPartRest[index]
	if open <= 0 then return rest end
	local name = giftParts[index].Name
	local about = giftPartPivot[index]
	if LID_PIECES[name] then
		local turn = Tune.GIFT_LID_TURN * open
		-- Blockbench's group turn: about X first, then Y, then Z (make_gift.py's poses are written in it).
		local posed = CFrame.new(about + Tune.GIFT_LID_MOVE * open)
			* CFrame.Angles(0, 0, math.rad(turn.Z))
			* CFrame.Angles(0, math.rad(turn.Y), 0)
			* CFrame.Angles(math.rad(turn.X), 0, 0)
			* CFrame.new(-about)
		return posed * rest
	elseif name == "Gem" then
		local spin = math.rad(Tune.GIFT_GEM_SPIN * clock) * open
		local posed = CFrame.new(about + Vector3.new(0, Tune.GIFT_GEM_RISE * open, 0))
			* CFrame.Angles(0, spin, 0)
			* CFrame.new(-about)
		return posed * rest
	end
	return rest
end

-- The gift turned and bobbed about where it rests, only while the camera is near enough to see it move: it is the
-- client's alone (anchored, never written back), so the server's copy stays where it was built.
local function stepGift(clock: number)
	local dt = math.min(clock - giftSteppedAt, 0.1)
	giftSteppedAt = clock
	local model = findGift()
	local rest = giftRest
	if not model or not rest then return end
	local camera = Workspace.CurrentCamera
	if (camera.CFrame.Position - rest.Position).Magnitude > Tune.GIFT_NEAR then return end

	local target = if state.IsOpen() then 1 else 0
	giftOpen += (target - giftOpen) * (1 - math.exp(-Tune.GIFT_OPEN_RATE * dt))
	if math.abs(target - giftOpen) < 0.001 then giftOpen = target end

	local hop = math.clamp((clock - giftHopAt) / Tune.GIFT_HOP_SECONDS, 0, 1)
	local lift = Tune.GIFT_BOB * math.sin(clock * 2 * math.pi / Tune.GIFT_BOB_PERIOD)
		+ Tune.GIFT_HOP * 4 * hop * (1 - hop)
	local turn = Tune.GIFT_TURN_DEG * clock + Tune.GIFT_HOP_TURN * (1 - (1 - hop) ^ 3)
	local base = rest * CFrame.new(0, lift, 0) * CFrame.Angles(0, math.rad(turn % 360), 0)
	for index in giftParts do
		giftPartCFrames[index] = base * giftPiece(index, giftOpen, clock)
	end
	Workspace:BulkMoveTo(giftParts, giftPartCFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	state.Scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
end

FreeRewardsController.OnStart = function()
	PromptController.Draw(FreeRewardsCore.PROMPT, EIcons.GiftBox)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if player ~= LocalPlayer or prompt.Name ~= FreeRewardsCore.PROMPT then return end
		giftHopAt = os.clock()
		FreeRewardsController.Asked:Fire()
	end)

	GamepadController.Screen({
		IsOpen = FreeRewardsController.IsOpen,
		Close = FreeRewardsController.Close,
		Bench = { Open = FreeRewardsController.Open },
		First = GamepadController.FirstIn("FreeRewards", { "Button", "Claim", "Exit" }),
		Root = GamepadController.RootOf("FreeRewards"),
		Gui = "FreeRewards",
	})

	local isPayingOut = source(false)
	Kept.Mount(function()
		-- Drawn only while it is up, still leaving, or its Gems are still in the air: shut, it costs nothing.
		local isDrawn = vide.derive(function(): boolean
			return state.IsOpen() or state.Now() - state.ToggledAt() < Tune.LEAVE_SECONDS or isPayingOut()
		end)
		local built = GemPayout.Build(state.Scale, function(): Vector2?
			local glyph = gemsTarget
			if not glyph or not glyph.Parent then return nil end
			return glyph.AbsolutePosition + glyph.AbsoluteSize / 2
		end)
		payout = built
		local children, glyphs, prizeGlyph, gunPiece = FreeRewardsUI.Build(state, actions)
		stepGlyphs = glyphs
		grandGlyph = prizeGlyph
		gunPicture = gunPiece

		return create("ScreenGui")({
			Name = "FreeRewards",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = Tune.DISPLAY_ORDER,
			Enabled = isDrawn,
			children,
			built.Layer,
		})
	end, LocalPlayer:WaitForChild("PlayerGui"), state.IsOpen)

	RunService.PreRender:Connect(frameLabel("FreeRewardsController", function()
		local now = UiClock.Now()
		vide.batch(function()
			step(now)
		end)

		stepGift(os.clock())

		local current = payout
		local isBusy = current ~= nil and current.Step(now)
		if isBusy ~= isPayingOut() then isPayingOut(isBusy) end
		if not isBusy and isLandingGems() then isLandingGems(false) end
	end))

	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	updateScale()
end

ServerNetworkFreeRewards.State.On(function(claimed: number)
	mask = claimed
	applyMask()
end)

-- Every Claim is answered, in the same frame as the State and the profile it changed: the Gems are held back from
-- the HUD at once, before it draws them.
ServerNetworkFreeRewards.Claimed.On(function(index: number, status: number, gems: number)
	if not askedAt[index] then return end
	answer(index, status, gems)
end)

return Ignis.Register(FreeRewardsController)
