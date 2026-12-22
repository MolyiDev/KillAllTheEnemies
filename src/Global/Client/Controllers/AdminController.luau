-- The admin panel on this client, in both places (UI/AdminUI): the console's commands to press instead of type, for
-- whoever the server gave a console (ConsoleController). It asks AdminService for one action at a time and shows its
-- answer; nothing is done here. Its button is an icon alone at the top bar's left, after the match's SQUAD; nobody
-- else has it, nor any of this built.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local CameraController = require(script.Parent.CameraController)
local ConsoleController = require(script.Parent.ConsoleController)
local GamepadController = require(script.Parent.GamepadController)
local AdminCore = require(ReplicatedStorage.GlobalShared.Core.AdminCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local TopbarPlus = require(ReplicatedStorage.GlobalShared.TopbarPlus)
local AdminUI = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AdminUI)
local Parts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AdminUI.Parts)
local Types = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AdminUI.Types)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Topbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Topbar)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkAdmin = NetworkMeta.Server.Admin
local ClientNetworkAdmin = NetworkMeta.Client.Admin
local LocalPlayer = Players.LocalPlayer
local create = vide.create
local source = vide.source

local AdminController = {}

-- Fires as the button is made, moves or changes width on the top bar (IconRight, IconWidth).
AdminController.IconMoved = Signal.new()

local Tune = table.freeze({
	-- How long Now keeps ticking after a gesture starts: the longest is shorter.
	MOTION_SECONDS = 1.8,
	-- Over the HUD and the lobby's screens, under the settings (15).
	DISPLAY_ORDER = 14,
	DESIGN = Vector2.new(1920, 1080),
	-- An answer that has not come by now is not coming (real seconds).
	ANSWER_TIMEOUT = 6,
	-- The search looks once the hand has stopped for this long, not at every letter.
	SEARCH_DELAY = 0.15,
	-- The pieces there are, how many a throw sends each player at most and shares out in all, and the gap between two,
	-- closer for a full server so every row has its own within STAGGER_IN_ALL.
	FLIGHTS = 40,
	PIECES = 5,
	PIECES_IN_ALL = 18,
	STAGGER = 0.05,
	STAGGER_IN_ALL = 0.9,
	-- Gifts landing within this long of each other add up on the row's tag.
	ADD_UP = 1.4,
	-- Each landing is a whole tone over the one before, this many at most.
	TONE = 2 ^ (2 / 12),
	TONES = 6,
	-- What the player looked at has is asked again this often while the panel is open, and this soon after a press of ours.
	LOOK_EVERY = 2,
	LOOK_AFTER = 0.3,
})

-- A request waiting for its answer.
type TPending =
	{ Action: AdminCore.TAction, Targets: { Types.TPlayer }, Amount: number, IsTaking: boolean, Tint: Color3 }
-- What landed on a player last, to add the next to.
type TGot = { Id: string, Sum: number, At: number, IsTaking: boolean }

local flights = table.create(Tune.FLIGHTS)
for index = 1, Tune.FLIGHTS do
	flights[index] = {
		Icon = source(nil :: string?),
		Tint = source(Theme.Palette.White),
		At = source(-math.huge),
		Index = source(index),
		To = source(0),
		IsBack = source(false),
	}
end

local state: Types.TAdminState = {
	Scale = source(1),
	Top = source(Parts.Layout.TOP),
	Now = source(UiClock.Now()),
	IsOpen = source(false),
	ToggledAt = source(-math.huge),
	Tabs = source({} :: { AdminCore.TTab }),
	Tab = source(1),
	TabAt = source(-math.huge),
	Query = source(""),
	Picked = source(nil :: AdminCore.TAction?),
	PickedAt = source(-math.huge),
	Players = source({} :: { Types.TPlayer }),
	Chosen = source({ [LocalPlayer.UserId] = true } :: { [number]: boolean }),
	Amount = source(0),
	AmountAt = source(-math.huge),
	Choice = source(1),
	Text = source(""),
	IsTaking = source(false),
	Held = source(nil :: { [string]: number }?),
	JumpTo = source(""),
	ArmedAt = source(-math.huge),
	IsAsking = source(false),
	Answer = source(""),
	IsAnswerGood = source(true),
	AnsweredAt = source(-math.huge),
	RefusedAt = source(-math.huge),
	Caught = source(0),
	Flights = flights,
	PictureY = source(0),
	ListScroll = source(0),
}

local stir = UiClock.Motion(state.Now)
local isMounted = false
local icon: any = nil
-- What the place asks of the panel (SetPlace). IsIconShown is a source holding a function that reads sources itself.
local isIconShown = source(function(): boolean
	return not UiFade.IsHidden()
end)
local openInPlace: (() -> ())? = nil
local topReach = function(): number
	return GuiService.TopbarInset.Max.Y
end

-- Each action's number and choice as they were last left, by its Id and whether it was taking.
local amounts: { [string]: number } = {}
local choices: { [string]: number } = {}
local pending: { [number]: TPending } = {}
local lastRequest = 0
local nextFlight = 1
local got: { [number]: TGot } = {}
-- The landings still to sound: when, and what.
local landings: { { At: number, Play: () -> () } } = {}
local searchThread: thread? = nil

local function stamp(at: Types.Source<number>, moment: number)
	at(moment)
	stir(moment + Tune.MOTION_SECONDS)
end

function AdminController.IsOpen(): boolean
	return state.IsOpen()
end

-- The button's width on the top bar and where it ends, in screen px: 0 for whoever has none. Kept while it steps aside,
-- so what stands clear of it does not move back and forth.
function AdminController.IconWidth(): number
	return if icon then icon.widget.AbsoluteSize.X else 0
end

function AdminController.IconRight(): number
	return if icon then icon.widget.AbsolutePosition.X + icon.widget.AbsoluteSize.X else 0
end

local function disarm()
	if state.ArmedAt() > -math.huge then state.ArmedAt(-math.huge) end
end

-- Asks what the one player picked has, while the panel is up; nobody's is shown otherwise.
local function look()
	if not state.IsOpen() then return end
	local looked = Parts.Looked(state)
	if looked then ClientNetworkAdmin.Look.Fire(looked.UserId) end
end

function AdminController.Open()
	if not isMounted or state.IsOpen() then return end
	disarm()
	vide.batch(function()
		state.IsOpen(true)
		state.Answer("")
	end)
	CameraController.SetMouseFreed("Admin", true)
	stamp(state.ToggledAt, UiClock.Now())
	ClientNetworkAdmin.Open.Fire(true)
	look()
end

-- Where the number and the choice of what is picked are kept, as the switch stands.
local function formKey(action: AdminCore.TAction): string
	return if Parts.IsTaking(state) then `take:{action.Id}` else action.Id
end

-- The number and the choice as they were last left for what is picked, or their starts.
local function settle()
	local action, form = state.Picked(), Parts.Form(state)
	if not action or not form then return end
	local key = formKey(action)
	if form.Amount then state.Amount(amounts[key] or form.Amount.Start) end
	if form.Choice then state.Choice(choices[key] or form.Choice.Start) end
end

function AdminController.Close()
	if not state.IsOpen() then return end
	disarm()
	-- It always opens giving: nothing is taken by a switch left over from last time.
	vide.batch(function()
		state.IsOpen(false)
		state.IsTaking(false)
	end)
	settle()
	CameraController.SetMouseFreed("Admin", false)
	stamp(state.ToggledAt, UiClock.Now())
	ClientNetworkAdmin.Open.Fire(false)
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	local scale = math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01)
	vide.batch(function()
		state.Scale(scale)
		state.Top(AdminUI.TopFor(topReach(), (viewport.Y - Tune.DESIGN.Y * scale) / 2, scale))
	end)
end

-- What this place asks of the panel: when its button is up (read as vide sources), how it is opened in place of whatever
-- is up (through AdminController.Open in the end), and how far down the top strip reaches, in screen px.
function AdminController.SetPlace(place: { IsIconShown: () -> boolean, Open: () -> (), TopReach: () -> number })
	isIconShown(place.IsIconShown)
	openInPlace = place.Open
	topReach = place.TopReach
	updateScale()
end

-- ============================== The hand ==============================

local function refuse()
	uiSounds.Play("Back")
	stamp(state.RefusedAt, UiClock.Now())
end

local function pick(action: AdminCore.TAction)
	disarm()
	vide.batch(function()
		state.Picked(action)
		state.Answer("")
		state.Text("")
		settle()
	end)
	stamp(state.PickedAt, UiClock.Now())
end

local function setChosen(chosen: { [number]: boolean })
	disarm()
	local before = Parts.Looked(state)
	vide.batch(function()
		state.Chosen(chosen)
		state.Answer("")
		-- Somebody else's things are not theirs, even for a moment.
		if Parts.Looked(state) ~= before then state.Held(nil) end
	end)
	look()
end

local function setAmount(value: number)
	local action, amount = state.Picked(), Parts.Amount(state)
	if not action or not amount then return end
	local held = AdminCore.Hold(amount, value)
	if not held then return end
	disarm()
	amounts[formKey(action)] = held
	if held == state.Amount() then return end
	state.Amount(held)
	stamp(state.AmountAt, UiClock.Now())
end

-- A step of a tenth of the number's own size: 1 under 10, 10 under 100, 1,000 under 10,000.
local function stepAmount(direction: number)
	local amount = Parts.Amount(state)
	if not amount then return end
	local value = state.Amount()
	if amount.Step then
		setAmount(value + direction * amount.Step)
		return
	end
	-- Going down from 1,000 is a step of 100: the size it is going into.
	local size = math.max(if direction > 0 then value else value - 1, 1)
	setAmount(value + direction * 10 ^ math.floor(math.log10(size) + 1e-9))
end

-- The server's words on the details' line, or ours in their place.
local function answer(text: string, isGood: boolean)
	local now = UiClock.Now()
	vide.batch(function()
		state.Answer(text)
		state.IsAnswerGood(isGood)
		state.AnsweredAt(now)
	end)
	stir(now + Parts.ANSWER_SECONDS)
end

local function updateAsking()
	state.IsAsking(next(pending) ~= nil)
end

local function ask(action: AdminCore.TAction, targets: { Types.TPlayer })
	lastRequest += 1
	local id = lastRequest
	local userIds = table.create(#targets)
	for index, target in targets do
		userIds[index] = target.UserId
	end
	local form = AdminCore.FormOf(action, state.IsTaking())
	local isTaking = Parts.IsTaking(state)
	local amount = if form.Amount then state.Amount() else 0
	pending[id] =
		{ Action = action, Targets = targets, Amount = amount, IsTaking = isTaking, Tint = Parts.PickedTint(state) }
	updateAsking()
	ClientNetworkAdmin.Run.Fire({
		Id = id,
		Action = action.Id,
		Players = userIds,
		Amount = amount,
		Choice = if form.Choice then state.Choice() else 0,
		Text = if form.Text then state.Text() else "",
		IsTaking = isTaking,
	})

	task.delay(Tune.ANSWER_TIMEOUT, function()
		if not pending[id] then return end
		pending[id] = nil
		updateAsking()
		answer("NO ANSWER FROM THE SERVER. TRY AGAIN.", false)
		refuse()
	end)
end

local function run()
	local action = state.Picked()
	if not action or Parts.Blocked(state) then
		refuse()
		return
	end
	if Parts.IsDangerous(state) then
		-- One at a time, and never on one press.
		if state.IsAsking() then return end
		local now = UiClock.Now()
		local since = now - state.ArmedAt()
		if since > Parts.ARM_SECONDS then
			uiSounds.Play("Deal")
			state.ArmedAt(now)
			stir(now + Parts.ARM_SECONDS + 0.5)
			return
		end
		if since < Parts.ARM_GUARD then return end
		disarm()
	end

	ask(action, Parts.Targets(state))
end

local actions: Types.TAdminActions
actions = {
	Close = AdminController.Close,
	PickTab = function(index: number)
		local tab = state.Tabs()[index]
		if not tab then return end
		-- A search still waiting for the hand to stop would come up over the tab.
		if searchThread then task.cancel(searchThread) end
		searchThread = nil
		vide.batch(function()
			state.Query("")
			state.Tab(index)
		end)
		stamp(state.TabAt, UiClock.Now())
		-- The details never speak of a card on another tab.
		pick(tab.Sections[1].Actions[1])
	end,
	Search = function(text: string)
		if searchThread then task.cancel(searchThread) end
		searchThread = task.delay(Tune.SEARCH_DELAY, function()
			searchThread = nil
			local query = string.match(text, "^%s*(.-)%s*$") or ""
			if query == state.Query() then return end
			if (query == "") ~= (state.Query() == "") then stamp(state.TabAt, UiClock.Now()) end
			state.Query(query)
		end)
	end,
	Pick = pick,
	TogglePlayer = function(userId: number)
		local action = state.Picked()
		-- An action on one player moves to whoever is pressed.
		if action and action.Target == "One" then
			setChosen({ [userId] = true })
			return
		end
		local chosen = table.clone(state.Chosen())
		chosen[userId] = if chosen[userId] then nil else true
		setChosen(chosen)
	end,
	ToggleAll = function()
		local chosen: { [number]: boolean } = {}
		local isAll = true
		for _, player in state.Players() do
			chosen[player.UserId] = true
			if not state.Chosen()[player.UserId] then isAll = false end
		end
		setChosen(if isAll then {} else chosen)
	end,
	SetTaking = function(isTaking: boolean)
		if state.IsTaking() == isTaking then return end
		disarm()
		vide.batch(function()
			state.IsTaking(isTaking)
			state.Answer("")
			settle()
		end)
		stamp(state.AmountAt, UiClock.Now())
	end,
	SetChoice = function(index: number)
		local action = state.Picked()
		if not action then return end
		disarm()
		choices[formKey(action)] = index
		state.Choice(index)
		stamp(state.AmountAt, UiClock.Now())
	end,
	SetText = function(text: string)
		disarm()
		state.Text(text)
	end,
	Jump = function(word: string, section: string)
		for index, tab in state.Tabs() do
			if tab.Word ~= word then continue end
			state.JumpTo(section)
			actions.PickTab(index)
			state.JumpTo("")
			return
		end
	end,
	SetAmount = setAmount,
	StepAmount = stepAmount,
	Run = run,
	Stir = function(seconds: number)
		stir(UiClock.Now() + seconds)
	end,
}

-- ============================== What comes back ==============================

-- Sounds each landing on its moment, the clock it was stamped on running it.
local function stepLandings(now: number): boolean
	for index = #landings, 1, -1 do
		local landing = landings[index]
		if now < landing.At then continue end
		table.remove(landings, index)
		landing.Play()
	end

	return #landings > 0
end

local function land(at: number, play: () -> ())
	table.insert(landings, { At = at, Play = play })
	if #landings == 1 then UiClock.Wake(stepLandings) end
end

-- The rarity whose reward an action ends on: its own, or a rare thing's.
local function rarityOf(action: AdminCore.TAction): string
	local accent = action.Accent
	return if type(accent) == "string" and (Theme.Rarities :: any)[accent] then accent else "Rare"
end

-- What the tag over a row says it got or lost: what was lately, added up.
local function gotWords(request: TPending, player: Types.TPlayer, at: number): string
	local action = request.Action
	local form = AdminCore.FormOf(action, request.IsTaking)
	local isGift = action.Verb == "GIVE"
	local sign = if request.IsTaking then "-" else "+"
	if not form.Amount or not isGift then return if isGift then `{sign} {action.Name}` else form.Verb end
	if request.IsTaking and request.Amount >= form.Amount.Max then return "- ALL" end

	local last = got[player.UserId]
	local isMore = last ~= nil
		and last.Id == action.Id
		and last.IsTaking == request.IsTaking
		and at - last.At < Tune.ADD_UP
	local sum = if last and isMore then last.Sum + request.Amount else request.Amount
	got[player.UserId] = { Id = action.Id, Sum = sum, At = at, IsTaking = request.IsTaking }

	return `{sign}{Parts.Number(sum)}`
end

-- What landed on `player`'s row, or left it: its tag and its flash.
local function reward(player: Types.TPlayer, request: TPending)
	local now = UiClock.Now()
	vide.batch(function()
		player.IsLoss(request.IsTaking)
		player.GotText(gotWords(request, player, now))
	end)
	stamp(player.GotAt, now)
end

-- The pieces a throw sends one player: one for one thing, never more than were given.
local function piecesFor(request: TPending): number
	local form = AdminCore.FormOf(request.Action, request.IsTaking)
	-- A time or a share is one thing however big.
	local caption = if form.Amount then form.Amount.Caption else "SECONDS"
	local things = if caption ~= "SECONDS" and caption ~= "PERCENT" then math.ceil(request.Amount) else 1
	return math.clamp(math.min(things, Tune.PIECES_IN_ALL // #request.Targets), 1, Tune.PIECES)
end

-- The picture flies into every row it was given to, the pieces shared out between them and the first on each what
-- rewards it; what is taken flies out of each row and home into the picture. Past the pool a row is rewarded with no
-- piece of its own.
local function throw(request: TPending)
	local action = request.Action
	local isTaking = request.IsTaking
	local each = piecesFor(request)
	local stagger = math.min(Tune.STAGGER, Tune.STAGGER_IN_ALL / (#request.Targets * each))
	local now = UiClock.Now()
	local order = 0
	for _, player in request.Targets do
		for piece = 1, each do
			local setsOff = now + stagger * order
			local tone = Tune.TONE ^ math.min(order, Tune.TONES)
			order += 1
			if order <= #flights then
				local flight = flights[nextFlight]
				nextFlight = nextFlight % #flights + 1
				vide.batch(function()
					flight.Icon(action.Icon)
					flight.Tint(request.Tint)
					flight.Index(order)
					flight.To(player.UserId)
					flight.IsBack(isTaking)
					flight.At(setsOff)
				end)
			end
			-- A row loses it as it sets off and gets it as it lands.
			if piece == 1 then
				land(setsOff + (if isTaking then 0 else AdminUI.FLIGHT_SECONDS), function()
					reward(player, request)
				end)
			end
			land(setsOff + AdminUI.FLIGHT_SECONDS, function()
				uiSounds.Tick(if isTaking then 1 / tone else tone)
				if isTaking then state.Caught(state.Caught() + 1) end
			end)
		end
	end

	stir(now + Tune.STAGGER_IN_ALL + AdminUI.FLIGHT_SECONDS)
	land(now + stagger * (order - 1) + AdminUI.FLIGHT_SECONDS, function()
		uiSounds.Reward(if isTaking then "Common" else rarityOf(action))
	end)
end

-- ============================== The panel and its button ==============================

-- AdminCore's tabs less what the role cannot do, and any tab or section that leaves empty.
local function tabsFor(isDeveloper: boolean): { AdminCore.TTab }
	local tabs = {}
	for _, tab in AdminCore.Tabs do
		local sections = {}
		for _, section in tab.Sections do
			local allowed = {}
			for _, action in section.Actions do
				if AdminCore.CanDo(action, isDeveloper) then table.insert(allowed, action) end
			end
			if #allowed > 0 then table.insert(sections, { Name = section.Name, Actions = allowed }) end
		end
		if #sections == 0 then continue end
		table.insert(tabs, { Word = tab.Word, Icon = tab.Icon, Sections = sections, HasProfile = tab.HasProfile })
	end

	return tabs
end

local function turnTab(step: number)
	local count = #state.Tabs()
	SoundsCore.PlayClick()
	actions.PickTab((state.Tab() - 1 + step) % count + 1)
end

local function mountPanel()
	-- Built the first time it is opened.
	Kept.Mount(function()
		-- Drawn only while it is up or still leaving: shut, it costs nothing.
		local isDrawn = vide.derive(function(): boolean
			return state.IsOpen() or state.Now() - state.ToggledAt() < ScreenMotion.LEAVE_SECONDS
		end)

		return create("ScreenGui")({
			Name = "Admin",
			-- Staff only: never translated, so none of its words go to the cloud table (off here is off under it).
			AutoLocalize = false,
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = Tune.DISPLAY_ORDER,
			Enabled = isDrawn,
			create("Frame")({
				Name = "Root",
				BackgroundTransparency = 1,
				Size = function()
					local scale = state.Scale()
					return UDim2.fromScale(1 / scale, 1 / scale)
				end,
				create("UIScale")({ Scale = state.Scale }),
				AdminUI.Build(state, actions),
			}),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"), state.IsOpen, true)

	GamepadController.Screen({
		IsOpen = state.IsOpen,
		Close = AdminController.Close,
		Bench = { Open = AdminController.Open },
		First = GamepadController.FirstIn("Admin", { "Everyone", "Exit" }),
		Root = GamepadController.RootOf("Admin"),
		Gui = "Admin",
		Prev = function()
			turnTab(-1)
		end,
		Next = function()
			turnTab(1)
		end,
		Tabs = { First = "Tab1", Last = `Tab{#state.Tabs()}` },
		Keys = {
			{ Key = Enum.KeyCode.ButtonX, Press = run, Button = { "Run" } },
		},
	})
end

local function mountIcon()
	local picture = Icons.Pictures[EIcons.Admin]
	icon = TopbarPlus.new()
	icon
		:setName("Admin")
		:setImage(picture.Image)
		:modifyTheme({ "IconImage", "ImageRectOffset", picture.Offset })
		:modifyTheme({ "IconImage", "ImageRectSize", Icons.PICTURE_CELL_SIZE })
		:setCaption("Admin")
		-- Last on the left, whichever was made first.
		:setOrder(50)
		:bindEvent("selected", function()
			(openInPlace or AdminController.Open)()
		end)
		:bindEvent("deselected", AdminController.Close)
	Topbar.Dress(icon, {
		IsSelected = state.IsOpen,
		HasBrackets = false,
		Now = state.Now,
		OnPress = stir,
		IsShown = function(): boolean
			return isIconShown()()
		end,
	})

	local widget = icon.widget
	for _, property in { "AbsolutePosition", "AbsoluteSize" } do
		widget:GetPropertyChangedSignal(property):Connect(function()
			AdminController.IconMoved:Fire()
		end)
	end
	AdminController.IconMoved:Fire()

	-- Shut by EXIT or its dim, the button is let go with it.
	vide.root(function()
		vide.effect(function()
			if not state.IsOpen() then icon:deselect() end
		end)
	end)
end

local function grant(isDeveloper: boolean)
	if isMounted then return end
	isMounted = true
	state.Tabs(tabsFor(isDeveloper))
	pick(state.Tabs()[1].Sections[1].Actions[1])
	updateScale()
	mountPanel()
	mountIcon()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(updateScale)
	task.spawn(function()
		while true do
			task.wait(Tune.LOOK_EVERY)
			look()
		end
	end)
end

-- You first, then everybody by the name they go by.
local function setPlayers(list: { Types.TPlayer })
	table.sort(list, function(a, b)
		if a.IsSelf ~= b.IsSelf then return a.IsSelf end
		return string.lower(a.DisplayName) < string.lower(b.DisplayName)
	end)
	state.Players(list)
end

AdminController.OnStart = function()
	ConsoleController.OnAccess:Connect(function()
		grant(ConsoleController.IsDeveloper == true)
	end)
	if ConsoleController.IsDeveloper ~= nil then grant(ConsoleController.IsDeveloper) end
end

AdminController.OnPlayerConnected = function(player: Player)
	local list = table.clone(state.Players())
	for _, each in list do
		if each.UserId == player.UserId then return end
	end
	table.insert(list, {
		UserId = player.UserId,
		Name = player.Name,
		DisplayName = player.DisplayName,
		IsSelf = player == LocalPlayer,
		GotAt = source(-math.huge),
		GotText = source(""),
		IsLoss = source(false),
	})
	setPlayers(list)
end :: TPlayerEvents.OnPlayerConnected

AdminController.OnPlayerDisconnected = function(player: Player)
	local list = {}
	for _, each in state.Players() do
		if each.UserId ~= player.UserId then table.insert(list, each) end
	end
	got[player.UserId] = nil
	setPlayers(list)
	if not state.Chosen()[player.UserId] then return end
	-- Gone, they are nobody to press for: the button goes back to saying so.
	local chosen = table.clone(state.Chosen())
	chosen[player.UserId] = nil
	setChosen(chosen)
end :: TPlayerEvents.OnPlayerDisconnected

ServerNetworkAdmin.Answer.On(function(id: number, isOk: boolean, text: string)
	local request = pending[id]
	if not request then return end
	pending[id] = nil
	updateAsking()
	-- Another card has been picked since: its line is not this one's to write.
	local current = state.Picked()
	if current and current.Id == request.Action.Id then answer(string.upper(text), isOk) end
	if not isOk then
		refuse()
		return
	end
	-- Nobody is left to fly to.
	task.delay(Tune.LOOK_AFTER, look)
	if request.Action.IsLeaving or #request.Targets == 0 then
		uiSounds.Reward(rarityOf(request.Action))
		return
	end
	throw(request)
end)

ServerNetworkAdmin.Holdings.On(function(userId: number, list: { { Key: string, Count: number } })
	-- Somebody else has been picked since.
	local looked = Parts.Looked(state)
	if not looked or looked.UserId ~= userId then return end
	local before = state.Held() or {}
	local held = {}
	local isSame = true
	for _, entry in list do
		held[entry.Key] = entry.Count
		if before[entry.Key] ~= entry.Count then isSame = false end
	end
	for key in before do
		if held[key] == nil then isSame = false end
	end
	-- Asked again every few seconds: every card reads it, so it is written only when something changed.
	if not isSame then state.Held(held) end
end)

return Ignis.Register(AdminController)
