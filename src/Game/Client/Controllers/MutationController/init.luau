--!nonstrict
-- The Mutation Lab's part of a match on this player's screen: the shards a kill dropped for them (Mutation.EnergyDropped),
-- each its type's model popping out of the body, hanging and pulled into the player as a coin is (shardDrops), a chip
-- beside the Gold counter counting it as it lands; and the potions they drank as the run started (Mutation.Drunk) or at
-- the trader's (ShowDrunk), on a card over the counter (PotionCard). Both are placed from the counter (HudController/Gold)
-- and drawn at the HUD's scale.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local SettingsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.SettingsController)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local hudLine = require(script.Parent.Parent.Utils.hudLine)
local shardDrops = require(script.Parent.Parent.Utils.shardDrops)
local Gold = require(script.Parent.HudController.Gold)
local PotionCard = require(script.PotionCard)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
-- By the StarterPlayer path: the copy SettingsController writes.
local rewardFlights = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.rewardFlights)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local ServerNetworkMutation = NetworkMeta.Server.Mutation
local LocalPlayer = Players.LocalPlayer
local source = vide.source
local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

-- In px at 1080, under the HUD's scale.
local Layout = table.freeze({
	-- The chip's left middle stands this far off the Gold counter's right middle, so the two share one line and the chip
	-- punches out from the counter's side, never over it.
	CHIP_GAP = 24,
	-- The chip at its narrowest; a longer word (a boss's, a big count) widens it to the right. Its words start at
	-- CHIP_TEXT_X and stand CHIP_TEXT_END clear of its right edge, measured on a label CHIP_TEXT_ROOM wide.
	CHIP_SIZE = Vector2.new(312, 54),
	CHIP_TEXT_X = 60,
	CHIP_TEXT_END = 20,
	CHIP_TEXT_ROOM = 600,
	BOLT = 32,
	-- The picture's middle in from the chip's left: where a shard lands.
	CHIP_PICTURE_X = 32,
	CHIP_TEXT = 22,
	-- How far over the screen's bottom the potions' card ends: over the Gold counter, as a line said over the HUD does (over
	-- first person's health bar too: hudLine.Raised), clear of the glow round it, and OVER_LINE over a line that comes in
	-- while it is up.
	CARD_BOTTOM = Gold.HEIGHT + hudLine.OVER_GOLD + 18,
	OVER_LINE = 16,
	-- Room round a panel inside the group that fades it, for its glow and brackets (a CanvasGroup clips).
	MARGIN = 64,
})

local Timing = table.freeze({
	-- A chip stays this long after its last drop, then fades; another drop of the same kind within it counts up.
	CHIP = 2.6,
	CHIP_IN = 0.2,
	CHIP_OUT = 0.3,
	PUNCH = 0.25,
	-- The longest the potions' card waits for its pictures.
	WARM = 1.5,
})

-- How long what was drunk as the run started lasts, on its card.
local ALL_MATCH = Translate.Mark("ALL MATCH")

local MutationController = {}

local scale = source(1)
-- Seconds on screen: it stands still while the chip and the card are hidden (isUp), so a drop or a potion landing
-- under the upgrade cards waits for them to go instead of running out unseen.
local clock = 0
local now = source(clock)
local motionUntil = -math.huge
-- Sounds of drops that landed while hidden, by name, played as the chip comes back (voice).
local heldSounds: { [string]: boolean } = {}
-- The chip: the kind on it, how many in a row, the last drop's stamp and the first's.
local chipKind = source(0)
local chipCount = source(0)
local chipAt = source(-math.huge)
local chipStartedAt = source(-math.huge)
-- The potions' card: what it tells, when it came and how many seconds after that it leaves.
local cardPlan = source(PotionCard.NOTHING)
local cardAt = source(-math.huge)
local cardLeaveAt = source(0)
-- What it tells next, one at a time, once the line and the toast that stand in its place have gone and its pictures are ready.
type TWaiting = { Told: PotionCard.TTold, AskedAt: number, Held: { ImageLabel } }
local waiting: { TWaiting } = {}
-- Where the waiting one's pictures and the card's own are held (PotionCard.Hold), and the card's.
local holder: Frame? = nil
local cardHeld: { ImageLabel } = {}
local cardSounds = uiSounds.NewScore()

-- The player's body, which the shards fly into.
local selfRoot: BasePart? = nil
-- Drops told this frame, thrown together at the next step grouped by kind, so a blast's shards land a kind at a time
-- and the chip counts each kind up instead of turning to another on every landing.
local dropped: { shardDrops.TDrop } = {}

local function stir(seconds: number)
	motionUntil = math.max(motionUntil, clock + seconds)
end

-- Drawn when the HUD is: the settings screen hides it as it hides the HUD, and so does a boss's intro (UiFade).
local function isUp(): boolean
	return not SettingsController.IsOpen() and UiFade.IsUp()
end

-- `name`'s sound now, or as the chip comes back if hidden: a sound is heard with what it voices, once however many drops
-- landed meanwhile.
local function voice(name: string)
	if isUp() then
		SoundsCore.PlayUINamed("UI.Mutation", name)
	else
		heldSounds[name] = true
	end
end

-- A panel fading as a whole, body and all: the group stands MARGIN out round its holder, so the panel's glow and
-- brackets are not clipped. It is the panel's group for its whole life, never switched on for the way out (a group
-- made mid screen draws nothing for its first frames).
local function fading(shown: () -> number, panel: Frame): CanvasGroup
	return create("CanvasGroup")({
		Name = "Fade",
		Position = UDim2.fromOffset(-Layout.MARGIN, -Layout.MARGIN),
		Size = UDim2.new(1, Layout.MARGIN * 2, 1, Layout.MARGIN * 2),
		BackgroundTransparency = 1,
		GroupTransparency = function()
			return 1 - shown()
		end,
		panel,
	})
end

local function chip(): Frame
	local shown = derive(function(): number
		local since = now() - chipAt()
		local first = now() - chipStartedAt()
		if since < 0 or since > Timing.CHIP then return 0 end
		return math.min(
			Motion.Decelerate(math.clamp(first / Timing.CHIP_IN, 0, 1)),
			(Timing.CHIP - since) / Timing.CHIP_OUT,
			1
		)
	end)
	local punch = derive(function(): number
		return 1 + 0.18 * (1 - Motion.Decelerate(Progress(now(), chipAt(), Timing.PUNCH)))
	end)
	local color = derive(function(): Color3
		local kind = DataCore.Shards.ById[chipKind()]
		return if kind then kind.Color else Palette.White
	end)
	-- The words' drawn width in design px: TextBounds is screen px under every UIScale above the label (the root's, the
	-- chip's punch), so it is read as a share of the label's own drawn width.
	local wordsWidth = source(0)
	local function measure(label: TextLabel)
		local drawn = label.AbsoluteSize.X
		if drawn <= 0 or label.TextBounds.X <= 0 then return end
		wordsWidth(math.ceil(label.TextBounds.X * Layout.CHIP_TEXT_ROOM / drawn))
	end

	return create("Frame")({
		Name = "EnergyChip",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = function()
			return Gold.RIGHT + UDim2.fromOffset(Layout.CHIP_GAP - math.round(24 * (1 - shown())), 0)
		end,
		Size = function()
			local width = Layout.CHIP_TEXT_X + wordsWidth() + Layout.CHIP_TEXT_END
			return UDim2.fromOffset(math.max(Layout.CHIP_SIZE.X, width), Layout.CHIP_SIZE.Y)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			return shown() > 0.01
		end,
		create("UIScale")({
			Scale = function()
				return (0.85 + 0.15 * shown()) * punch()
			end,
		}),
		fading(
			shown,
			Components.Panel({ Glow = color, GlowTransparency = 0.6, HasInsetLine = false }, {
				Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
				Size = UDim2.new(1, -Layout.MARGIN * 2, 1, -Layout.MARGIN * 2),
				Components.Picture(function(): string
					local kind = DataCore.Shards.ById[chipKind()]
					return if kind then kind.Icon else EIcons.Shard
				end, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.CHIP_PICTURE_X, Layout.CHIP_SIZE.Y / 2),
					Size = Components.PictureBox(Layout.BOLT),
					ZIndex = 3,
				}),
				create("TextLabel")({
					Position = UDim2.fromOffset(Layout.CHIP_TEXT_X, (Layout.CHIP_SIZE.Y - Layout.CHIP_TEXT) / 2),
					Size = UDim2.fromOffset(Layout.CHIP_TEXT_ROOM, Layout.CHIP_TEXT),
					BackgroundTransparency = 1,
					FontFace = Font.Display,
					TextSize = Layout.CHIP_TEXT,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextColor3 = color,
					AutoLocalize = false,
					Text = function()
						local kind = DataCore.Shards.ById[chipKind()]
						if not kind then return "" end
						local word = Translate.T(PotionsCore.ShardWord(kind))
						local count = chipCount()
						if count == 1 then return Translate.F("+1 {kind} SHARD", { kind = word }) end
						return Translate.F("+{count} {kind} SHARDS", { count = count, kind = word })
					end,
					vide.action(function(instance: Instance)
						local label = instance :: TextLabel
						label:GetPropertyChangedSignal("TextBounds"):Connect(function()
							measure(label)
						end)
						label:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
							measure(label)
						end)
					end),
					ZIndex = 3,
				}),
			})
		),
	})
end

local function card(): Frame
	return PotionCard.Build({
		Clock = now,
		At = cardAt,
		Plan = cardPlan,
		LeaveAt = cardLeaveAt,
		Bottom = function(): number
			-- Read off its own clock, which runs all the while it is up.
			now()
			local bottom = Layout.CARD_BOTTOM + hudLine.Raised
			return math.round(bottom + hudLine.RoomAt(UiClock.Now(), bottom, Layout.OVER_LINE))
		end,
	})
end

-- A shard of `shardId` arrives: the chip counts it, punched, and sounds. A chip up on another kind turns to this one in
-- place; only a chip that had gone comes in again.
local function land(shardId: number)
	local at = clock
	local isChipUp = at - chipAt() < Timing.CHIP
	local isStacking = isChipUp and chipKind() == shardId
	vide.batch(function()
		if not isStacking then
			chipKind(shardId)
			chipCount(0)
		end
		if not isChipUp then chipStartedAt(at) end
		chipCount(chipCount() + 1)
		chipAt(at)
	end)
	stir(Timing.CHIP + 0.1)
	voice("Soul")
end

-- Throws what dropped since the last step, the chip's own kind first (it carries on counting), then a kind at a time.
-- With REWARD FLIGHTS off, nobody to fly into or past the cap, shardDrops lands it at once.
local function throwDropped()
	local showing = chipKind()
	table.sort(dropped, function(a, b)
		if a.Type == b.Type then return false end
		if a.Type == showing then return true end
		if b.Type == showing then return false end
		return a.Type < b.Type
	end)
	shardDrops.Throw(dropped, if rewardFlights.IsShown then selfRoot else nil, land)
	table.clear(dropped)
end

-- The card told to go (hudLine.IsBannerCut), and the next one waiting brought in once its place is free.
local function stepCard()
	local since = clock - cardAt()
	hudLine.IsBannerUp = since < cardLeaveAt() + PotionCard.LEAVE
	if hudLine.IsBannerUp and hudLine.IsBannerCut and since < cardLeaveAt() then
		cardLeaveAt(since)
		cardSounds.Clear()
	end
	hudLine.IsBannerCut = false
	if not hudLine.IsBannerUp and cardHeld[1] then PotionCard.LetGo(cardHeld) end
	local first = waiting[1]
	if not first or hudLine.IsBannerUp or hudLine.IsUp() or UiClock.Now() < hudLine.ToastUntil then return end
	-- Its pictures are asked for as its turn comes, on a HUD that is drawn.
	if not first.Held[1] and holder then
		first.Held = PotionCard.Hold(first.Told, holder)
		first.AskedAt = UiClock.Now()
	end
	if not PotionCard.IsReady(first.Held) and UiClock.Now() - first.AskedAt < Timing.WARM then return end

	table.remove(waiting, 1)
	cardHeld = first.Held
	local plan = PotionCard.Plan(first.Told, scale())
	if not plan then return end
	hudLine.IsBannerUp = true
	vide.batch(function()
		cardPlan(plan)
		cardLeaveAt(plan.LeaveAt)
		cardAt(clock)
	end)
	stir(plan.LeaveAt + PotionCard.LEAVE + 0.1)
	cardSounds.Clear()
	PotionCard.AddSounds(cardSounds, plan, clock)
end

MutationController.OnStart = function()
	holder = create("Frame")({ Name = "Held", BackgroundTransparency = 1 }) :: Frame
	vide.mount(function()
		return create("ScreenGui")({
			Name = "Mutation",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = 2,
			Enabled = isUp,
			UiFade.Group({
				create("Frame")({
					Name = "Root",
					-- The HUD's own root (HudController's hudRoot): 1 / scale, so under its UIScale it fills the screen.
					Size = function()
						return UDim2.fromScale(1 / scale(), 1 / scale())
					end,
					BackgroundTransparency = 1,
					create("UIScale")({ Scale = scale }),
					holder,
					chip(),
					-- Built once the loading screen has lifted, or as the first potion is told.
					Kept.Later(card, function(): boolean
						return cardAt() > -math.huge
					end),
				}),
			}),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))

	-- The chip's and the card's clock runs only while one is up, and on screen.
	RunService.PreRender:Connect(frameLabel("MutationController", function(dt: number)
		-- The shards are in the world: they fly whatever the HUD is doing, at the match's speed.
		if #dropped > 0 then throwDropped() end
		shardDrops.Step(dt * TimeCore.TimeScale, if rewardFlights.IsShown then selfRoot else nil, land)
		if not isUp() then return end
		-- As the HUD reads its own: it follows the device in hand too, not the screen alone. The card is measured at it.
		if waiting[1] or clock < motionUntil then scale(Theme.HudScale(Workspace.CurrentCamera.ViewportSize.Y)) end
		stepCard()
		if next(heldSounds) then
			for name in heldSounds do
				SoundsCore.PlayUINamed("UI.Mutation", name)
			end
			table.clear(heldSounds)
		end
		if clock >= motionUntil then return end

		local step = math.min(dt, UiClock.MAX_STEP)
		clock += step
		now(clock)
		cardSounds.Step(clock)
	end))
end

MutationController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	selfRoot = character.HumanoidRootPart
end

MutationController.OnSelfCharacterRemoving = function()
	selfRoot = nil
end

ServerNetworkMutation.EnergyDropped.On(function(shardId: number, at: Vector3)
	-- Hidden (the settings, a boss's intro): it lands at once, and the chip waits for the HUD.
	if not isUp() then
		land(shardId)
		return
	end
	dropped[#dropped + 1] = { Type = shardId, At = at }
end)

-- `told` on the card, with what still waits and lasts as long.
local function show(told: PotionCard.TTold)
	local last = waiting[#waiting]
	if last and last.Told.Lasts == told.Lasts then
		table.move(told.List, 1, #told.List, #last.Told.List + 1, last.Told.List)
		PotionCard.LetGo(last.Held)
	else
		table.insert(waiting, { Told = told, AskedAt = 0, Held = {} })
	end
end

-- One potion drunk in the world during the run (the trader's, StallController), as it takes hold; `lasts`: how long
-- (source words).
function MutationController.ShowDrunk(recipeId: number, rarity: number, lasts: string)
	show({ List = { { Recipe = recipeId, Rarity = rarity } }, Lasts = lasts, IsFromHand = true })
end

ServerNetworkMutation.Drunk.On(function(recipeIds: { number }, rarities: { number })
	local list = table.create(#recipeIds)
	for index, recipeId in recipeIds do
		list[index] = { Recipe = recipeId, Rarity = rarities[index] }
	end
	show({ List = list, Lasts = ALL_MATCH, IsFromHand = false })
end)

return Ignis.Register(MutationController)
