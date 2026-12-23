-- WELCOME BACK: the gift for coming back after days away (ComebackService decides). It opens by itself in the lobby
-- once the loading screen has lifted and nothing covers it, before the daily screen opens by itself, and only one press
-- shuts it: THANKS, GOOBER! (B does the same), which asks for the gift. Paid, the Gems fly to the counter, the wheel
-- and the flask to the daily screen's button and the LAB, and GOOBER's screen goes out over the lobby.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local BlurController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BlurController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local ProfileController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ProfileController)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local LobbyController = require(script.Parent.LobbyController)
local ShopController = require(script.Parent.ShopController)
local Prizes = require(script.Prizes)
local Screen = require(script.Screen)
local Timing = require(script.Timing)
local Types = require(script.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)

local ServerNetworkComeback = NetworkMeta.Server.Comeback
local ClientNetworkComeback = NetworkMeta.Client.Comeback
local LocalPlayer = Players.LocalPlayer
local source = vide.source
local create = vide.create
local Open = Timing.Open
local Taken = Timing.Taken

local Tune = table.freeze({
	DESIGN = Vector2.new(1920, 1080),
	-- Beside the lobby's other screens: over the HUD, under the Gems counter.
	DISPLAY_ORDER = 5,
	-- It opens this long after the lobby has been clear. The daily screen opens by itself later than this
	-- (LobbyController: once the HUD has arrived), and not while this one is wanted (HoldCalls).
	CLEAR_SECONDS = 0.25,
	-- An answer that never comes: the gift stays owed, and the screen lets them go.
	ANSWER_SECONDS = 6,
	-- The daily screen waits this long after it shuts, for what is still landing in the lobby.
	AFTER_SECONDS = 1.6,
	-- The weapon's card and the button come in quieter than the streak's card.
	QUIET_DB = -4,
})

local ComebackController = {}

local state: Types.TState = {
	Scale = source(1),
	Screen = source(Tune.DESIGN),
	Now = source(UiClock.Now()),
	IsOpen = source(false),
	OpenedAt = source(math.huge),
	TakenAt = source(math.huge),
	PressedAt = source(math.huge),
	HurriedAt = source(math.huge),
}
-- Drawn from the opening until the last thing has landed: built as it opens and let go after, since it is seen once in
-- weeks.
local isDrawn = source(false)
local heldGems = source(0)
local isLanding = source(false)

-- What the server says is owed now (nil: nothing), and what the screen up was opened with.
local owed: { Prizes: { Types.TPrizeCard }, Slipped: number, Day: number, GunId: number }? = nil
local view: Types.TView? = nil
local screen: Screen.TScreen? = nil
local payout: GemPayout.TPayout? = nil
-- The lobby's LAB flask, once found (actions.KeptAt).
local flask: GuiObject? = nil
local clearSince = math.huge
local paidGems = 0
local hasBurst = false
local score = uiSounds.NewScore()

-- Whether the screen is up. Reads a vide source.
function ComebackController.IsOpen(): boolean
	return state.IsOpen()
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	local scale = math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01)
	state.Scale(scale)
	state.Screen(viewport / scale)
end

-- A lobby button's middle on the page, nil while it is not drawn.
local function onPage(button: GuiObject?): Vector2?
	local gui = if button then button:FindFirstAncestorWhichIsA("ScreenGui") else nil
	local own = LocalPlayer.PlayerGui:FindFirstChild("Comeback")
	if not button or not gui or not own then return nil end
	local size = own.AbsoluteSize
	local at = button.AbsolutePosition + button.AbsoluteSize / 2 - own.AbsolutePosition
	return (at - size / 2) / state.Scale() + Tune.DESIGN / 2
end

-- Shuts it: the lobby comes back under what is still landing, and the daily screen waits for it.
local function shut()
	if not state.IsOpen() then return end
	LobbyController.HoldCalls(Tune.AFTER_SECONDS)
	state.IsOpen(false)
	SoundsCore.SetMuffled("Comeback", false)
	BlurController.SetBlurred("Comeback", false)
end

local function finish()
	shut()
	heldGems(0)
	isLanding(false)
	score.Clear()
	isDrawn(false)
	screen = nil
end

-- One of the screen's own sounds, each baked on Timing's beats: a change there asks for a new bake
-- (Assets/sounds/Review/WelcomeAura/round1.py).
local function play(cue: string)
	SoundsCore.PlayUINamed("UI.Welcome", cue)
end

-- The sounds of the opening, each as its thing happens, moved with a press that hurries it.
local function scoreOpening(current: Types.TView)
	local function at(seconds: number): () -> number
		return function(): number
			return state.OpenedAt() + seconds
		end
	end
	score.Clear()
	score.Add(at(Open.HEAD), function()
		play("Arrive")
	end)
	score.Add(at(Open.TITLE + 0.13), function()
		uiSounds.Reward("Rare")
	end)
	if current.Slipped > 0 then
		score.Add(at(Open.CARD), function()
			uiSounds.Play("Deal")
		end)
		score.Add(at(Open.FLAME), function()
			play("Flame")
		end)
		score.Add(at(Open.HOP - Open.CROUCH), function()
			play("Hop")
		end)
		-- YOUR STREAK IS SAFE, slammed over the flame's landing.
		score.Add(at(Timing.SAFE + Stamp.LANDS_AFTER), function()
			uiSounds.Play("Stamp")
		end)
		for step = 1, current.Slipped - current.Day - 1 do
			score.Add(at(Timing.LANDS + Open.AGAIN + Open.AGAIN_STEP * step), function()
				uiSounds.Count(step, current.Slipped - current.Day)
			end)
		end
	end
	score.Add(at(Open.GOAL), function()
		uiSounds.Play("Deal", Tune.QUIET_DB)
	end)
	score.Add(at(Open.BUTTON), function()
		uiSounds.Play("Deal", Tune.QUIET_DB)
	end)
	for index in current.Prizes do
		score.Add(at(Timing.PrizeLands(index) - Open.FLIGHT), function()
			play(`SpitOut{index}`)
		end)
		score.Add(at(Timing.PrizeLands(index)), function()
			uiSounds.Unlock(index - 1)
		end)
	end
end

-- The sounds of his goodbye, from the gift taken; the Gems are heard from their own flight.
local function scoreGoodbye(current: Types.TView)
	local takenAt = state.TakenAt()
	score.Clear()
	score.Add(takenAt + Taken.HOP, function()
		play("Wave")
	end)
	for _, prize in current.Prizes do
		if prize.Kind == "Gems" then continue end
		score.Add(takenAt + Timing.PrizeLeaves(prize.Kind), function()
			play(if prize.Kind == "Spins" then "Wheel" else "Flask")
		end)
	end
	score.Add(takenAt + Taken.OFF - Taken.GATHER, function()
		play("Off")
	end)
end

local function open()
	local wanted = owed
	if state.IsOpen() or isDrawn() or not wanted then return end
	local now = UiClock.Now()
	local current: Types.TView = {
		Prizes = wanted.Prizes,
		Slipped = wanted.Slipped,
		Day = wanted.Day,
		Gun = DataCore.Weapons.ById[wanted.GunId],
		Gems = ProfileController.Gems,
		Level = ProfileController.Level,
		Xp = ProfileController.Xp,
	}
	view = current
	hasBurst = false
	paidGems = 0
	vide.batch(function()
		state.Now(now)
		state.OpenedAt(now)
		state.TakenAt(math.huge)
		state.PressedAt(math.huge)
		state.HurriedAt(math.huge)
		isDrawn(true)
		state.IsOpen(true)
	end)
	scoreOpening(current)
	SoundsCore.SetMuffled("Comeback", true)
	BlurController.SetBlurred("Comeback", true)
end

-- A press while it is still coming in lands everything at once, the gift's cards one on another; on the button, it asks
-- for the gift.
local function press()
	if not state.IsOpen() or state.PressedAt() < math.huge then return end
	local now = UiClock.Now()
	local since = now - state.OpenedAt()
	if since < Open.BUTTON then
		local landing = Timing.PrizeLands(1) - 0.04
		if since >= landing then return end
		vide.batch(function()
			state.OpenedAt(now - landing)
			state.HurriedAt(now)
		end)
		return
	end

	state.PressedAt(now)
	ClientNetworkComeback.Take.Fire()
end

local actions: Types.TActions = {
	Press = press,
	KeptAt = function(kind: string): Vector2?
		if kind == "Spins" then return onPage(LobbyController.DailyButton()) end
		-- Asked every frame of a flight, and the lobby's HUD is a big tree to search.
		if not flask or not flask.Parent then
			local lobby = LocalPlayer.PlayerGui:FindFirstChild("Lobby")
			flask = if lobby then lobby:FindFirstChild(EIcons.Flask, true) :: GuiObject? else nil
		end
		return onPage(flask)
	end,
}

-- Whether the lobby is there and clear for it: the loading screen gone (it stays up under an ad), the tutorial, the
-- last run's results, a pad and a receipt over, no screen up.
local function isBlocked(now: number): boolean
	return not LoadingGate.IsLifted
		or now < LobbyController.EnteredAt()
		or LobbyController.IsCovered()
		or ShopController.HasReceipt()
end

local function stepDrawn(now: number)
	state.Now(now)
	local current = screen
	if current then current.Step(now) end
	score.Step(now)

	local since = now - state.TakenAt()
	local flights = payout
	if flights then
		if not hasBurst and since >= Taken.GEMS then
			hasBurst = true
			local picture = if current then current.Gems() else nil
			if picture then
				local from = picture.AbsolutePosition + picture.AbsoluteSize / 2
				flights.Burst(from, paidGems, now, function(rest: number)
					heldGems(rest)
					isLanding(rest > 0)
				end)
			else
				heldGems(0)
			end
		end
		flights.Step(now)
	end
	if since >= Taken.LEAVE then shut() end
	if since >= Taken.OVER then finish() end
	-- Nobody answered.
	if state.IsOpen() and state.TakenAt() == math.huge and now >= state.PressedAt() + Tune.ANSWER_SECONDS then
		owed = nil
		finish()
	end
end

local function step()
	local now = UiClock.Now()
	if isDrawn() then
		vide.batch(function()
			stepDrawn(now)
		end)
		return
	end
	if not owed then return end

	-- The daily screen would open by itself the moment the lobby is clear.
	LobbyController.HoldCalls(Tune.AFTER_SECONDS)
	if isBlocked(now) then
		clearSince = math.huge
		return
	end
	if clearSince == math.huge then clearSince = now end
	if now >= clearSince + Tune.CLEAR_SECONDS then
		clearSince = math.huge
		LobbyController.SwapTo(open, ComebackController.IsOpen)
	end
end

ComebackController.OnStart = function()
	LobbyController.AddScreen({
		IsOpen = ComebackController.IsOpen,
		-- Shut for another screen or the world (a pad's teleport): the gift stays owed.
		Close = function()
			if state.IsOpen() and state.TakenAt() == math.huge then finish() end
		end,
		HeldGems = heldGems,
		IsLandingGems = isLanding,
	})
	GamepadController.Screen({
		IsOpen = ComebackController.IsOpen,
		Close = press,
		First = GamepadController.FirstIn("Comeback", { "Thanks" }),
		-- Its button comes in later than a selection is tried for: A presses it, and hurries it before, by itself.
		Keys = { { Key = Enum.KeyCode.ButtonA, Press = press, Button = { "Thanks" } } },
		Gui = "Comeback",
		Root = GamepadController.RootOf("Comeback"),
	})

	Kept.Mount(function()
		local built = GemPayout.Build(state.Scale, function(): Vector2?
			local glyph = LobbyController.GemsGlyph()
			if not glyph or not glyph.Parent then return nil end
			return glyph.AbsolutePosition + glyph.AbsoluteSize / 2
		end)
		payout = built

		return create("ScreenGui")({
			Name = "Comeback",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = Tune.DISPLAY_ORDER,
			Enabled = isDrawn,
			create("Frame")({
				Name = "Root",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				vide.show(isDrawn, function(): { any }
					local made = Screen.Build(state, view :: Types.TView, actions)
					screen = made
					-- A frame later: vide takes them out of the tree itself, after this.
					vide.cleanup(function()
						for _, piece in made.Pieces do
							if typeof(piece) == "Instance" then task.defer(piece.Destroy, piece) end
						end
					end)
					return made.Pieces
				end),
			}),
			create("Frame")({
				Name = "Flights",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 2,
				built.Layer,
			}),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"), state.IsOpen, true)

	-- As B does. Roblox's own menu comes up over it as it goes.
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Escape then press() end
	end)
	RunService.PreRender:Connect(frameLabel("ComebackController", step))
	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	updateScale()
end

-- Its sounds and his lines: heard once in weeks, so fetched only for whoever is owed one.
local function warmSounds()
	local sounds = ReplicatedStorage.Sounds
	local lines = sounds.Voices.Goober
	warmAssets.Set("Welcome", {}, {}, {}, nil, {
		sounds.UI.Welcome,
		lines.StreakSafe,
		lines.NextPrize,
		lines.SavedGift,
	})
end

ServerNetworkComeback.State.On(
	function(gems: number, spins: number, brews: number, slipped: number, day: number, gunId: number)
		if gems + spins + brews == 0 then
			owed = nil
			-- Switched off, or taken elsewhere, under a screen nobody has pressed.
			if state.IsOpen() and state.PressedAt() == math.huge then finish() end
			return
		end
		-- The letters he speaks in are measured before he does.
		if not owed then
			TypedLine.Warm(Theme.Font.Display)
			warmSounds()
		end
		owed = { Prizes = Prizes.Of(gems, spins, brews), Slipped = slipped, Day = day, GunId = gunId }
	end
)

ServerNetworkComeback.Taken.On(function(gems: number, spins: number, brews: number)
	if not state.IsOpen() then return end
	owed = nil
	if gems + spins + brews == 0 then
		finish()
		return
	end
	-- The Gems are the profile's already: the counter holds them back until they land.
	vide.batch(function()
		paidGems = gems
		heldGems(gems)
		state.TakenAt(UiClock.Now())
	end)
	if view then scoreGoodbye(view) end
end)

return Ignis.Register(ComebackController)
