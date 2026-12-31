-- The tutorial's last part (PlanTutorial.md section 5): back from the dig, their run's results put away, GOOBER gives
-- the commander their first gun and their first ability level, paying for both out of its own face, and leaves them
-- in the lobby: PLAY is never pressed for them. Four presses, each on the real button where it always is, the only
-- one that works while it is lit (Utils/lobbyGuide, Shield); the HUD's slabs come in one by one as they are asked
-- for, and the rest of the lobby once both gifts are had. Before it, the day's reward, claimed there and then, and
-- tomorrow's shown: whoever went straight to PLAY never saw either (the user, 2026-12-29). Which step the player is on is the server's
-- (LobbyTutorialService): this plays it, so whoever leaves half way comes back to the gift they have not had.
--
-- A scene is a phase: what it does over time is its beats (after), and it ends on what the lobby shows (CHECKS), never on
-- a timer, so a slow server or a refused press only lights the button again. The last one (Free) alone runs out by itself.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local DailyController = require(script.Parent.DailyController)
local DailyRewardsController = require(script.Parent.DailyRewardsController)
local LobbyController = require(script.Parent.LobbyController)
local LobbyEnteringController = require(script.Parent.LobbyEnteringController)
local WeaponsController = require(script.Parent.WeaponsController)
local GooberFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GooberFace)
local HeldPictures = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HeldPictures)
local LevelStars = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LevelStars)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local PriceStrike = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PriceStrike)
local Spotlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Spotlight)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Arrow = require(script.Arrow)
local Line = require(script.Line)
local Payoff = require(script.Payoff)
local Shield = require(script.Shield)
local lobbyGuide = require(script.Parent.Parent.Utils.lobbyGuide)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local DailyRewardsCore = require(ReplicatedStorage.Shared.Core.DailyRewardsCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local LobbyTutorialCore = require(ReplicatedStorage.Shared.Core.LobbyTutorialCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkLobby = NetworkMeta.Server.Lobby
local ClientNetworkLobby = NetworkMeta.Client.Lobby
local Palette = Theme.Palette
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local ESteps = LobbyTutorialCore.ESteps
local ESeen = LobbyTutorialCore.ESeen
local state = LobbyController.State

local Tune = table.freeze({
	-- Over every screen of the lobby and the top bar's icons, in this order; the line's is the match's own.
	PAYOFF_ORDER = 50,
	SHIELD_ORDER = 51,
	SPOTLIGHT_ORDER = 52,
	ARROW_ORDER = 53,
	LINE_ORDER = 55,
	-- The lobby seen a moment before GOOBER speaks.
	FIRST = 0.7,
	-- Their run's results, up before it: LOBBY is pointed at this long after they open, their numbers landed for 3 s, if
	-- it has not been pressed.
	RESULTS_ARROW = 4.8,
	-- With the gun shown over it (LobbyEnteringController/Gift), the lobby goes all but black round the button instead, this
	-- long after the gun has struck (it is seen, and the counts land) and for this long, the arrow by the button and its
	-- words clear of it; then it opens and the arrow stays.
	GIFT_LIT = 0.9,
	GIFT_HOLD = 1.7,
	GIFT_DIM = 0.1,
	GIFT_CLEAR = 125,
	-- On the HUD: its slab comes in this long after the line starts, and is lit as it has landed.
	SLAB = 0.55,
	SLAB_LANDS = 0.3,
	SLAB_LIT = 0.45,
	-- On a page: the line once its panels are in, the price struck out under it, and the button lit as FREE has landed.
	PAGE_LINE = 0.45,
	STRIKE = 1.05,
	STRUCK_LIT = 0.3,
	-- What was bought is looked at this long, then the page goes, and the next scene starts once it has gone.
	CHEER = 2.7,
	CHEER_LINE = 0.55,
	PAGE_GONE = 0.35,
	-- The daily rewards: today's lit once the cards have been dealt in; claimed, tomorrow's lit this long into GOOBER's
	-- line and looked at this long, either in this much dark.
	DAY_LIT = 1.1,
	TOMORROW_LIT = 0.35,
	DAILY_DIM = 0.25,
	TOMORROW = 3,
	-- The lobby is theirs: PLAY lands and is all there is to see for this long (GIFT_DIM), then the rest of the HUD comes in
	-- and the line stays up this long after. The arrow over PLAY stays until they are off to something.
	PLAY_HOLD = 1.7,
	FAREWELL = 4.2,
	-- A button lit and not pressed is louder after this long; a press nothing came of is asked for again.
	LOUDER = 4,
	UNANSWERED = 3.5,
	-- A button lit that is nowhere on the screen this long: something is broken, and the player is let go.
	LOST = 8,
	-- Between two looks for a button not drawn yet: a look walks its whole page.
	LOOK_EVERY = 0.1,
})

-- Where the line has room, in px at 1080: over the slabs (and the call over them), or at a page's foot between its
-- panels, which EXIT and the skins leave free for it. The page's are on its own 1920 x 1080.
local Room = table.freeze({
	-- PLAY's top on the HUD's scale, and the call over a slab at its loudest, which UI/Spotlight draws on the screen's.
	HUD_SLABS = 135,
	HUD_CALL = 172,
	HUD_MOST = 1500,
	PAGE_BOTTOM = 34,
	PAGE_MIDDLE = 938,
	PAGE_MOST = 700,
	-- The daily page: at its foot, in EXIT's place (DailyController/Shell keeps it away meanwhile).
	DAILY_BOTTOM = 18,
	-- What a gift was worth (Payoff): its middle, from the page's top.
	PAYOFF_Y = 775,
})

local function pageSpot(): (number, number, number)
	local viewport = Workspace.CurrentCamera.ViewportSize
	local scale = state.PageScale()
	-- A page on a wide screen stands its panels further apart.
	local wide = Room.PAGE_MOST + 2 * state.PageSpread()
	return math.round(state.PageTop() + Room.PAGE_BOTTOM * scale),
		viewport.X / 2 + (Room.PAGE_MIDDLE - 960) * scale,
		wide * scale
end

local function dailySpot(): (number, number, number)
	local viewport = Workspace.CurrentCamera.ViewportSize
	local scale = math.min(viewport.Y / 1080, viewport.X / 1920)
	return math.round(Room.DAILY_BOTTOM * scale), viewport.X / 2, viewport.X * 0.9
end

type TPhase = "Weapons" | "Gun" | "Armed" | "Character" | "Ability" | "Raised" | "Daily" | "Tomorrow" | "Free"

-- A button to light: the ScreenGui it is in and its name there, the press it is (lobbyGuide.Allow), and the call by it.
type TLit = {
	Gui: string,
	Name: string,
	Press: string,
	Color: Color3,
	Word: string,
	PadKey: Enum.KeyCode,
	-- What the server is told as it is lit (ESeen).
	Seen: number?,
	-- A card among others: the button is the one inside the piece of that name, and the others are darkened more, the call
	-- over it, never across what they give.
	IsInside: boolean?,
}

-- The button named `name` in the player's ScreenGui `gui`, nil while it is not drawn. Not GamepadController's finder: a
-- page takes the selection off its buttons that have a pad key of their own, and these are. `isInside`: the button in the
-- piece of that name.
local function drawn(gui: string, name: string, isInside: boolean?): GuiObject?
	local screen = playerGui:FindFirstChild(gui)
	if not screen or not (screen :: ScreenGui).Enabled then return nil end
	for _, found in screen:GetDescendants() do
		local named = if isInside then found:FindFirstAncestor(name) else found
		if not named or named.Name ~= name then continue end
		if not found:IsA("GuiButton") or found.AbsoluteSize.X <= 0 then continue end
		local node: Instance? = found
		while node and node:IsA("GuiObject") and node.Visible do
			node = node.Parent
		end
		if node == screen then return found end
	end

	return nil
end

local HUD = "Lobby"
local DAILY = "Daily"
local RESULTS = "LobbyEntering"
local LIT: { [string]: TLit } = table.freeze({
	Weapons = {
		Gui = HUD,
		Name = "WEAPONS",
		Press = "OpenWeapons",
		Color = Palette.Gold,
		Word = Translate.Mark("GET A REAL GUN"),
		PadKey = Enum.KeyCode.ButtonL1,
		Seen = ESeen.WeaponsAsked,
	},
	Gun = {
		Gui = "Weapons",
		Name = "Equip",
		Press = "Get",
		Color = Palette.Green,
		Word = Translate.Mark("TAKE THE REVOLVER"),
		PadKey = Enum.KeyCode.ButtonA,
		Seen = ESeen.GunAsked,
	},
	Character = {
		Gui = HUD,
		Name = "CHARACTER",
		Press = "OpenClasses",
		Color = Palette.Green,
		Word = Translate.Mark("SEE YOUR DECOY"),
		PadKey = Enum.KeyCode.ButtonR1,
		Seen = ESeen.CharacterAsked,
	},
	Ability = {
		Gui = "Classes",
		Name = "Slab1",
		Press = "UpgradeAbility",
		Color = Palette.Gold,
		Word = Translate.Mark("UPGRADE THE DECOY"),
		PadKey = Enum.KeyCode.ButtonX,
		Seen = ESeen.LevelAsked,
	},
} :: { [string]: TLit })

-- The piece a day's card is in on its page (DailyRewardsController/Cards).
local function dayCard(day: number): string
	return `Day{(day - 1) % DailyRewardsCore.WEEK + 1}`
end

local LobbyTutorialController = {}

-- The server's word on the step the player is on.
local step = ESteps.None
local phase: TPhase? = nil
-- Before the first phase: since when nothing has been over the lobby, and since when the run's results have been up.
local clearSince = 0
local resultsSince: number? = nil
-- The light on their button (lightGift): nil before it, and since when it has been lit, or the gun down.
local giftLight: ("Lit" | "Done")? = nil
local giftSince = 0
-- What the phase still has to do, by UiClock time, soonest first (each phase asks for its beats in order).
local beats: { { At: number, Run: () -> () } } = {}
local line: Line.TLine? = nil
local spotlight: Spotlight.TSpotlight? = nil
local shield: Shield.TShield? = nil
-- GOOBER's face, held ready from the step's word: gone for at once, the gift had him speak with none (a phone, 2026-12-29).
local faceHeld: { ImageLabel } = {}
-- Takes away what the last gift was worth, while it is up.
local payoff: (() -> ())? = nil
-- Takes away the arrow over PLAY, or by the results' LOBBY, while it is up.
local arrow: (() -> ())? = nil
-- The button lit, or being looked for; since when it has been lit, when it is next looked for, and since when it has
-- been missing.
local wanted: TLit? = nil
local litAt: number? = nil
local lookAt = 0
local lostAt: number? = nil
-- When the phase's press went through, nil before it.
local pressedAt: number? = nil
-- The level's star lights then (its Gems land), nil until the server has given it.
local landsAt: number? = nil
-- The day's reward: the claims shown before it, whether its page has been opened, and since when it has waited on what
-- comes next (the page built, the claim shown), given up on after LOST.
local claimsBefore = 0
local isDailyUp = false
local dailySince = 0
-- Whether PLAY has been lit: from then on, off to anything is the end of it.
local isPlayLit = false
-- The step function (update), connected only while the server has them on a step.
local stepping: RBXScriptConnection? = nil

local function hudSpot(): (number, number, number)
	local viewport = Workspace.CurrentCamera.ViewportSize
	local scale = state.Scale()
	local hud = playerGui:FindFirstChild("Lobby") :: ScreenGui?
	-- What a phone keeps clear under the HUD's slabs.
	local clear = if hud and shield then shield.Foot() - hud.AbsolutePosition.Y - hud.AbsoluteSize.Y else 0
	local bottom = clear + Room.HUD_SLABS * scale + Room.HUD_CALL * viewport.Y / 1080
	return math.round(bottom), viewport.X / 2, math.min(Room.HUD_MOST * scale, viewport.X * 0.9)
end

local function after(seconds: number, run: () -> ())
	table.insert(beats, { At = UiClock.Now() + seconds, Run = run })
end

local function say(text: string, mood: GooberFace.TMood, spot: Line.TSpot)
	if line then line.Say(text, mood, spot) end
end

-- The server is told the player has got to `seen`, once.
local hasTold: { [number]: boolean } = {}
local function tellSeen(seen: number)
	if hasTold[seen] then return end
	hasTold[seen] = true
	ClientNetworkLobby.TutorialSeen.Fire(seen)
end

-- Lights `target` once it is on the screen (look), and nothing else can be pressed from now on.
local function light(target: TLit)
	wanted = target
	litAt, lostAt, pressedAt = nil, nil, nil
	lookAt = 0
end

local function look(now: number)
	local target = wanted
	if not target or pressedAt or not spotlight or not shield then return end
	if litAt then
		if now - litAt >= Tune.LOUDER then spotlight.SetUrgent(true) end
		return
	end
	if now < lookAt then return end
	lookAt = now + Tune.LOOK_EVERY
	local button = drawn(target.Gui, target.Name, target.IsInside)
	if not button then
		lostAt = lostAt or now
		return
	end
	litAt, lostAt = now, nil
	if target.Seen then tellSeen(target.Seen) end
	lobbyGuide.Allow(target.Press)
	shield.SetHole(button)
	if line then spotlight.SetLineFrom(line.Face()) end
	spotlight.SetUrgent(false)
	local isOnHud = target.Gui == HUD
	local isAbove = isOnHud or target.IsInside == true
	spotlight.Focus(button, target.Color, {
		Word = target.Word,
		IsAbove = isAbove,
		-- Off the panel a page's button is in.
		Clear = if isAbove then nil else 32,
		PadKey = function(): Enum.KeyCode?
			return target.PadKey
		end,
	}, nil, if target.IsInside then Tune.DAILY_DIM else nil)
end

local ENTER: { [TPhase]: () -> () }

local function go(to: TPhase)
	phase = to
	table.clear(beats)
	wanted, litAt, lostAt, pressedAt, landsAt = nil, nil, nil, nil, nil
	lobbyGuide.Allow(nil)
	if shield then shield.SetHole(nil) end
	ENTER[to]()
end

-- On to the step the server says is next; with none left, the day's reward if it waits, and then the lobby is theirs.
local function advance()
	if step == ESteps.Weapon then
		go("Weapons")
	elseif step == ESteps.Ability then
		go("Character")
	elseif DailyRewardsController.IsClaimable() then
		go("Daily")
	else
		go("Free")
	end
end

-- Brings `piece` of the HUD in, unless it is.
local function show(piece: string)
	if lobbyGuide.OpenedAt(piece) < math.huge then return end
	lobbyGuide.Open(piece, UiClock.Now())
	LobbyController.Stir(2)
end

-- The HUD's slab `piece` slams in, `delay` from now; PLAY with no sound (the user's, 2026-12-22).
local function slam(piece: string, delay: number, isSilent: boolean?)
	after(delay, function()
		show(piece)
	end)
	if isSilent then return end
	after(delay + Tune.SLAB_LANDS, function()
		uiSounds.Play("Stamp")
	end)
end

-- GOOBER says `text`, `target`'s slab comes in under it if it never has, and is lit.
local function askForSlab(text: string, mood: GooberFace.TMood, target: TLit)
	say(text, mood, hudSpot)
	if lobbyGuide.OpenedAt(target.Name) < math.huge then
		after(Tune.SLAB, function()
			light(target)
		end)
		return
	end
	slam(target.Name, Tune.SLAB)
	after(Tune.SLAB + Tune.SLAB_LIT, function()
		light(target)
	end)
end

-- On a page: GOOBER says it is paying, the price is struck out in front of the player, and the button is lit on FREE.
local function giveAway(kind: lobbyGuide.TGift, text: string, target: TLit)
	lobbyGuide.SetGift(kind, UiClock.Now() + Tune.STRIKE)
	LobbyController.Stir(Tune.STRIKE + PriceStrike.SECONDS + 0.5)
	after(Tune.PAGE_LINE, function()
		say(text, "Wink", pageSpot)
	end)
	after(Tune.STRIKE, function()
		uiSounds.Play("Throw")
	end)
	after(Tune.STRIKE + PriceStrike.LANDS, function()
		uiSounds.Play("Stamp")
	end)
	after(Tune.STRIKE + PriceStrike.LANDS + Tune.STRUCK_LIT, function()
		if line then lobbyGuide.SetPayer(line.Face()) end
		light(target)
	end)
end

local function hidePayoff()
	if payoff then payoff() end
	payoff = nil
end

-- What was given has landed: what it was worth, GOOBER glad of it, and the page goes once it has been looked at.
local function cheer(worth: Payoff.TWorth, text: string, close: () -> ())
	lobbyGuide.SetGift(nil)
	lobbyGuide.SetPayer(nil)
	hidePayoff()
	local scale = state.PageScale()
	local x = Workspace.CurrentCamera.ViewportSize.X / 2 + (Room.PAGE_MIDDLE - 960) * scale
	payoff = Payoff.Show(Tune.PAYOFF_ORDER, worth, scale, Vector2.new(x, state.PageTop() + Room.PAYOFF_Y * scale))
	after(Tune.CHEER_LINE, function()
		say(text, "Wow", pageSpot)
	end)
	after(Tune.CHEER, function()
		hidePayoff()
		if line then line.Leave() end
		close()
	end)
	after(Tune.CHEER + Tune.PAGE_GONE, advance)
end

local function finish()
	phase = nil
	table.clear(beats)
	wanted = nil
	if spotlight then
		spotlight.Clear()
		spotlight.Destroy()
	end
	if shield then shield.Destroy() end
	hidePayoff()
	if arrow then arrow() end
	arrow = nil
	-- The line falls out, and its gui goes once it has.
	local last = line
	if last then
		last.Leave()
		task.delay(1, last.Destroy)
	end
	line, spotlight, shield = nil, nil, nil
	HeldPictures.LetGo(faceHeld)
	lobbyGuide.End(UiClock.Now())
	lobbyGuide.SetFarewell(false)
	LobbyController.Stir(2)
end

ENTER = {
	Weapons = function()
		askForSlab(Translate.Mark("You went down there with a pistol. Never again."), "Determined", LIT.Weapons)
	end,
	Gun = function()
		tellSeen(ESeen.WeaponsOpened)
		giveAway("Gun", Translate.Mark("This one's on me."), LIT.Gun)
	end,
	Armed = function()
		local gun = LobbyTutorialCore.GUN
		cheer({
			Kicker = Translate.Mark("NEW WEAPON"),
			Name = string.upper(gun.Name),
			Color = Palette.Green,
			Picture = EIcons.Chart,
			Caption = Translate.Mark("DMG / SEC"),
			From = LoadoutCore.DamagePerSecond(LoadoutCore.Starters[gun.Tier], 1),
			To = LoadoutCore.DamagePerSecond(gun, 1),
		}, Translate.Mark("Now THAT is a weapon!"), WeaponsController.Close)
	end,
	Character = function()
		-- Come back to with the gun had already: its slab is no news.
		show("WEAPONS")
		askForSlab(Translate.Mark("Your Decoy saved you. Let's make it better."), "Glad", LIT.Character)
	end,
	Ability = function()
		tellSeen(ESeen.CharacterOpened)
		LobbyController.ShowAbility(LobbyTutorialCore.CLASS.Id, LobbyTutorialCore.SLOT)
		giveAway("Level", Translate.Mark("On me again."), LIT.Ability)
	end,
	Raised = function()
		local ability = AbilitiesCore.AbilityAt(LobbyTutorialCore.CLASS, LobbyTutorialCore.SLOT) :: TData.TAbility
		cheer({
			Kicker = Translate.F("LEVEL {level}", { level = 2 }),
			Name = string.upper(ability.Name),
			Color = Palette.Pink,
			Picture = EIcons.Bomb,
			Caption = Translate.Mark("POP DAMAGE"),
			From = ability.Damage :: number,
			To = AbilitiesCore.AtLevel(ability, 2).Damage :: number,
		}, Translate.Mark("A bigger pop. They'll hate it."), LobbyController.CloseClasses)
		-- Built while they look, for no wait after it.
		if DailyRewardsController.IsClaimable() then DailyController.Prepare() end
	end,
	-- Opened once it is built (CHECKS).
	Daily = function()
		claimsBefore = DailyRewardsController.ClaimsShown()
		isDailyUp, dailySince = false, UiClock.Now()
		-- The Gems counter, for its Gems to land in.
		show("Top")
	end,
	Tomorrow = function()
		say(Translate.Mark("Big prize tomorrow, Commander. Don't miss it!"), "Wink", dailySpot)
		after(Tune.TOMORROW_LIT, function()
			local card = drawn(DAILY, dayCard(DailyRewardsController.Day() + 1), true)
			if not card or not spotlight then return end
			if line then spotlight.SetLineFrom(line.Face()) end
			-- Looked at, never pressed.
			spotlight.Focus(card, Palette.Gold, {
				Word = Translate.Mark("DON'T MISS TOMORROW"),
				IsAbove = true,
				IsNote = true,
			}, nil, Tune.DAILY_DIM)
			uiSounds.Play("Stamp")
		end)
		after(Tune.TOMORROW, function()
			if spotlight then spotlight.Leave() end
			if line then line.Leave() end
			DailyController.Close()
		end)
		after(Tune.TOMORROW + Tune.PAGE_GONE, function()
			go("Free")
		end)
	end,
	Free = function()
		say(Translate.Mark("You're ready, Commander. Drop in alone, or bring friends!"), "Glad", hudSpot)
		slam("PLAY", Tune.SLAB, true)
		-- Lit for a moment and no more, as the gift's button is: when they go is theirs to say.
		local litFrom = Tune.SLAB + Tune.SLAB_LIT
		after(litFrom, function()
			isPlayLit = true
			local button = drawn(HUD, "PLAY")
			if not button or not spotlight or not shield then return end
			lobbyGuide.Allow("Play")
			shield.SetHole(button)
			if line then spotlight.SetLineFrom(line.Face()) end
			spotlight.Focus(button, Palette.Pink, {
				Word = Translate.Mark("DROP IN"),
				IsAbove = true,
				PadKey = function(): Enum.KeyCode?
					return Enum.KeyCode.ButtonY
				end,
			}, nil, Tune.GIFT_DIM)
		end)
		after(litFrom + Tune.PLAY_HOLD, function()
			tellSeen(ESeen.Freed)
			if spotlight then spotlight.Leave() end
			if shield then shield.Lift() end
			lobbyGuide.End(UiClock.Now())
			lobbyGuide.SetFarewell(true)
			LobbyController.Stir(2)
			local button = drawn(HUD, "PLAY")
			if button then arrow = Arrow.Over(Tune.ARROW_ORDER, button, Palette.Pink) end
		end)
		after(litFrom + Tune.PLAY_HOLD + Tune.FAREWELL, function()
			if line then line.Leave() end
			lobbyGuide.SetFarewell(false)
		end)
	end,
}

-- What ends each phase: what the lobby shows (a cheer ends on its own beats).
local CHECKS: { [TPhase]: (now: number) -> () } = {
	Weapons = function()
		if WeaponsController.IsOpen() then go("Gun") end
	end,
	-- The gun is in the levels shown once GOOBER's Gems have landed in it.
	Gun = function()
		if WeaponsController.Levels()[LobbyTutorialCore.GUN.Id] then go("Armed") end
	end,
	Character = function()
		if state.IsClassesOpen() then go("Ability") end
	end,
	Ability = function(now: number)
		local levels = state.ClassLevels()[LobbyTutorialCore.CLASS.Id]
		if not levels or (levels[LobbyTutorialCore.SLOT] or 1) == 1 then return end
		landsAt = landsAt or now + LevelStars.FLIGHT_SECONDS
		if now >= (landsAt :: number) then go("Raised") end
	end,
	Daily = function(now: number)
		-- Never a player kept from the lobby for it.
		local isLost = now - dailySince >= Tune.LOST
		if not isDailyUp then
			if isLost then
				go("Free")
				return
			end
			if not DailyController.Prepare() then return end
			isDailyUp = true
			DailyController.Open(1)
			say(Translate.Mark("One more thing, Commander..."), "Glad", dailySpot)
			after(Tune.DAY_LIT, function()
				light({
					Gui = DAILY,
					Name = dayCard(DailyRewardsController.Day()),
					IsInside = true,
					Press = "Claim",
					Color = Palette.Green,
					Word = Translate.Mark("CLAIM TODAY'S REWARD"),
					PadKey = Enum.KeyCode.ButtonA,
				})
			end)
			return
		end
		if DailyRewardsController.IsClaimable() then
			dailySince = now
			return
		end
		-- Claimed: its Gems are flying.
		wanted = nil
		if isLost or DailyRewardsController.ClaimsShown() > claimsBefore then go("Tomorrow") end
	end,
	-- Off to something already: nothing of it stays over that.
	Free = function()
		if not isPlayLit or not (state.IsCovered() or state.CurrentPad() ~= 0) then return end
		tellSeen(ESeen.Freed)
		finish()
	end,
}

-- The server has nothing more for them, but the last gift is still landing, being looked at, or the lobby opening: the
-- step goes as the server gives it, ahead of its Gems.
local function isEnding(): boolean
	if phase == "Gun" or phase == "Ability" then return pressedAt ~= nil end
	return phase ~= nil and phase ~= "Weapons" and phase ~= "Character"
end

local function begin()
	isPlayLit = false
	lobbyGuide.Begin()
	line = Line.New(Tune.LINE_ORDER)
	spotlight = Spotlight.New(Tune.SPOTLIGHT_ORDER)
	faceHeld = HeldPictures.Hold(GooberFace.Pictures(), HeldPictures.HUD)
	clearSince = UiClock.Now()
end

-- The results' button lit in the dark for a moment, once the gun over it is down. Returns whether it is time for its arrow.
local function lightGift(now: number): boolean
	if not spotlight or LobbyEnteringController.IsGiftTaken() then
		if giftLight == "Lit" and spotlight then
			spotlight.Press()
			spotlight.Clear()
		end
		giftLight = "Done"
		return false
	end
	if giftLight == "Done" then return true end

	local isPicking = LobbyEnteringController.IsPicking()
	if giftLight == "Lit" then
		if not isPicking and now - giftSince < Tune.GIFT_HOLD then return true end
		spotlight.Leave()
		giftLight = "Done"
		return true
	end

	if isPicking or not LobbyEnteringController.IsGiftDown() then
		giftSince = now
		return false
	end
	if now - giftSince < Tune.GIFT_LIT then return false end
	local button = drawn(RESULTS, "Lobby")
	if not button then return false end
	giftLight, giftSince = "Lit", now
	spotlight.Focus(button, Palette.Green, {
		Word = Translate.Mark("GET YOUR FREE WEAPON"),
		PadKey = function(): Enum.KeyCode?
			return Enum.KeyCode.ButtonA
		end,
		Clear = Tune.GIFT_CLEAR,
	}, nil, Tune.GIFT_DIM)
	return true
end

-- The results of their run are up: their button is pointed at once they have been read, and nothing is held.
local function pointAtLobby(now: number)
	if not LobbyEnteringController.IsOpen() then
		if giftLight == "Lit" and spotlight then spotlight.Leave() end
		resultsSince, giftLight, giftSince = nil, nil, now
		if arrow then arrow() end
		arrow = nil
		return
	end
	resultsSince = resultsSince or now
	if LobbyEnteringController.IsLed() then
		if not lightGift(now) then return end
	elseif now - (resultsSince :: number) < Tune.RESULTS_ARROW then
		return
	end
	if arrow then return end
	local button = drawn(RESULTS, "Lobby")
	if button then arrow = Arrow.Beside(Tune.ARROW_ORDER, button, Palette.Green) end
end

-- Before the first scene: whatever is up (their run's results) goes first, and the lobby is seen a moment before
-- GOOBER speaks.
local function open(now: number)
	pointAtLobby(now)
	if not LoadingGate.IsLifted or state.IsCovered() then
		clearSince = now
	elseif now >= state.EnteredAt() + Tune.FIRST and now - clearSince >= Tune.FIRST then
		shield = Shield.New(Tune.SHIELD_ORDER)
		advance()
	end
end

local function play(now: number)
	local beat = beats[1]
	while beat and now >= beat.At do
		table.remove(beats, 1)
		beat.Run()
		beat = beats[1]
	end

	look(now)
	if shield then shield.Step() end
	local check = if phase then CHECKS[phase] else nil
	if check then check(now) end
	-- Nothing came of the press: asked for again.
	if wanted and pressedAt and now - pressedAt >= Tune.UNANSWERED then light(wanted) end

	-- The button it waits on is nowhere (a page that never came up): never a player shut in their own lobby.
	if lostAt and now - lostAt >= Tune.LOST then
		warn(`[LobbyTutorialController] nothing to press in {phase}: let go`)
		step = ESteps.None
		if phase == "Daily" then
			DailyController.Close()
			go("Free")
		end
	end
end

local function update()
	local now = UiClock.Now()
	if step ~= ESteps.None or isEnding() then
		if not line then begin() end
		if phase then
			play(now)
		else
			open(now)
		end
	end
	if step ~= ESteps.None or isEnding() then return end

	-- Over, or let go (play).
	if line then finish() end
	if stepping then stepping:Disconnect() end
	stepping = nil
end

lobbyGuide.OnPressed:Connect(function(press: string)
	local target = wanted
	if not target or target.Press ~= press or pressedAt then return end
	pressedAt = UiClock.Now()
	lobbyGuide.Allow(nil)
	if shield then shield.SetHole(nil) end
	if spotlight then
		spotlight.Press()
		spotlight.Clear()
	end
	-- Whoever pays stays up: the Gems come out of its face.
	if line and not lobbyGuide.Payer() then line.Leave() end
end)

local function tellLifted()
	tellSeen(ESeen.Lifted)
end

-- A client sent on while it still starts can freeze for good on the loading screen's bare cover.
local function tellReadyAsync()
	while not LoadingGate.Screen and not LoadingGate.IsLifted do
		task.wait()
	end
	if LoadingGate.Screen then LoadingGate.Screen.WaitReady() end
	tellSeen(ESeen.Ready)
end

-- The scene on, nil for none: the benchmark's.
function LobbyTutorialController.PhaseOn(): string?
	return phase
end

ServerNetworkLobby.TutorialStep.On(function(next: number)
	-- On their way to the tutorial's run: the loading screen stays over the lobby, and leaves as it would if they stay.
	LoadingGate.IsHeld = next == ESteps.Sent
	if next == ESteps.Sent then
		LoadingGate.SetWaiting(Translate.Mark("ENTERING THE RUN"))
		return
	end
	step = next
	LobbyEnteringController.LeadTo(if step == ESteps.Weapon then LobbyTutorialCore.GUN else nil)
	if step ~= ESteps.None then LoadingGate.OnLifted(tellLifted) end
	if step == ESteps.None or stepping then return end
	-- Before the HUD slides in: nothing of it is seen to come and go. Come later than that, it finds the day's rewards
	-- opened by themselves: they are his to open.
	begin()
	DailyController.Close()
	stepping = RunService.Heartbeat:Connect(frameLabel("LobbyTutorialController", update))
end)

LobbyTutorialController.OnStart = function()
	task.spawn(tellReadyAsync)
end

return Ignis.Register(LobbyTutorialController)
