-- The daily screen (UIMatt.md, Daily Spins: his DAILY | SPIN tabbed modal): the daily rewards (DailyRewardsController)
-- and the daily spins (SpinsController) as two pages of one screen, opened from the top bar's Daily button. This owns
-- the screen round them (Shell), which page is on show, and the gui both pages are built into; each page owns its
-- own state, network and gestures. While it is up the world behind is blurred and heard under water. Today's reward
-- claimed and shown, it moves on to SPIN by itself while a spin waits there.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local BlurController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BlurController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local DailyRewardsController = require(script.Parent.DailyRewardsController)
local SpinsController = require(script.Parent.SpinsController)
local lobbyGuide = require(script.Parent.Parent.Utils.lobbyGuide)
local Shell = require(script.Shell)
local Types = require(script.Types)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local LocalPlayer = Players.LocalPlayer
local source = vide.source
local create = vide.create

local Tune = table.freeze({
	-- The screen is his 1920 x 1080, fitted inside the viewport whole.
	DESIGN = Vector2.new(1920, 1080),
	-- Above the lobby's HUD, under the Gems counter (6) and the settings screen.
	DISPLAY_ORDER = 5,
	-- How long the clock keeps ticking after a stamp: the longest gesture is shorter.
	MOTION_SECONDS = 1.8,
	-- A page picked comes in this long after the other starts to leave, so the two do not stand on each other.
	SWITCH_DELAY = 0.15,
})

-- The pages, by tab.
local DAILY = 1
local SPIN = 2

local DailyController = {}

local state: Types.TDailyScreenState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	IsOpen = source(false),
	ToggledAt = source(-math.huge),
	Tab = source(DAILY),
	TabAt = source(-math.huge),
	Refused = source(0),
	RefusedAt = source(-math.huge),
}

local stir = UiClock.Motion(state.Now)
-- Asked for ahead of its opening (Prepare), and whether every piece of its first page is there.
local isAsked = source(false)
local isBuilt = false

-- Whether the screen is up. Reads a vide source, so a view that calls it follows it.
function DailyController.IsOpen(): boolean
	return state.IsOpen()
end

-- Builds the screen for an opening nobody pressed for, a piece a frame; true once it is all there. Built whole in the
-- frame it opened, it was a freeze of 0.46 s on a phone as the player came in.
function DailyController.Prepare(): boolean
	if not isBuilt and not vide.untrack(isAsked) then isAsked(true) end
	return isBuilt
end

-- How many things wait on the screen: today's reward and each free spin left. Reads vide sources.
function DailyController.Waiting(): number
	return (if DailyRewardsController.IsClaimable() then 1 else 0) + SpinsController.FreeLeft()
end

local function stamp(at: Types.Source<number>, moment: number)
	at(moment)
	stir(moment + Tune.MOTION_SECONDS)
end

-- Each page on show or off as the screen and its tab say; a page picked comes in `delay` seconds after the other
-- starts to leave.
local function showPages(delay: number?)
	local isOpen = state.IsOpen()
	local tab = state.Tab()
	-- The page leaving first, so the one coming is not stamped behind it.
	if tab == DAILY then
		SpinsController.SetShown(false)
		DailyRewardsController.SetShown(isOpen, delay)
	else
		DailyRewardsController.SetShown(false)
		SpinsController.SetShown(isOpen, delay)
	end
end

-- Whether `tab`'s page has something waiting: today's reward, a free spin. Reads vide sources.
local function isWaiting(tab: number): boolean
	if tab == DAILY then return DailyRewardsController.IsClaimable() end
	return SpinsController.FreeLeft() > 0
end

-- The page that has something waiting: today's reward first, then a free spin; DAILY when nothing does.
local function waitingTab(): number
	if isWaiting(DAILY) then return DAILY end
	if isWaiting(SPIN) then return SPIN end
	return DAILY
end

-- Opens on `tab`, or on the page with something waiting.
function DailyController.Open(tab: number?)
	if state.IsOpen() then return end
	local now = UiClock.Now()
	vide.batch(function()
		state.IsOpen(true)
		state.Tab(tab or waitingTab())
		stamp(state.ToggledAt, now)
		state.TabAt(-math.huge)
	end)
	showPages()
	SoundsCore.SetMuffled("Daily", true)
	BlurController.SetBlurred("Daily", true)
end

function DailyController.Close()
	if not state.IsOpen() then return end
	vide.batch(function()
		state.IsOpen(false)
		stamp(state.ToggledAt, UiClock.Now())
	end)
	showPages()
	SoundsCore.SetMuffled("Daily", false)
	BlurController.SetBlurred("Daily", false)
end

local function pickTab(tab: number)
	if tab == state.Tab() or not state.IsOpen() or vide.untrack(lobbyGuide.IsOn) then return end
	-- The prize out of its card goes back into it first.
	if vide.untrack(DailyRewardsController.IsRevealing) then return end
	-- The reel holds the SPIN page until its prize has landed.
	if SpinsController.IsSpinning() then
		vide.batch(function()
			state.Refused(tab)
			stamp(state.RefusedAt, UiClock.Now())
		end)
		uiSounds.Play("Back")
		return
	end

	vide.batch(function()
		state.Tab(tab)
		stamp(state.TabAt, UiClock.Now())
	end)
	showPages(Tune.SWITCH_DELAY)
end

-- The tab `step` on from the one up, round past the end (the pad's shoulders): DAILY and SPIN.
function DailyController.TurnTab(step: number)
	pickTab((state.Tab() - 1 + step) % 2 + 1)
end

-- Today's reward shown: on to SPIN while a spin waits there and the screen is still on the reward.
local function moveOnToSpin()
	if not state.IsOpen() or state.Tab() ~= DAILY or not SpinsController.CanSpin() then return end
	pickTab(SPIN)
end

local actions: Types.TDailyScreenActions = {
	Close = DailyController.Close,
	PickTab = pickTab,
}
-- GOOBER opens it in the tutorial's last part, for today's reward and nothing else.
lobbyGuide.Guard(actions :: any, {})

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	state.Scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
end

-- Where the pad's selection lands: on DAILY today's reward (the next one once today's is claimed), on SPIN the
-- spin button.
local function padFirst(): GuiObject?
	local screen = LocalPlayer.PlayerGui:FindFirstChild("Daily")
	if state.Tab() == SPIN then return GamepadController.Find(screen, { "SpinButton", "Exit" }) end
	local day = DailyRewardsController.Day()
	local target = if DailyRewardsController.IsClaimable() then day else day + 1
	local slot = (target - 1) % 7 + 1
	return GamepadController.Find(screen, { `Day{slot}>`, "Exit" })
end

local function stay() end

DailyController.OnStart = function()
	-- On a pad: the selection on its first card as it opens, B shuts it, LB / RB turn its tabs.
	GamepadController.Screen({
		IsOpen = DailyController.IsOpen,
		Close = function()
			if not lobbyGuide.IsOn() then DailyController.Close() end
		end,
		Bench = {
			Open = function()
				DailyController.Open(1)
			end,
		},
		First = padFirst,
		-- A page turned by its tab, by LB / RB or by itself (on to SPIN once today's reward is shown) takes the
		-- selection to its own first.
		Refocus = state.Tab,
		Gui = "Daily",
		Tabs = { First = "Tab1", Last = "Tab2" },
		-- The triggers turn DAILY's weeks.
		Keys = {
			{
				Key = Enum.KeyCode.ButtonL2,
				Button = { "Week1" },
				Place = "Before",
				Press = function()
					DailyRewardsController.TurnWeek(-1)
				end,
			},
			{
				Key = Enum.KeyCode.ButtonR2,
				Button = { "Week4" },
				Place = "After",
				Press = function()
					DailyRewardsController.TurnWeek(1)
				end,
			},
		},
		Prev = function()
			DailyController.TurnTab(-1)
		end,
		Next = function()
			DailyController.TurnTab(1)
		end,
		Root = GamepadController.RootOf("Daily"),
	})
	-- Over it, a prize waiting for its answer: A on AWESOME!, EQUIP on its left, B as AWESOME!.
	GamepadController.Screen({
		Name = "DailyPrize",
		IsOpen = DailyRewardsController.IsAsking,
		Close = DailyRewardsController.Dismiss,
		First = GamepadController.FirstIn("Reveal", { "Continue" }),
		-- LB / RB turn nothing here: left to the screen under it, they took the selection back to its cards.
		Prev = stay,
		Next = stay,
		Root = GamepadController.RootOf("Reveal"),
	})
	Kept.Mount(
		function()
			vide.effect(function()
				if DailyRewardsController.ClaimsShown() == 0 then return end
				vide.untrack(moveOnToSpin)
			end)

			local morph = Shell.Morph(state)
			local spinShape = SpinsController.BuildShape()
			local spinPanel = vide.derive(function(): Vector2
				local shape = spinShape()
				return Vector2.new(shape.Top, shape.Height)
			end)
			local top = Shell.Top(morph, spinPanel)
			-- Each page on a turn of its own, the rewards' cards on theirs, and SPIN behind them all: the screen opens by
			-- itself on DAILY and waits for no more than that.
			local isDailyThere = source(false)
			local rewardsFlights = source(nil :: Instance?)
			local spinsFlights = source(nil :: Instance?)
			local spinsShake = source(nil :: (() -> number)?)
			local rewardsPage = Kept.Part(function(): Frame
				local page, flights =
					DailyRewardsController.BuildPage(Shell.Lift(top, DAILY, DailyRewardsController.IsShown))
				rewardsFlights(flights)
				-- Behind its cards in the line.
				local isLast = Kept.InTurn()
				vide.effect(function()
					isBuilt = isLast()
					isDailyThere(isBuilt)
				end)
				return page
			end)
			local spinsPage = Kept.Part(function(): Frame
				local page, flights, shake =
					SpinsController.BuildPage(Shell.Lift(top, SPIN, SpinsController.IsShown), spinShape)
				spinsFlights(flights)
				spinsShake(shake)
				return page
			end, isDailyThere)
			local back, middle, front = Shell.Build(state, actions, {
				Day = DailyRewardsController.Day,
				HasSlipped = DailyRewardsController.HasSlipped,
				FreePerDay = SpinsController.FreePerDay,
				IsWaiting = isWaiting,
				IsSpinning = SpinsController.IsSpinning,
				Shake = function(): number
					local shake = spinsShake()
					return if shake then shake() else 0
				end,
				SpinShape = spinPanel,
			}, morph, top, { rewardsPage, spinsPage })
			-- Drawn only while it is up, still leaving, or a reward's Gems are still in the air: shut, it costs nothing.
			local isDrawn = vide.derive(function(): boolean
				return state.IsOpen()
					or state.Now() - state.ToggledAt() < Shell.LEAVE_SECONDS
					or DailyRewardsController.IsPayingOut()
			end)

			-- One full-screen layer each, stacked by ZIndex (siblings drawn by ZIndex, not by order): the dim and the panel,
			-- the pages on it, the header over them, the flights over all.
			local function layer(name: string, zIndex: number, children: { Instance }): Frame
				return create("Frame")({
					Name = name,
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = zIndex,
					children,
				})
			end

			return create("ScreenGui")({
				Name = "Daily",
				ResetOnSpawn = false,
				IgnoreGuiInset = true,
				ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
				ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
				DisplayOrder = Tune.DISPLAY_ORDER,
				Enabled = isDrawn,
				layer("Back", 1, back),
				layer("Pages", 2, middle),
				layer("Front", 3, front),
				layer("Flights", 4, { spinsFlights, rewardsFlights }),
			})
		end,
		LocalPlayer:WaitForChild("PlayerGui"),
		function(): boolean
			return state.IsOpen() or isAsked()
		end
	)

	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	updateScale()
end

return Ignis.Register(DailyController)
