-- The lobby's screen (GDD 3): the designer's HUD (Hud), every pad's light and board, the mission map a party is picked on
-- and the queue that follows it (Party; MissionMapController draws the planet under it), the classes screen (Classes), the top bar's Daily, Codes and Settings buttons, and
-- opening the weapons, index, daily and orders screens (WeaponsController, IndexController, DailyController,
-- OrdersController). The server decides everything (LobbyService); this draws what it is told and sends requests.
-- A pad's light is this player's own answer to "could I step on now", which is why it is drawn here.
--
-- A countdown is sent as seconds left at the moment of a change and counted down here, so the server only sends on a
-- change rather than every second.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local SettingsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.SettingsController)
local CodesController = require(script.Parent.CodesController)
local FreeRewardsController = require(script.Parent.FreeRewardsController)
local AfkController = require(script.Parent.AfkController)
local CrosshairController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CrosshairController)
local MusicController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.MusicController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local ProfileController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ProfileController)
local BlurController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BlurController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local DebugInfoController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DebugInfoController)
local PlayerModule = require(Players.LocalPlayer.PlayerScripts:WaitForChild("PlayerModule") :: ModuleScript) :: any
local TopbarPlus = require(ReplicatedStorage.GlobalShared.TopbarPlus)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local KeybindsCore = require(ReplicatedStorage.GlobalShared.Core.KeybindsCore)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local ToastParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ToastParts)
local Topbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Topbar)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local copyCharacter = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.copyCharacter)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local LevelStars = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LevelStars)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local TopNotice = require(script.TopNotice)
local Classes = require(script.Classes)
local WeaponsController = require(script.Parent.WeaponsController)
local EquipmentController = require(script.Parent.EquipmentController)
local IndexController = require(script.Parent.IndexController)
local DailyRewardsController = require(script.Parent.DailyRewardsController)
local DailyController = require(script.Parent.DailyController)
local LobbyEnteringController = require(script.Parent.LobbyEnteringController)
local SpinsController = require(script.Parent.SpinsController)
local OrdersController = require(script.Parent.OrdersController)
local LevelRewardsController = require(script.Parent.LevelRewardsController)
local ShopController = require(script.Parent.ShopController)
local InviteGiftController = require(script.Parent.InviteGiftController)
local MutationController = require(script.Parent.MutationController)
local BlackMarketController = require(script.Parent.BlackMarketController)
local RangeController = require(script.Parent.RangeController)
local bodyWalk = require(script.Parent.Parent.Utils.bodyWalk)
local panelTop = require(script.Parent.Parent.Utils.panelTop)
local pageSpread = require(script.Parent.Parent.Utils.pageSpread)
local classAvatar = require(script.Parent.Parent.Utils.classAvatar)
local Hud = require(script.Hud)
local Party = require(script.Party)
local Queue = require(script.Party.Queue)
local PadExit = require(script.Party.Exit)
local PadArt = require(script.PadArt)
local Shot = require(script.Shot)
local viewDark = require(script.Parent.Parent.Utils.viewDark)
local Board = require(script.Party.Board)
local Ghosts = require(script.Party.Ghosts)
local Invite = require(script.Party.Invite)
local Friends = require(script.Friends)
local Picking = require(script.Picking)
local Invitation = require(script.Party.Invitation)
local PartyParts = require(script.Party.Parts)
local Types = require(script.Types)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local ServerNetworkLobby = NetworkMeta.Server.Lobby
local ClientNetworkLobby = NetworkMeta.Client.Lobby
local ServerNetworkClasses = NetworkMeta.Server.Classes
local ClientNetworkClasses = NetworkMeta.Client.Classes

local LocalPlayer = Players.LocalPlayer
local source = vide.source
local create = vide.create
local EPhase = PadsCore.EPhase
local ERefusal = PadsCore.ERefusal
local EInvite = PadsCore.EInvite

local NOTICE_SECONDS = 3
-- His screens' width; the height is Theme.DESIGN_HEIGHT.
local DESIGN_WIDTH = 1920
-- A screen opened from over another (the Gems pill's +, a top bar icon) comes in once the other has left: every screen
-- leaves in 0.2 to 0.22 s, and two fading through each other read as a jumble.
local SWAP_SECONDS = 0.2
-- The HUD slides in this long after the lobby is up, so the first frames' hitches are behind it; the profile's
-- numbers roll in once the pieces they stand on have landed.
local ENTER_DELAY = 0.3
local ROLL_DELAY = 0.55
local MUSIC_FADE_SECONDS = 4
-- While something waits on the daily screen (today's reward, a free spin), or the index has a discovery to show, the
-- light crosses the button calling for it this often; the daily screen also opens by itself once a lobby visit when a
-- reward waits, as soon as nothing else is up.
local DAILY_CALL_SECONDS = 2.6
local DAILY_CALL_SHEEN = 0.7
-- The light catches the Gems counter's stone this often while nothing covers the whole view.
local GEM_GLINT_SECONDS = 4.5
-- The light crosses PLAY as often as it catches the stone, half a period apart, so the two never catch together.
local PLAY_CALL_SECONDS = GEM_GLINT_SECONDS
local PLAY_CALL_OFFSET = GEM_GLINT_SECONDS / 2
-- A pad's light: free to take (green), a party waiting with room this player may join (yellow), and closed to him
-- (red: full, being picked, leaving, locked or friends only). His own pad shows what everybody else sees of it.
local OPEN_COLOR = Theme.Color.Action
local WAITING_COLOR = Theme.Color.Gold
local CLOSED_COLOR = Theme.Color.Boss
-- Stepping into a pad he can take stops the body there and then, rather than when the server's poll has seen it and
-- answered; if no answer puts him on it by then, he is let go.
local STUN_SECONDS = 1.2
-- How hard a body arriving on this player's pad pushes the camera in (studs a second; it springs back).
local ARRIVAL_NUDGE = 9
-- Invites: how often the open list looks again at who stands on which pad, how long an answer stands on a card before
-- it offers INVITE again (SENT for as long as the invite stands, the rest a moment), how often the light crosses JOIN
-- on a party's invite on show, and how many invites may wait behind it.
local InviteTune = table.freeze({
	ON_PAD_SECONDS = 0.5,
	ANSWER_SECONDS = 4,
	CALL_SECONDS = 2.6,
	QUEUE = 4,
	-- An invite waits this long at the most for the inviter's face (seconds).
	FACE_WAIT = 1,
	-- Friends online elsewhere: how many cards at most (Roblox's own picker, the last card, has every friend), how often
	-- the open list reads them again, and how long a Roblox invite to one stands on their card. Roblox says nothing of
	-- what its prompt did (GameInvitePromptClosed's ids are always empty), so a prompt that shut reads as SENT; one that
	-- never came up (it can take 20 s or never show) lets the card go after ASK_SECONDS.
	FRIENDS_SHOWN = 20,
	FRIENDS_READ_SECONDS = 30,
	FRIEND_SENT_SECONDS = 60,
	FRIEND_ASK_SECONDS = 25,
	FRIEND_REFUSED_SECONDS = 3,
})
-- The keys swallowed while the body is held on a pad (updateControls), over everything else bound to them.
-- One table: this file's main chunk is at Luau's 200 locals.
local HOLD = table.freeze({
	ACTION = "PadHold",
	PRIORITY = Enum.ContextActionPriority.High.Value + 1,
	KEYS = table.freeze({
		Enum.KeyCode.W,
		Enum.KeyCode.A,
		Enum.KeyCode.S,
		Enum.KeyCode.D,
		Enum.KeyCode.Up,
		Enum.KeyCode.Down,
		Enum.KeyCode.Left,
		Enum.KeyCode.Right,
		Enum.KeyCode.Space,
	}),
})

type TPadState = {
	Phase: number,
	Count: number,
	MaxPlayers: number,
	Mission: number,
	Difficulty: number,
	IsFriendsOnly: boolean,
	HostId: number,
	Total: number,
	IsTimeAdded: boolean,
}

-- Screens taking each other's place.
type TSwap = {
	-- A screen waiting for the one it replaces to leave (swapTo), and when it comes in.
	Open: (() -> ())?,
	At: number,
	-- A screen a gun's slab on the weapons screen opened (the free rewards, the daily rewards: its IsOpen) and that gun:
	-- shut by its own EXIT, the weapons screen comes back on it, as it does from under the offer card.
	Back: { IsOpen: () -> boolean, Gun: number }?,
	-- The screens of controllers this one does not know (AddScreen), and how far right their buttons reach on the top
	-- bar's left, in screen px (SetTopbarLeft).
	Screens: vide.Source<{ TScreen }>,
	TopbarLeft: number,
	-- Whether one of them takes the HUD's Gems counter down.
	IsBare: () -> boolean,
}
-- HeldGems, IsLandingGems: sources of the Gems it pays that are still in the air, for the counter to hold back.
export type TScreen = {
	IsOpen: () -> boolean,
	Close: () -> (),
	HeldGems: (() -> number)?,
	IsLandingGems: (() -> boolean)?,
	-- Whether it takes the HUD's Gems counter down too, having one of its own.
	IsBare: (() -> boolean)?,
}

local LobbyController = {}

-- (the input) as a hand takes hold of the mission map's globe (MissionMapController follows it).
LobbyController.OnMapGrabbed = Signal.new()

local pads: { Types.TPadView } = {}
-- os.clock() each pad's countdown ends at, or nil.
local endsAt: { [number]: number? } = {}
-- The last PadState per pad: the server sends them on joining, which can be before the pads' views exist.
local latest: { [number]: TPadState } = {}
local arts: { [number]: PadArt.TPadArt } = {}
-- Each pad's spots in the world (Shot.SpotsOf).
local padSpots: { [number]: { Vector3 } } = {}
-- Host UserId -> whether he is this player's friend, for friends-only pads. Fetched once each: it is a web call.
local isFriendOf: { [number]: boolean } = {}
local isFriendFetching: { [number]: boolean } = {}
local noticeThread: thread? = nil

local state: Types.TLobbyState = {
	Scale = source(1),
	PageScale = source(1),
	TopInset = source(0),
	TopbarRoom = source(0),
	TopbarRoomRight = source(0),
	RightMargin = source(nil :: number?),
	PageTop = source(0),
	PanelTop = panelTop.Top,
	PageSpread = pageSpread.Spread,
	Pads = pads,
	CurrentPad = source(0),
	IsChoosing = source(false),
	IsHost = source(false),
	Members = source({} :: { Types.TPartyMember }),
	MapPins = source({} :: { Types.TMapPin }),
	PadFriends = source(0),
	BossKills = source({} :: { [string]: number }),
	DifficultyBests = source({} :: { [string]: { number } }),
	DifficultyShown = source({} :: { [string]: number }),
	MissionsDone = source({} :: { [string]: boolean }),
	MissionsBought = source({} :: { [string]: boolean }),
	MissionsShown = source({} :: { [string]: boolean }),
	MissionOpenAt = source(-math.huge),
	MissionPoppedAt = source(-math.huge),
	BuyAskedAt = source(-math.huge),
	UnlockAt = source(-math.huge),
	UnlockFrom = source(1),
	Level = source(1),
	PickPlayers = source(PadsCore.DEFAULT_PLAYERS),
	PickDifficulty = source(MapsCore.DIFFICULTIES[1]),
	PickMission = source(MissionsCore.LIST[1].Id),
	PickFriendsOnly = source(false),
	ChoosingAt = source(-math.huge),
	MissionAt = source(-math.huge),
	MissionFrom = source(MissionsCore.LIST[1].Id),
	DifficultyAt = source(-math.huge),
	DifficultyFrom = source(MapsCore.DIFFICULTIES[1]),
	CreatedAt = source(-math.huge),
	PartyRefusedAt = source(-math.huge),
	PartyCallAt = source(-math.huge),
	OwnsPiece = EquipmentController.OwnsPiece,
	Notice = source({ Kind = "Note", Text = "" } :: Types.TNotice),
	NoticeAt = source(-math.huge),
	NoticeAskedAt = source(-math.huge),
	NoticeGoneAt = source(0),
	IsInviteOpen = source(false),
	InviteAt = source(-math.huge),
	InvitePlayers = source({} :: { Types.TInvitePlayer }),
	InviteResults = source({} :: { [number]: Types.TInviteResult }),
	InviteOnPad = source({} :: { [number]: number }),
	OnlineFriends = source(nil :: { Types.TOnlineFriend }?),
	FriendInvites = source({} :: { [number]: Types.TFriendInvite }),
	Invitation = source(nil :: Types.TInvitation?),
	InvitationAt = source(-math.huge),
	InvitationGoneAt = source(-math.huge),
	InvitationAnswer = source(""),
	InvitationSeconds = source(0),
	InvitationCallAt = source(-math.huge),
	Now = source(UiClock.Now()),
	EnteredAt = source(math.huge),
	XpFrom = source(0),
	XpTo = source(0),
	XpAt = source(-math.huge),
	GemsFrom = source(0),
	GemsTo = source(0),
	GemsAt = source(-math.huge),
	GemsHeld = source(0),
	XpHeld = source(0),
	IsGemsFed = source(false),
	GemGlintAt = source(-math.huge),
	IsGemsDocked = source(false),
	GemsDockAt = source(Vector2.zero),
	IsDailyReady = source(false),
	IsDailyWaiting = source(false),
	IndexCount = source(0),
	OrdersReady = source(0),
	CanUpgradeWeapons = source(false),
	CanUpgradeClasses = source(false),
	HasNewCosmetic = source(false),
	HasNewPiece = source(false),
	CanBrew = source(false),
	LevelsReady = source(0),
	CallAt = source(-math.huge),
	PlayAt = source(-math.huge),
	PlayRefusedAt = source(-math.huge),
	PlayCallAt = source(-math.huge),
	IsCovered = source(false),
	CoveredAt = source(-math.huge),
	IsPlateCovered = source(false),
	PlateCoveredAt = source(-math.huge),
	IsBare = source(false),
	BareAt = source(-math.huge),
	IsClassesOpen = source(false),
	ClassesToggledAt = source(-math.huge),
	ClassesPage = source("Classes" :: Types.TClassesPage),
	ClassesPageAt = source(-math.huge),
	ClassesPageFrom = source("Classes" :: Types.TClassesPage),
	ClassesTabAt = source(-math.huge),
	ShownClass = source(Classes.STARTING_CLASS),
	ClassPickedAt = source(-math.huge),
	ShownAbility = source(1),
	IsAbilityHelpOpen = source(false),
	AbilityPickedAt = source(-math.huge),
	ClassLevels = source({} :: { [number]: { number } }),
	OwnedClasses = source({ [Classes.STARTING_CLASS] = true } :: { [number]: boolean }),
	EquippedClass = source(Classes.STARTING_CLASS),
	PickedClass = source(Classes.STARTING_CLASS),
	ClassEquippedAt = source(-math.huge),
	Gems = source(0),
	Energy = MutationController.Energy,
	UpgradeAsks = source({} :: { Types.TUpgradeAsk }),
	UpgradeFlights = source({} :: { [string]: { [number]: number } }),
	UpgradeRefusedAt = source(-math.huge),
	GemsGlyph = source(nil :: GuiObject?),
	Avatar = source(nil :: Model?),
	WornDress = source(nil :: any),
	WornCopy = source(nil :: { Copy: Model, Class: number }?),
}

local stir = UiClock.Motion(state.Now)
-- The first of our icons on the top bar's right (Daily), which the top row's room on the right ends at: Roblox's own
-- inset does not count TopbarPlus's icons.
local firstRightIcon: GuiObject? = nil
-- The last of them (Settings), its panel's right edge in screen px once laid out, and the lobby gui's right edge in
-- screen px (state.RightMargin is the room between, in page px).
local lastRightIcon: GuiObject? = nil
local topbarRightEdge: number? = nil
local lobbyRightEdge = 0
local isProfileShown = false
-- The class an Equip asked for and not answered yet: the slab takes no other press meanwhile.
local equipAsked: number? = nil
-- The class a Buy asked for and not answered yet: its Sync is the answer, so no Upgrade is asked meanwhile (each Sync
-- answers the oldest ask).
local buyAsked: number? = nil
-- When each next plays: the buttons' calls, the daily screen's opening by itself, the glint on the Gems counter, PLAY's
-- call and the party's.
local nextAt = {
	Buttons = math.huge,
	Daily = math.huge,
	GemGlint = math.huge,
	Play = math.huge,
	Party = math.huge,
}
-- The local body's root, while it has one.
local selfRoot: BasePart? = nil
-- os.clock until which the body is held for a pad it stepped into, before the server has put it on it, and that pad.
local stunnedUntil = -math.huge
local stunnedPad = 0
-- A pad whose stun ran out with no answer: not stunned on again until the body has stepped off it.
local unansweredPad = 0
local isMovementSunk = false
local hasOpenedDaily = false
-- Whether the classes screen has left for the offer card over it (ShopController's) and comes back as the card goes: it
-- still counts as up, keeping its blur, its sound under water and the class on show.
local isClassesCovered = false
local swap = { At = 0, Screens = source({} :: { TScreen }), TopbarLeft = 0 } :: TSwap
swap.IsBare = function(): boolean
	for _, screen in swap.Screens() do
		if screen.IsBare and screen.IsBare() then return true end
	end
	return false
end
-- Every character's root, to see who stands on which spot of a pad.
local bodies: { [Model]: BasePart } = {}
-- While on a pad: the spots the camera's shot frames (Shot.Taken's bits) and the viewport shape it was framed for.
local isShotHeld = false
local shotTaken = 0
local shotFramed = 0
local shotAspect = 0
-- The open places' bodies on this player's pad (Ghosts) by spot, the pad they stand on, the one under the pointer, and
-- when they were last stepped; where they are built, and the layer their pad buttons stand in.
local ghosts: { Ghosts.TGhost } = {}
local ghostPad = 0
local hoveredGhost: Ghosts.TGhost? = nil
local ghostsAt = UiClock.Now()
local ghostFolder: Folder? = nil
local ghostLayer: ScreenGui? = nil
-- Every other player in this server as the invite list shows them, by user id: one table each while they are here.
local invitePlayers: { [number]: Types.TInvitePlayer } = {}
local nextOnPadLook = 0
-- Friends online elsewhere as last read (nil before the first read), one table each by user id and place so a card
-- stays while its friend stays put, and when the open list reads them next.
local friendsRead: { Types.TOnlineFriend }? = nil
local friendCards: { [string]: Types.TOnlineFriend } = {}
local isReadingFriends = false
local nextFriendsRead = 0
-- Parties' invites waiting behind the one on show, oldest first, and when the light next crosses its JOIN.
local invitationQueue: { Types.TInvitation } = {}
local nextInvitationCall = math.huge

-- Pad `index` as the server last described it (its phase, places and countdown as sources), or nil before the pads
-- are in. DropBayController draws each pad's bay by it.
function LobbyController.PadView(index: number): Types.TPadView?
	return pads[index]
end

-- The lobby's sources, for a controller that draws from them (MissionMapController): read, and only MapPins written.
LobbyController.State = state

-- A body sat in a pod that is no player's (a party's bot: PartyBotsController) takes its place in the camera's shot and lifts
-- the black body off it as a player's does, until dropped.
function LobbyController.AddBody(model: Model, root: BasePart)
	bodies[model] = root
end

function LobbyController.DropBody(model: Model)
	bodies[model] = nil
end

-- The places of this player's pad with somebody in them (Shot.Taken's bits).
function LobbyController.TakenSpots(): number
	return shotTaken
end

-- Whether the classes or weapons page is up: the pages that show a body on a stage, which the head tags make way for.
function LobbyController.IsPageOpen(): boolean
	return state.IsClassesOpen() or isClassesCovered or WeaponsController.IsOpen()
end

-- What a piece in a gui of its own needs to stand with the lobby's (the player list), each a source read, so a view
-- that calls one follows it: the 1080 page's fit (scale, and its top's px off the screen's top), Roblox's top bar
-- height, whether a screen covers the lobby, and when the lobby opened (math.huge until it has).
function LobbyController.PageScale(): number
	return state.PageScale()
end

function LobbyController.PageTop(): number
	return state.PageTop()
end

-- How far down the screen its top is taken, in screen px: Roblox's top bar, or the Gems counter's row where that reaches
-- lower. Reads vide sources.
function LobbyController.TopReach(): number
	return math.max(state.TopInset(), Hud.TOP_ROW_BOTTOM * state.Scale())
end

-- The tutorial's lobby part (LobbyTutorialController) counts: nothing comes in over it.
function LobbyController.IsCovered(): boolean
	return state.IsCovered() or Hud.Guide.IsHeld()
end

function LobbyController.EnteredAt(): number
	return state.EnteredAt()
end

-- How far off its edge such a piece is, and the light crossing it as it lands, on the HUD's own entrance and step
-- aside (Hud.Away, Hud.Landing), so it comes and goes with the rest of the HUD. Make them inside a vide root.
function LobbyController.Away(delay: number): () -> number
	return Hud.Away(state, delay)
end

function LobbyController.Landing(delay: number): () -> number
	return Hud.Landing(state, delay)
end

-- Page px from the screen's right edge to the top bar's Settings button's panel's right edge, nil until laid out: what
-- stands on the screen's right ends level with it. Reads a source, so a view that calls it follows it.
function LobbyController.RightMargin(): number?
	return state.RightMargin()
end

-- The highest any card on the screen's right reaches on the 1080 page (a party's invite, the surprise gift's toast)
-- while one is up, nil while none is: what stands above them stops short of it.
function LobbyController.RightCardTop(): number?
	local top = nil
	if state.Invitation() ~= nil and state.InvitationGoneAt() < state.InvitationAt() then top = Invitation.TOP end
	if InviteGiftController.IsShowing() then
		top = if top then math.min(top, InviteGiftController.TOP) else InviteGiftController.TOP
	end
	return top
end

-- Rolls the HUD's level and Gems to the profile's. The first time, the bar fills from the start of the level and the
-- Gems count up from 0, after the HUD has landed; after that each rolls on from where it stands.
local function showProfile()
	local now = UiClock.Now()
	local xp = PrizesCore.LevelPoint(ProfileController.Level, ProfileController.Xp - state.XpHeld())
	local at = math.max(now, state.EnteredAt() + ROLL_DELAY)
	-- XP landing while the plate still rolls aims that roll further, so each slice steps the fill on: rolled again from
	-- its start, each slice set off slower than the fill was going, and a spin's XP crawled in long after its pieces.
	local isXpRolling = isProfileShown and now < state.XpAt() + Hud.ROLL_SECONDS
	vide.batch(function()
		if isProfileShown then
			if not isXpRolling then state.XpFrom(Hud.Rolled(state.XpFrom(), state.XpTo(), state.XpAt(), now)) end
			state.GemsFrom(Hud.Rolled(state.GemsFrom(), state.GemsTo(), state.GemsAt(), now))
		else
			state.XpFrom(ProfileController.Level)
			state.GemsFrom(0)
		end
		state.XpTo(xp)
		if not isXpRolling then state.XpAt(at) end
		-- Gems still held may be spent already.
		state.GemsTo(math.max(ProfileController.Gems - state.GemsHeld(), 0))
		state.GemsAt(at)
		state.Gems(ProfileController.Gems)
	end)
	isProfileShown = true
	stir(at + Hud.ROLL_SECONDS)
end

-- The Gems a screen is flying into the pill: held back, then shown exactly as each slice lands, since the landings
-- are the motion. A screen's claim arrives after the Sync that paid it, so the hold puts the pill back where it was.
local function holdGems(held: number, isFed: boolean)
	state.IsGemsFed(isFed)
	if held == state.GemsHeld() then return end
	local shown = math.max(ProfileController.Gems - held, 0)
	vide.batch(function()
		state.GemsHeld(held)
		state.GemsFrom(shown)
		state.GemsTo(shown)
		state.GemsAt(-math.huge)
	end)
end

-- Whether a screen the player opened is up: the ones closeScreens shuts. A new screen joins both lists.
local function isPlayerScreenUp(): boolean
	for _, screen in swap.Screens() do
		if screen.IsOpen() then return true end
	end

	return state.IsClassesOpen()
		or isClassesCovered
		or WeaponsController.IsOpen()
		or IndexController.IsOpen()
		or OrdersController.IsOpen()
		or LevelRewardsController.IsOpen()
		or DailyController.IsOpen()
		or SettingsController.IsOpen()
		or CodesController.IsOpen()
		or FreeRewardsController.IsOpen()
		or ShopController.IsOpen()
		or MutationController.IsOpen()
		or BlackMarketController.IsOpen()
end

-- On a pad the queue (or the party screen) takes the whole view, and the last run's results take it on arrival. A
-- screen swapping in for another (swapTo) counts from the moment it is asked: between the one leaving and the one
-- coming, the HUD came back for a moment and went again.
local function isScreenUp(): boolean
	return state.CurrentPad() ~= 0
		or LobbyEnteringController.IsOpen()
		or isPlayerScreenUp()
		or swap.Open ~= nil
		or BlackMarketController.IsVisiting()
end

-- Only presses are swallowed. The key the body walked onto the pad with is still down when this is bound, and
-- swallowing its release left whatever reads it walking for as long as the body was held.
local function sinkMovement(_: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then return Enum.ContextActionResult.Sink end
	return Enum.ContextActionResult.Pass
end

-- The body walks only off a pad and while no screen covers the lobby. On a pad, or stopped stepping into one, the
-- movement keys are swallowed as well: with the controls off, the engine still turned the Humanoid's MoveDirection from
-- them through ContextActionService (a playtest: a sunk W left it at zero, an unsunk S did not), and every turn of it
-- scuffs dust and sound at the feet (FootstepsController). A key already down as the body is held is not swallowed,
-- so bodyWalk keeps it from walking.
local function updateControls()
	local isHeld = state.CurrentPad() ~= 0 or os.clock() < stunnedUntil
	-- A pad's left stick works a menu's selection too: the body stands while one is up.
	-- The tutorial's lobby part holds it too: there is nowhere to go but where it points.
	local isStill = isHeld or state.IsCovered() or GamepadController.IsMenuOpen() or vide.untrack(Hud.Guide.IsHeld)
	PlayerModule:GetControls():Enable(not isStill)
	if isHeld == isMovementSunk then return end
	isMovementSunk = isHeld
	bodyWalk.Hold(isHeld)
	if isHeld then
		ContextActionService:BindActionAtPriority(
			HOLD.ACTION,
			sinkMovement,
			false,
			HOLD.PRIORITY,
			table.unpack(HOLD.KEYS)
		)
	else
		ContextActionService:UnbindAction(HOLD.ACTION)
	end
end

-- Sets a HUD flag and stamps when it changed, keeping Now ticking while the HUD slides. Whether it changed.
local function restamp(flag: vide.Source<boolean>, at: vide.Source<number>, value: boolean): boolean
	if flag() == value then return false end
	local now = UiClock.Now()
	vide.batch(function()
		flag(value)
		at(now)
	end)
	stir(now + Classes.SETTLE_SECONDS)
	return true
end

-- Whether a screen covers the lobby now, stamped as that changes, so the HUD steps aside and comes back.
local function updateCover()
	local isCovered = isScreenUp()
	local isClassesUp = state.IsClassesOpen() or isClassesCovered
	local isDocked = isClassesUp or WeaponsController.IsOpen()
	if isDocked then
		local dock = if isClassesUp then Classes.GEMS_DOCK else WeaponsController.GEMS_DOCK
		if state.GemsDockAt() ~= dock then state.GemsDockAt(dock) end
	end
	if state.IsGemsDocked() ~= isDocked then state.IsGemsDocked(isDocked) end
	-- The level plate stays up over the daily, codes and orders screens: what they pay in XP flies into it.
	restamp(
		state.IsPlateCovered,
		state.PlateCoveredAt,
		isCovered and not DailyController.IsOpen() and not CodesController.IsOpen() and not OrdersController.IsOpen()
	)
	-- The Gems counter stays up over the shops, where Gems are spent and land, and goes for settings, which has no use
	-- for it, and for the offer card (ShopController's), which sells for Robux: the card is all that is up.
	restamp(
		state.IsBare,
		state.BareAt,
		LobbyEnteringController.IsOpen()
			or state.CurrentPad() ~= 0
			or SettingsController.IsOpen()
			or ShopController.IsPopupUp()
			or (BlackMarketController.IsVisiting() and not BlackMarketController.IsOpen())
			or swap.IsBare()
	)
	if not restamp(state.IsCovered, state.CoveredAt, isCovered) then return end

	RangeController.SetCovered(isCovered)
	DebugInfoController.SetCovered(isCovered)
	Kept.Hold(isCovered)
	updateControls()
end

-- Swaps `copy` into `slot`, destroying the copy it held.
local function replaceCopy(slot: vide.Source<Model?>, copy: Model?)
	if not copy then return end
	local old = slot()
	slot(copy)
	if old then old:Destroy() end
end

-- A fresh copy of the avatar for the classes screen's stage, as it looks now. It is taken bare and dressed as the class on show in the looks worn (Classes/Stage), so a change made on the
-- equipment page shows on it.
local function takeAvatar()
	local character = LocalPlayer.Character
	if not character then return end
	local copy = copyCharacter(character)

	replaceCopy(state.Avatar, if copy then classAvatar.Bare(copy) else nil)
end

-- `page`: the tab it opens on, CLASSES when nil.
local function setClassesOpen(isOpen: boolean, page: Types.TClassesPage?)
	-- Shut while covered: it has already left, so only the room, its blur and sound go.
	if not isOpen and isClassesCovered then
		isClassesCovered = false
		updateCover()
		SoundsCore.SetMuffled("Classes", false)
		BlurController.SetBlurred("Classes", false)
		Classes.SetInRoom(state, false)
		return
	end
	if state.IsClassesOpen() == isOpen then return end
	if isOpen then takeAvatar() end
	-- The screen stands the avatar in the dressing room, the camera with it: before the pages draw, so their copies
	-- go into a room already in the world. Where there is none the world behind is blurred.
	local isInRoom = Classes.SetInRoom(state, isOpen)
	local now = UiClock.Now()
	vide.batch(function()
		state.IsClassesOpen(isOpen)
		state.ClassesToggledAt(now)
		-- The CHARACTER slab opens the screen on its own page and the player's own class, whichever was left up, the
		-- description shut.
		if isOpen then
			state.ClassesPage(page or "Classes")
			state.ClassesPageAt(-math.huge)
			state.ClassesTabAt(-math.huge)
			state.IsAbilityHelpOpen(false)
			if state.ShownClass() ~= state.EquippedClass() then
				state.ShownClass(state.EquippedClass())
				state.ShownAbility(1)
			end
			state.ClassPickedAt(-math.huge)
		end
	end)
	EquipmentController.ShowFor(state.ClassesPage(), isOpen, true)
	stir(now + Classes.SETTLE_SECONDS)
	updateCover()
	SoundsCore.SetMuffled("Classes", isOpen)
	BlurController.SetBlurred("Classes", isOpen and not isInRoom)
end

-- The offer card came up over the classes screen or went: the screen (and its equipment page) leaves as it does when
-- shut and comes back as it opens, on the class and page it was left on.
local function coverClasses(isOn: boolean)
	if isOn == isClassesCovered or (isOn and not state.IsClassesOpen()) then return end
	isClassesCovered = isOn
	-- The room stays behind the card, blurred as the world behind any card is.
	if Classes.HasRoom() then BlurController.SetBlurred("Classes", isOn) end
	local now = UiClock.Now()
	vide.batch(function()
		state.IsClassesOpen(not isOn)
		state.ClassesToggledAt(now)
	end)
	EquipmentController.ShowFor(state.ClassesPage(), not isOn, true)
	stir(now + Classes.SETTLE_SECONDS)
	updateCover()
end

-- Shuts every screen the player opened; whether one was up.
local function closeScreens(): boolean
	-- Shut for another screen or the world: nothing to go back to.
	swap.Back = nil
	if not isPlayerScreenUp() then return false end

	setClassesOpen(false)
	WeaponsController.Close()
	IndexController.Close()
	OrdersController.Close()
	LevelRewardsController.Close()
	DailyController.Close()
	SettingsController.Close()
	CodesController.Close()
	FreeRewardsController.Close()
	ShopController.Close()
	MutationController.Close()
	BlackMarketController.Close()
	for _, screen in swap.Screens() do
		screen.Close()
	end
	return true
end

-- Opens a screen in place of whichever is up: that one leaves first, then `open` runs (update), so one screen is up
-- at a time and two never fade through each other. With nothing up it opens at once; already up (`isOpen`), it stays.
-- `system` (an ESystems value): what the screen is for, which says it is closed in its place while it is switched off live.
local function swapTo(open: () -> (), isOpen: () -> boolean, system: string?)
	if isOpen() or LobbyController.IsClosed(system) then return end
	-- Asked before the screens shut: their shutting updates the HUD's cover at once, and the swap keeps it covered.
	swap.Open = open
	swap.At = UiClock.Now() + SWAP_SECONDS
	if not closeScreens() then
		swap.Open = nil
		open()
	end
end

-- A screen of a controller that requires this one (the admin panel's): it counts as a screen the player opened, shut for
-- another and covering the HUD as the rest do, and is opened through SwapTo.
function LobbyController.AddScreen(screen: TScreen)
	local screens = table.clone(swap.Screens())
	table.insert(screens, screen)
	swap.Screens(screens)
end
LobbyController.SwapTo = swapTo

-- The buttons' calls, and the daily screen opening by itself with the first of them, wait at least `seconds` more: for
-- a screen that comes before it, and for what is still landing in the lobby after one.
function LobbyController.HoldCalls(seconds: number)
	local from = UiClock.Now() + seconds
	nextAt.Buttons = math.max(nextAt.Buttons, from)
	nextAt.Daily = math.max(nextAt.Daily, from)
end

-- The top bar's Daily button and the Gems counter's gem, for a prize to fly to; nil until they are made.
function LobbyController.DailyButton(): GuiObject?
	return firstRightIcon
end

function LobbyController.GemsGlyph(): GuiObject?
	return vide.untrack(state.GemsGlyph)
end

-- The notice at the top, for `seconds` (a short one's by default). The same one asked for while it is up stays, and shakes.
local function showNotice(kind: Types.TNoticeKind, text: string, seconds: number?)
	local now = UiClock.Now()
	local last = state.Notice()
	local isSame = state.NoticeAt() > state.NoticeGoneAt() and last.Kind == kind and last.Text == text
	vide.batch(function()
		if isSame then
			state.NoticeAskedAt(now)
		else
			state.Notice({ Kind = kind, Text = text })
			state.NoticeAt(now)
		end
	end)
	stir(now + TopNotice.IN_SECONDS)
	if noticeThread then task.cancel(noticeThread) end
	noticeThread = task.delay(seconds or NOTICE_SECONDS, function()
		noticeThread = nil
		local goneAt = UiClock.Now()
		state.NoticeGoneAt(goneAt)
		stir(goneAt + TopNotice.OUT_SECONDS)
	end)
end

-- A line of another controller's, under HEADS UP.
function LobbyController.ShowToast(text: string, seconds: number?)
	showNotice("Note", text, seconds)
end

-- Whether `system` (an ESystems value) is switched off live: the player is told, and what it opens stays shut.
function LobbyController.IsClosed(system: string?): boolean
	local word = if system then Hud.ClosedWord(system) else nil
	if not word then return false end
	uiSounds.Play("Back")
	showNotice("Closed", word)
	return true
end

local function isMapOpen(map: MapsCore.TMap): boolean
	return MapsCore.IsUnlockedBy(map, state.Level(), state.BossKills())
end

-- What the party being picked is, as its host makes it or a friend choosing with them sees it (Picking).
local picking = Picking.New(state, {
	Stir = function(seconds: number?)
		stir(UiClock.Now() + (seconds or Party.SETTLE_SECONDS))
	end,
	Notice = showNotice,
	Latest = function(): TPadState?
		return latest[state.CurrentPad()]
	end,
})

local function updateChoosing()
	local padState = latest[state.CurrentPad()]
	local isChoosing = padState ~= nil and padState.Phase == EPhase.Choosing
	local isHost = padState ~= nil and padState.HostId == LocalPlayer.UserId
	local isNewHost = isHost and not state.IsHost()
	if state.IsHost() ~= isHost then state.IsHost(isHost) end
	if state.IsChoosing() == isChoosing then
		picking.Follow()
		-- The party is theirs since the host left: what opened for them plays now.
		if isNewHost then picking.Refresh() end
		return
	end
	local now = UiClock.Now()
	-- It comes in once the view is down on the planet, and goes at once.
	local at = if isChoosing then now + Party.MAP_SECONDS else now
	vide.batch(function()
		if isChoosing then picking.Open(isHost, (padState :: TPadState).Mission, at - now) end
		state.IsChoosing(isChoosing)
		state.ChoosingAt(at)
	end)
	picking.Follow()
	nextAt.Party = if isChoosing then at + Party.FIRST_CALL_SECONDS else math.huge
	stir(at + Party.SETTLE_SECONDS)
	updateCover()
	picking.Send(false)
end

-- Whether this player could step on the pad right now; the server's canJoin decides it for real.
local function isOpenToMe(index: number): boolean
	if state.CurrentPad() == index then return true end
	local padState = latest[index]
	if not padState then return false end
	if padState.Phase == EPhase.Empty then return state.CurrentPad() == 0 end
	if padState.Phase ~= EPhase.Open or padState.Count >= padState.MaxPlayers then return false end

	local mission = MissionsCore.Of(padState.Mission)
	if not mission or not PartyParts.IsMissionOpen(state, mission.Id) then return false end
	if not PartyParts.IsDifficultyOpen(state, mission, padState.Difficulty) then return false end
	if padState.IsFriendsOnly and padState.HostId ~= LocalPlayer.UserId then
		return isFriendOf[padState.HostId] == true
	end

	return true
end

local function padColor(index: number): Color3
	local padState = latest[index]
	local isWaiting = padState ~= nil and padState.Phase == EPhase.Open and padState.Count < padState.MaxPlayers
	if state.CurrentPad() == index then return if isWaiting then WAITING_COLOR else CLOSED_COLOR end
	if not isOpenToMe(index) then return CLOSED_COLOR end
	return if isWaiting then WAITING_COLOR else OPEN_COLOR
end

local function tintPads()
	for index, art in arts do
		PadArt.Tint(art, padColor(index))
		-- Nobody's yet, and this player's to take.
		PadArt.Invite(art, isOpenToMe(index) and latest[index].Phase == EPhase.Empty)
	end
end

-- Off a pad, a body inside one it could take stops dead: controls off and its walk taken out of it, as the server
-- will put it on that pad in a moment.
-- Runs every frame, so the cross-module test is hoisted out of the loop.
local function stunOnPad(now: number)
	local root = selfRoot
	if state.CurrentPad() ~= 0 or not root or now < stunnedUntil then return end
	local isOnPad = PadsCore.IsOnPad
	local reach = PadsCore.STEP_REACH
	local position = root.Position
	local unanswered = pads[unansweredPad]
	if unanswered and not isOnPad(unanswered.Part, position, reach) then unansweredPad = 0 end
	for index, pad in pads do
		if index == unansweredPad then continue end
		if not isOnPad(pad.Part, position, reach) or not isOpenToMe(index) then continue end
		stunnedUntil = now + STUN_SECONDS
		stunnedPad = index
		local velocity = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(0, math.min(velocity.Y, 0), 0)
		updateControls()
		-- The server is about to put the body in its pod: the view waits for the shot of it where it stands.
		CameraController.HoldView()
		ClientNetworkLobby.StepOnPad.Fire(index)
		return
	end
end

local function fetchFriendship(hostId: number)
	if hostId == 0 or isFriendOf[hostId] ~= nil or isFriendFetching[hostId] then return end
	isFriendFetching[hostId] = true
	task.spawn(function()
		local ok, result = pcall(LocalPlayer.IsFriendsWithAsync, LocalPlayer, hostId)
		isFriendFetching[hostId] = nil
		isFriendOf[hostId] = ok and result == true
		tintPads()
	end)
end

local function refuseUpgrade()
	local now = UiClock.Now()
	state.UpgradeRefusedAt(now)
	stir(now + Classes.SETTLE_SECONDS)
	uiSounds.Play("Back")
end

-- Checked here first only to answer at once: the server checks it again. A press is never held for the last one's
-- answer or Gems: it is asked at once, priced at the level the presses before it reach, against the Gems they still owe.
local function upgradeAbility(classId: number, slot: number)
	local class = DataCore.Classes.ById[classId]
	if buyAsked or not class or not AbilitiesCore.AbilityAt(class, slot) then return end
	if not state.OwnedClasses()[classId] or Classes.IsOff(class) then
		refuseUpgrade()
		return
	end
	-- The tutorial's gift is GOOBER's to pay (the server knows it too): the only press it lets through.
	local isGift = Hud.Guide.IsGift("Level")
	local key = Classes.UpgradeKey(classId, slot)
	local levels = state.ClassLevels()[classId]
	local level = if levels then levels[slot] or 1 else 1
	local pressed = state.UpgradeAsks()
	local owed = 0
	for _, ask in pressed do
		owed += ask.Cost
		if ask.Key == key then
			level += 1
		end
	end
	local cost = AbilitiesCore.UpgradeCost(class, level)
	if not cost then return end
	if isGift then cost = 0 end
	if state.Gems() - owed < cost or not Classes.HasShards(state, class, level, pressed) then
		refuseUpgrade()
		local ability = AbilitiesCore.AbilityAt(class, slot)
		if ability then WeaponsController.CannotAfford("AbilityLevel", ability.Id) end
		return
	end

	local asks = table.clone(pressed)
	local shards = AbilitiesCore.UpgradeShards(class, level)
	table.insert(asks, { Key = key, Class = classId, Slot = slot, Cost = cost, Shards = shards })
	state.UpgradeAsks(asks)
	ClientNetworkClasses.Upgrade.Fire(classId, slot)
end

-- Checked here first only to answer at once: the server checks it again, and its answer (Classes.Equipped) puts it on.
local function equipClass(classId: number)
	if equipAsked or not DataCore.Classes.ById[classId] or state.EquippedClass() == classId then return end
	if not state.OwnedClasses()[classId] or Classes.IsOff(DataCore.Classes.ById[classId]) then
		uiSounds.Play("Back")
		return
	end

	equipAsked = classId
	ClientNetworkClasses.Equip.Fire(classId)
	-- Fetched while the answer travels, so its first cast is drawn whole.
	warmAssets.Class(classId)
end

-- A class not owned is bought with Gems (AbilitiesCore.GemsPrice; a level's prize leads to LEVEL REWARDS), checked here first only to answer at once: the server checks it
-- again, and its answer (Classes.Sync) puts it on. Not under levels still asked, whose Syncs come first.
local function getClass(classId: number)
	if state.OwnedClasses()[classId] then
		equipClass(classId)
		return
	end
	local class = DataCore.Classes.ById[classId]
	if buyAsked or not class or #state.UpgradeAsks() > 0 then return end
	if class.LevelPrize and not Classes.IsOff(class) then
		swapTo(LevelRewardsController.Open, LevelRewardsController.IsOpen, "LevelRewards")
		return
	end
	local price = if Classes.IsOff(class) then nil else AbilitiesCore.GemsPrice(class)
	if not price or state.Gems() < price then
		uiSounds.Play("Back")
		if price then WeaponsController.CannotAfford("Class", classId) end
		return
	end

	buyAsked = classId
	ClientNetworkClasses.Buy.Fire(classId)
end

-- The invite list's players, by display name: everyone in this server but this player.
local function listInvitePlayers()
	local list = {}
	local count = 0
	for _, player in invitePlayers do
		count += 1
		list[count] = player
	end
	table.sort(list, function(a, b)
		return string.lower(a.DisplayName) < string.lower(b.DisplayName)
	end)

	state.InvitePlayers(list)
end

-- The invite list's friends online elsewhere: the last read, best first, less anyone in this server, at most
-- FRIENDS_SHOWN.
local function listFriends()
	local read = friendsRead
	if not read then return end

	local list: { Types.TOnlineFriend } = {}
	local count = 0
	for _, friend in read do
		if count >= InviteTune.FRIENDS_SHOWN then break end
		if invitePlayers[friend.UserId] then continue end
		count += 1
		list[count] = friend
	end

	state.OnlineFriends(list)
end

-- Reads the friends online again in the background (Roblox yields), keeping each one's table while they stay put.
local function readFriends()
	if isReadingFriends then return end
	isReadingFriends = true
	task.spawn(function()
		local read = Friends.Read()
		isReadingFriends = false
		if not read then return end
		local kept: { [string]: Types.TOnlineFriend } = {}
		for index, friend in read do
			local key = `{friend.UserId}:{friend.Where}`
			local card = friendCards[key] or friend
			kept[key] = card
			read[index] = card
		end
		friendCards = kept
		friendsRead = read
		listFriends()
	end)
end

-- Which pad each other player stands on, from their bodies, written only as it changes.
local function lookOnPads()
	local onPad: { [number]: number } = {}
	local isOnPad = PadsCore.IsInParty
	for model, root in bodies do
		local player = Players:GetPlayerFromCharacter(model)
		if not player or player == LocalPlayer then continue end
		local position = root.Position
		for index, pad in pads do
			if not isOnPad(pad.Part, position) then continue end
			onPad[player.UserId] = index
			break
		end
	end

	local last = state.InviteOnPad()
	for userId, index in onPad do
		if last[userId] ~= index then
			state.InviteOnPad(onPad)
			return
		end
	end
	for userId in last do
		if not onPad[userId] then
			state.InviteOnPad(onPad)
			return
		end
	end
end

-- The invite list over the map or the queue, in a party this player is in that has not left.
local function setInviteOpen(isOpen: boolean)
	if state.IsInviteOpen() == isOpen then return end
	if isOpen then
		local pad = pads[state.CurrentPad()]
		if not pad or pad.Phase() == EPhase.Teleporting then return end
		listInvitePlayers()
		lookOnPads()
		nextOnPadLook = os.clock() + InviteTune.ON_PAD_SECONDS
		readFriends()
		nextFriendsRead = os.clock() + InviteTune.FRIENDS_READ_SECONDS
	end
	local now = UiClock.Now()
	vide.batch(function()
		state.IsInviteOpen(isOpen)
		state.InviteAt(now)
	end)
	stir(now + Invite.SETTLE_SECONDS)
	BlurController.SetBlurred("Invite", isOpen)
end

-- Writes what the server answered about an invite to `userId`, or takes it off with nil.
local function setInviteResult(userId: number, result: number?)
	local results = table.clone(state.InviteResults())
	results[userId] = if result then { Result = result, At = os.clock() } else nil
	state.InviteResults(results)
end

-- Writes where this player's Roblox invite to friend `userId` stands, or takes it off with nil.
local function setFriendInvite(userId: number, phase: Types.TFriendPhase?)
	local invites = table.clone(state.FriendInvites())
	invites[userId] = if phase then { Phase = phase, At = os.clock() } else nil
	state.FriendInvites(invites)
end

-- The next party's invite in line comes on, once the one before has gone.
local function showInvitation(now: number, realNow: number)
	local invitation = table.remove(invitationQueue, 1)
	if not invitation then return end
	vide.batch(function()
		state.Invitation(invitation)
		state.InvitationAt(now)
		state.InvitationAnswer("")
		state.InvitationSeconds(math.ceil(math.max(invitation.EndsAt - realNow, 0)))
	end)
	nextInvitationCall = now + InviteTune.CALL_SECONDS
	stir(now + Invitation.ARRIVE_SECONDS)
	uiSounds.Play("OpenInvite")
end

-- The invite on show goes: "Join" lifts it away, "Decline" and "Lapse" slide it back out.
local function dismissInvitation(answer: string)
	if state.InvitationGoneAt() >= state.InvitationAt() or not state.Invitation() then return end
	local now = UiClock.Now()
	vide.batch(function()
		state.InvitationAnswer(answer)
		state.InvitationGoneAt(now)
	end)
	nextInvitationCall = math.huge
	stir(now + Invitation.LEAVE_SECONDS)
end

-- Whether a party's invite to this player still means anything: its party still open with room, and this player on no
-- pad of their own.
local function isInvitationLive(invitation: Types.TInvitation, now: number): boolean
	if now >= invitation.EndsAt or state.CurrentPad() ~= 0 then return false end
	local padState = latest[invitation.Pad]
	if not padState or padState.Count >= padState.MaxPlayers then return false end
	return padState.Phase == EPhase.Open or padState.Phase == EPhase.Choosing
end

-- The list's answers that have had their time go back to INVITE: SENT for as long as the invite stands, DECLINED for as
-- long as the server holds the party off, the rest a moment.
local function expireInviteResults(now: number)
	for userId, answer in state.InviteResults() do
		local seconds = if answer.Result == EInvite.Sent
			then PadsCore.INVITE_SECONDS
			elseif answer.Result == EInvite.Declined then PadsCore.INVITE_DECLINED_SECONDS
			else InviteTune.ANSWER_SECONDS
		if now - answer.At < seconds then continue end
		setInviteResult(userId, nil)
		-- Never answered.
		if answer.Result == EInvite.Sent and state.IsInviteOpen() then uiSounds.Play("Back", -3) end
	end
end

-- Friends' cards whose invite has had its time go back to INVITE.
local function expireFriendInvites(now: number)
	for userId, invite in state.FriendInvites() do
		local seconds = if invite.Phase == "Asking"
			then InviteTune.FRIEND_ASK_SECONDS
			elseif invite.Phase == "Sent" then InviteTune.FRIEND_SENT_SECONDS
			else InviteTune.FRIEND_REFUSED_SECONDS
		if now - invite.At >= seconds then setFriendInvite(userId, nil) end
	end
end

-- The open list sees again who stands where every so often and reads the friends online again, and shuts once the
-- party is no longer open.
local function updateInviteList(now: number)
	if not state.IsInviteOpen() then return end
	local pad = pads[state.CurrentPad()]
	if not pad or pad.Phase() == EPhase.Teleporting then setInviteOpen(false) end
	if now >= nextFriendsRead then
		nextFriendsRead = now + InviteTune.FRIENDS_READ_SECONDS
		readFriends()
	end
	if now < nextOnPadLook then return end
	nextOnPadLook = now + InviteTune.ON_PAD_SECONDS
	lookOnPads()
end

-- The party's invite on show counts down, calls on JOIN and lapses; once it has gone, the next in line comes on, those
-- that lapsed while waiting dropped unseen.
local function updateInvitation(now: number, realNow: number)
	local invitation = state.Invitation()
	if invitation and state.InvitationGoneAt() < state.InvitationAt() then
		local seconds = math.ceil(math.max(invitation.EndsAt - realNow, 0))
		if seconds ~= state.InvitationSeconds() then state.InvitationSeconds(seconds) end
		if not isInvitationLive(invitation, realNow) then dismissInvitation("Lapse") end
		if now < nextInvitationCall then return end
		nextInvitationCall = now + InviteTune.CALL_SECONDS
		state.InvitationCallAt(now)
		stir(now + Invitation.CALL_SECONDS)
		return
	end

	-- None comes on under the loading screen, nor over the tutorial.
	if not LoadingGate.IsLifted or Hud.Guide.IsHeld() then return end
	if #invitationQueue == 0 or now < state.InvitationGoneAt() + Invitation.LEAVE_SECONDS then return end
	while invitationQueue[1] and not isInvitationLive(invitationQueue[1], realNow) do
		table.remove(invitationQueue, 1)
	end
	showInvitation(now, realNow)
end

local actions: Types.TLobbyActions = {
	Play = function()
		local now = UiClock.Now()
		state.PlayAt(now)
		stir(now + Hud.PLAY_SECONDS)
		ClientNetworkLobby.Play.Fire()
	end,
	-- The pad's EXIT. Over the invite list it goes back one step: the list shuts and the player stays on the pad.
	Leave = function()
		if state.IsInviteOpen() then
			setInviteOpen(false)
			return
		end
		ClientNetworkLobby.LeavePad.Fire()
	end,
	OpenInvite = function()
		setInviteOpen(true)
	end,
	CloseInvite = function()
		setInviteOpen(false)
	end,
	-- Shown as SENT at once; the server's answer stamps over it.
	InvitePlayer = function(userId: number)
		if not state.IsInviteOpen() or state.InviteResults()[userId] then return end
		setInviteResult(userId, EInvite.Sent)
		stir(UiClock.Now() + Invite.SETTLE_SECONDS)
		ClientNetworkLobby.InvitePlayer.Fire(userId)
	end,
	-- One Roblox prompt at a time: a second press while one is up would only queue behind it.
	InviteFriend = function(userId: number)
		if not state.IsInviteOpen() or state.FriendInvites()[userId] then return end
		for _, invite in state.FriendInvites() do
			if invite.Phase == "Asking" then return end
		end
		setFriendInvite(userId, "Asking")
		stir(UiClock.Now() + Invite.SETTLE_SECONDS)
		task.spawn(function()
			local isChecked, canInvite = pcall(SocialService.CanSendGameInviteAsync, SocialService, LocalPlayer, userId)
			if isChecked and canInvite then
				local options = Instance.new("ExperienceInviteOptions")
				options.InviteUser = userId
				if pcall(SocialService.PromptGameInvite, SocialService, LocalPlayer, options) then return end
			end
			-- Checked after the yield: the prompt may have been let go meanwhile.
			local invite = state.FriendInvites()[userId]
			if invite and invite.Phase == "Asking" then setFriendInvite(userId, "Refused") end
		end)
	end,
	-- JOIN shuts whatever screen is up first, so the queue the server's answer brings is the one thing on screen.
	AnswerInvitation = function(isJoining: boolean)
		local invitation = state.Invitation()
		if not invitation or state.InvitationGoneAt() >= state.InvitationAt() then return end
		dismissInvitation(if isJoining then "Join" else "Decline")
		ClientNetworkLobby.AnswerInvite.Fire(invitation.Pad, isJoining)
		if not isJoining then return end
		closeScreens()
	end,
	StartParty = picking.Create,
	PickDifficulty = picking.Difficulty,
	DifficultyShown = picking.Shown,
	BuyMission = picking.Buy,
	MissionShown = picking.MissionShown,
	PickMission = picking.Mission,
	StepMission = picking.Step,
	PickPlayers = picking.Players,
	PickFriendsOnly = picking.FriendsOnly,
	GrabMap = function(input: InputObject)
		LobbyController.OnMapGrabbed:Fire(input)
	end,
	AddTime = function()
		ClientNetworkLobby.ChangeCountdown.Fire(true)
	end,
	StartNow = function()
		ClientNetworkLobby.ChangeCountdown.Fire(false)
	end,
	InviteFriends = function()
		task.spawn(function()
			local ok, canInvite = pcall(SocialService.CanSendGameInviteAsync, SocialService, LocalPlayer)
			if ok and canInvite then SocialService:PromptGameInvite(LocalPlayer) end
		end)
	end,
	OpenClasses = function()
		setClassesOpen(true)
	end,
	OpenWeapons = function()
		WeaponsController.Open(Hud.Guide.FirstGun())
	end,
	OpenOrders = function()
		OrdersController.Open()
	end,
	OpenLevels = function()
		swapTo(LevelRewardsController.Open, LevelRewardsController.IsOpen, "LevelRewards")
	end,
	OpenIndex = function()
		IndexController.Open()
	end,
	OpenLab = function()
		if LobbyController.IsClosed("MutationLab") then return end
		MutationController.Visit()
	end,
	-- Over the shop it glides to `section`; over any other screen it takes that screen's place.
	OpenShop = function(section: string?)
		if ShopController.IsOpen() then
			ShopController.Open(section :: any)
			return
		end
		swapTo(function()
			ShopController.Open(section :: any)
		end, ShopController.IsOpen)
	end,
	MarkGemsGlyph = function(glyph: GuiObject)
		state.GemsGlyph(glyph)
		DailyRewardsController.SetGemsTarget(glyph)
		SpinsController.SetGemsTarget(glyph)
		OrdersController.SetGemsTarget(glyph)
		LevelRewardsController.SetGemsTarget(glyph)
		CodesController.SetGemsTarget(glyph)
		FreeRewardsController.SetGemsTarget(glyph)
		ShopController.SetGemsTarget(glyph)
		WeaponsController.SetGemsTarget(glyph)
		AfkController.SetGemsTarget(glyph)
		IndexController.SetGemsTarget(glyph)
	end,
	MarkXpBar = function(bar: GuiObject)
		SpinsController.SetXpTarget(bar)
		CodesController.SetXpTarget(bar)
		AfkController.SetXpTarget(bar)
		OrdersController.SetXpTarget(bar)
		IndexController.SetXpTarget(bar)
	end,
	CloseClasses = function()
		if EquipmentController.Back() then return end
		setClassesOpen(false)
	end,
	PickClassesPage = function(page: Types.TClassesPage)
		if not state.IsClassesOpen() or state.ClassesPage() == page then return end
		if not EquipmentController.CanTurn(page) then return end
		local now = UiClock.Now()
		local isClassesCrossed = page == "Classes" or state.ClassesPage() == "Classes"
		vide.batch(function()
			state.ClassesPageFrom(state.ClassesPage())
			state.ClassesPage(page)
			state.ClassesTabAt(now)
			if isClassesCrossed then state.ClassesPageAt(now) end
		end)
		EquipmentController.ShowFor(page, true, false)
		stir(now + Classes.SETTLE_SECONDS)
	end,
	-- A class from the list onto the stage: its abilities deal in from the first, the help shut.
	PickClass = function(classId: number)
		if not DataCore.Classes.ById[classId] or state.ShownClass() == classId then return end
		local now = UiClock.Now()
		vide.batch(function()
			state.ShownClass(classId)
			state.ClassPickedAt(now)
			state.ShownAbility(1)
			state.IsAbilityHelpOpen(false)
		end)
		stir(now + Classes.SETTLE_SECONDS)
	end,
	PickAbility = function(index: number)
		local now = UiClock.Now()
		vide.batch(function()
			state.ShownAbility(index)
			state.AbilityPickedAt(now)
		end)
		stir(now + Classes.SETTLE_SECONDS)
	end,
	UpgradeAbility = upgradeAbility,
	EquipClass = equipClass,
	GetClass = getClass,
	Stir = function(seconds: number)
		stir(UiClock.Now() + seconds)
	end,
}
Hud.Guide.Guard(actions :: any, { "Stir", "MarkGemsGlyph", "MarkXpBar", "CloseInvite" })
-- Nor does a class answer while GOOBER teaches equipment over the classes screen.
do
	local presses: { [string]: any } = actions :: any
	for _, name in { "PickClass", "PickAbility", "UpgradeAbility", "EquipClass", "GetClass" } do
		local press = presses[name]
		presses[name] = function(...)
			if not EquipmentController.IsTeaching() then press(...) end
		end
	end
end

-- Keeps the HUD's clock running for a gesture another controller starts on it (the tutorial showing a slab).
LobbyController.Stir = actions.Stir

-- Puts ability `slot` of class `classId` on the classes screen as it opens, whichever was left up.
function LobbyController.ShowAbility(classId: number, slot: number)
	vide.batch(function()
		state.ShownClass(classId)
		state.ShownAbility(slot)
	end)
end

-- Opens the classes screen on COSMETICS, the locker on EMOTES with emote `id` played (EmoteToastController's TRY IT).
function LobbyController.ShowEmote(id: number)
	if state.IsClassesOpen() then return end
	EquipmentController.ShowEmote(id)
	setClassesOpen(true, "Cosmetics")
end

-- For the benchmark: the classes screen on EQUIPMENT, GOOBER coming in to teach (EquipmentController.BenchGuide).
function LobbyController.BenchEquipmentGuide()
	setClassesOpen(true, "Equipment")
	EquipmentController.BenchGuide()
end

function LobbyController.CloseClasses()
	setClassesOpen(false)
end

-- The top row's room right of the screen's middle, up to our first icon there: written only as it changes, since the
-- icon moves under the hand.
local function updateTopbarRoomRight()
	local viewport = Workspace.CurrentCamera.ViewportSize
	local rightEdge = if firstRightIcon then firstRightIcon.AbsolutePosition.X else GuiService.TopbarInset.Max.X
	local room = (rightEdge - viewport.X / 2) / state.Scale()
	if state.TopbarRoomRight() ~= room then state.TopbarRoomRight(room) end
end

-- Written only as it changes. Both edges are in screen px: each gui's own px start at its inset, so its origin is
-- added. Every gui on the screen's right is laid on DeviceSafeInsets, as the lobby's is.
local function updateRightMargin()
	local edge = topbarRightEdge
	local margin = if edge and lobbyRightEdge > 0
		then math.max((lobbyRightEdge - edge) / math.max(state.PageScale(), 0.01), 0)
		else nil
	if state.RightMargin() ~= margin then state.RightMargin(margin) end
end

-- The box is read, not the button, which shrinks while the icons step aside. Measured off TopbarPlus's Holders, which
-- stands at its gui's left, so the gui's origin is counted once however AbsolutePosition counts it.
local function updateTopbarRightEdge()
	local icon = lastRightIcon
	if not icon or icon.AbsoluteSize.X <= 0 then return end
	local gui = icon:FindFirstAncestorWhichIsA("ScreenGui")
	local holders = icon:FindFirstAncestor("Holders") :: GuiObject?
	if not gui or not holders then return end
	local inGui = icon.AbsolutePosition.X + icon.AbsoluteSize.X - holders.AbsolutePosition.X
	topbarRightEdge = gui.AbsolutePosition.X + inGui - Topbar.INSET
	updateRightMargin()
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	local inset = GuiService:GetGuiInset().Y
	local scale = Hud.ScaleFor(viewport.Y)
	vide.batch(function()
		state.TopInset(inset)
		state.Scale(scale)
		local pageScale = math.max(math.min(viewport.Y / Theme.DESIGN_HEIGHT, viewport.X / DESIGN_WIDTH), 0.01)
		state.PageScale(pageScale)
		state.PageTop((viewport.Y - Theme.DESIGN_HEIGHT * pageScale) / 2)
		state.TopbarRoom((viewport.X / 2 - math.max(GuiService.TopbarInset.Min.X, swap.TopbarLeft)) / scale)
	end)
	updateTopbarRoomRight()
	updateTopbarRightEdge()
	updateRightMargin()
end

-- The top bar's left as far as a button of ours there reaches, in screen px: the level plate stops short of it.
function LobbyController.SetTopbarLeft(right: number)
	if swap.TopbarLeft == right then return end
	swap.TopbarLeft = right
	updateScale()
end

-- Every place of an open party, taken or not, as Shot.Taken's bits: the server hands out the lowest spots first, so a
-- party of n stands on the first n.
local function placesOf(pad: Types.TPadView): number
	if pad.Phase() ~= EPhase.Open then return 0 end
	return bit32.lshift(1, math.min(pad.MaxPlayers(), #PadsCore.PODS)) - 1
end

-- On a pad the camera holds a shot of the party (Shot), framed again as bodies are put on their spots or leave them.
-- An open party's free places are framed too, where their bodies stand (Ghosts). Each arrival lights the pad and, once
-- the shot is up, pushes the camera in a little. Put on the pad from across the place (PLAY, an invite), the view cuts
-- there in the dark.
local function frameShot()
	local index = state.CurrentPad()
	local pad = pads[index]
	if not pad then
		if not isShotHeld then return end
		isShotHeld = false
		shotTaken = 0
		shotFramed = 0
		CameraController.ReleaseShot()
		return
	end

	local taken = Shot.Taken(padSpots[index], bodies)
	local framed = bit32.bor(taken, placesOf(pad))
	local viewport = Workspace.CurrentCamera.ViewportSize
	local aspect = viewport.X / math.max(viewport.Y, 1)
	if isShotHeld and taken == shotTaken and framed == shotFramed and aspect == shotAspect then return end

	if bit32.band(taken, bit32.bnot(shotTaken)) ~= 0 then
		local art = arts[index]
		if art then PadArt.Flash(art) end
		if shotTaken ~= 0 then CameraController.NudgeShot(ARRIVAL_NUDGE) end
	end

	local eye, look = Shot.Frame(pad.Part, framed, aspect)
	if not isShotHeld and (eye - Workspace.CurrentCamera.CFrame.Position).Magnitude > Shot.GLIDE_STUDS then
		CameraController.HoldView()
		viewDark.Cut(function()
			local atEye, atLook = LobbyController.PadShot()
			if not atEye or not atLook then return end
			CameraController.HoldShot(atEye, atLook, Shot.FOV)
			CameraController.CutToShot(0)
		end)
	else
		CameraController.HoldShot(eye, look, Shot.FOV)
	end
	isShotHeld = true
	shotTaken = taken
	shotFramed = framed
	shotAspect = aspect
end

-- The shot this player's pad is framed in now (eye, look, field of view): where the view comes back to from the mission
-- map. nil off a pad.
function LobbyController.PadShot(): (Vector3?, Vector3?, number?)
	local index = state.CurrentPad()
	local pad = pads[index]
	if not pad then return nil, nil, nil end
	local viewport = Workspace.CurrentCamera.ViewportSize
	local framed = bit32.bor(Shot.Taken(padSpots[index], bodies), placesOf(pad))
	local eye, look = Shot.Frame(pad.Part, framed, viewport.X / math.max(viewport.Y, 1))
	return eye, look, Shot.FOV
end

-- The open place's body along `ray`, the nearest if several.
local function ghostAlong(ray: Ray): Ghosts.TGhost?
	local nearest, nearestDistance = nil, math.huge
	for _, ghost in ghosts do
		local distance = Ghosts.Hit(ghost, ray)
		if distance and distance < nearestDistance then
			nearest, nearestDistance = ghost, distance
		end
	end

	return nearest
end

-- Whether a button of any screen is under the screen point (inset-excluded, as AbsolutePosition): it takes the press,
-- so the body behind it does not light.
local function isButtonAt(point: Vector2): boolean
	for _, object in LocalPlayer.PlayerGui:GetGuiObjectsAtPosition(point.X, point.Y) do
		if object:IsA("GuiButton") and object.Interactable then return true end
	end

	return false
end

-- The body under the mouse, while the invite list is not over them.
local function hoverGhost(): Ghosts.TGhost?
	if ghostPad == 0 or state.IsInviteOpen() or not UserInputService.MouseEnabled then return nil end
	local mouse = UserInputService:GetMouseLocation()
	local ghost = ghostAlong(Workspace.CurrentCamera:ViewportPointToRay(mouse.X, mouse.Y))
	if not ghost or isButtonAt(mouse - GuiService:GetGuiInset()) then return nil end
	return ghost
end

-- A body pressed: it sinks and punches as the invite list rises over it.
local function pressGhost(ghost: Ghosts.TGhost)
	Ghosts.Press(ghost, UiClock.Now())
	SoundsCore.PlayClick()
	setInviteOpen(true)
end

-- The open places' bodies on this player's pad: built as they step on, offered while the party is open and the spot
-- free, lifted off as a player lands on one, and destroyed once they have gone after the player left the pad.
local function updateGhosts(now: number)
	local dt = math.min(now - ghostsAt, 0.1)
	ghostsAt = now
	local index = state.CurrentPad()
	local pad = pads[index]
	if index ~= ghostPad then
		local isGone = true
		for _, ghost in ghosts do
			Ghosts.Open(ghost, false, false, now)
			if not ghost.IsGone then isGone = false end
		end
		local folder, layer = ghostFolder, ghostLayer
		if isGone and folder and layer then
			for _, ghost in ghosts do
				ghost.Model:Destroy()
				ghost.Button:Destroy()
			end
			table.clear(ghosts)
			hoveredGhost = nil
			ghostPad = index
			if pad then
				for spot in PadsCore.PODS do
					local ghost = Ghosts.Build(pad.Part, spot, folder, layer)
					ghost.Button.Activated:Connect(function()
						if ghost.IsOpen then pressGhost(ghost) end
					end)
					ghosts[spot] = ghost
				end
			end
			-- Off while it holds no body's button (written only here, where the bodies change).
			layer.Enabled = next(ghosts) ~= nil
		end
	end

	if pad and index == ghostPad then
		local free = bit32.band(placesOf(pad), bit32.bnot(shotTaken))
		for spot, ghost in ghosts do
			local bit = bit32.lshift(1, spot - 1)
			Ghosts.Open(ghost, bit32.btest(free, bit), bit32.btest(shotTaken, bit), now)
		end
	end

	local hovered = hoverGhost()
	if hovered ~= hoveredGhost then
		hoveredGhost = hovered
		if hovered then SoundsCore.PlayHover() end
	end
	-- On a pad a body lights while the selection is on its button, as under the pointer.
	local selected = GuiService.SelectedObject
	local isPad = GamepadController.IsGamepad()
	local camera = Workspace.CurrentCamera
	local isLost = false
	for _, ghost in ghosts do
		Ghosts.Place(ghost, camera, isPad)
		Ghosts.Step(ghost, now, dt, ghost == hovered or selected == ghost.Button)
		if selected == ghost.Button and not ghost.Button.Visible then isLost = true end
	end
	-- A player landed on the body the selection was on: it goes to the next open one, or to EXIT.
	if isLost then
		GamepadController.SetFocus(function(): GuiObject?
			return GamepadController.FirstIn("PartyGhosts", { "Ghost*" })()
				or GamepadController.FirstIn("PadExit", { "Exit" })()
		end)
	end
end

-- Whether any button calls for what waits behind it: the daily screen, the index, the orders, an upgrade.
local function isAnythingWaiting(): boolean
	return state.IsDailyWaiting()
		or state.IndexCount() > 0
		or state.OrdersReady() > 0
		or state.LevelsReady() > 0
		or state.CanUpgradeWeapons()
		or state.CanUpgradeClasses()
		or state.HasNewCosmetic()
		or state.HasNewPiece()
end

local function update()
	local now = UiClock.Now()
	local realNow = os.clock()
	local open = swap.Open
	if open and now >= swap.At then
		swap.Open = nil
		open()
		-- The swap no longer holds the cover: if `open` opened nothing, the HUD comes back now.
		updateCover()
	end
	-- Built from the moment it is known to be waiting, the loading screen still up: a few milliseconds a frame, begun with
	-- the lobby in view it opened seconds late (the user, 2026-12-29). Not for whoever is on the way to the tutorial.
	local isDailyOwed = state.IsDailyReady() and not hasOpenedDaily and not LoadingGate.IsHeld
	local isDailyBuilt = isDailyOwed and DailyController.Prepare()
	if now >= math.min(nextAt.Daily, nextAt.Buttons) and not state.IsCovered() and isAnythingWaiting() then
		-- Not over a receipt either: one granted on joining comes on as the loading screen lifts.
		local isOpening = isDailyOwed
			and state.CurrentPad() == 0
			and not SettingsController.IsOpen()
			and not CodesController.IsOpen()
			and not ShopController.HasReceipt()
			and not Hud.Guide.IsTalking()
		-- The buttons' calls come with it, or on their own with nothing to open.
		if now >= (if isOpening then nextAt.Daily else nextAt.Buttons) and (isDailyBuilt or not isOpening) then
			if isOpening then
				hasOpenedDaily = true
				DailyController.Open()
			end
			nextAt.Buttons = now + DAILY_CALL_SECONDS
			state.CallAt(now)
			stir(now + math.max(DAILY_CALL_SHEEN, Hud.NOTICE_CALL_SECONDS))
		end
	end
	-- The surprise gift's toast waits while the loading screen, a screen, the guide or a party's invite is up, and is lost
	-- if one comes over it.
	local isInvited = state.Invitation() ~= nil and state.InvitationGoneAt() < state.InvitationAt()
	InviteGiftController.SetBlocked(not LoadingGate.IsLifted or isScreenUp() or isInvited or Hud.Guide.IsHeld())
	InviteGiftController.SetRightMargin(state.RightMargin())
	if now >= nextAt.Party then
		nextAt.Party = now + Party.CALL_SECONDS
		state.PartyCallAt(now)
		stir(now + Party.SHEEN_SECONDS)
	end
	if now >= nextAt.GemGlint then
		nextAt.GemGlint = now + GEM_GLINT_SECONDS
		if not state.IsBare() then state.GemGlintAt(now) end
	end
	if now >= nextAt.Play then
		nextAt.Play = now + PLAY_CALL_SECONDS
		if not state.IsCovered() then
			state.PlayCallAt(now)
			stir(now + Hud.PLAY_CALL_SHEEN)
		end
	end
	for index, pad in pads do
		local ending = endsAt[index]
		local seconds = if ending then math.ceil(math.max(ending - realNow, 0)) else -1
		if pad.Seconds() ~= seconds then pad.Seconds(seconds) end
	end
	if UiClock.HasStepped() then
		PadArt.Step(arts, now)
		Board.Step(now)
	end
	stunOnPad(realNow)
	frameShot()
	updateGhosts(now)
	expireInviteResults(realNow)
	expireFriendInvites(realNow)
	updateInviteList(realNow)
	updateInvitation(now, realNow)
	-- A stun the server never answered lets go.
	if stunnedUntil > -math.huge and realNow >= stunnedUntil then
		stunnedUntil = -math.huge
		unansweredPad = stunnedPad
		updateControls()
		CameraController.ReleaseShot()
	end
end

-- The level the maps and missions open on, as the profile has it.
local function syncLevel()
	if state.Level() == ProfileController.Level then return end
	state.Level(ProfileController.Level)
	tintPads()
end

local function applyPad(index: number)
	local pad = pads[index]
	local padState = latest[index]
	if not pad or not padState then return end
	pad.Phase(padState.Phase)
	pad.Count(padState.Count)
	pad.MaxPlayers(padState.MaxPlayers)
	pad.Mission(padState.Mission)
	pad.Difficulty(padState.Difficulty)
	pad.IsFriendsOnly(padState.IsFriendsOnly)
	pad.HostId(padState.HostId)
	pad.Total(padState.Total)
	pad.IsTimeAdded(padState.IsTimeAdded)
end

ServerNetworkLobby.PadState.On(
	function(
		index: number,
		phase: number,
		count: number,
		maxPlayers: number,
		mission: number,
		difficulty: number,
		isFriendsOnly: boolean,
		hostId: number,
		seconds: number,
		total: number,
		isTimeAdded: boolean
	)
		latest[index] = {
			Phase = phase,
			Count = count,
			MaxPlayers = maxPlayers,
			Mission = mission,
			Difficulty = difficulty,
			IsFriendsOnly = isFriendsOnly,
			HostId = hostId,
			Total = total,
			IsTimeAdded = isTimeAdded,
		}
		endsAt[index] = if seconds >= 0 then os.clock() + seconds else nil
		if isFriendsOnly then fetchFriendship(hostId) end
		vide.batch(function()
			applyPad(index)
			update()
			updateChoosing()
		end)
		tintPads()
	end
)

-- Whether the top bar's Daily, Codes and Settings are up: they step aside while the Gems counter is docked on the classes or
-- weapons page, and for the Spider Queen's shop, whose header reaches both ends of the screen. Roblox draws them at a fixed size in px while the page scales, so on a smaller screen they would sit on
-- the counter, and moving the counter would take it off the panel and the tabs it lines up with. Reads a vide source.
function LobbyController.IsTopbarShown(): boolean
	return not state.IsGemsDocked()
		and state.CurrentPad() == 0
		and not BlackMarketController.IsOpen()
		and not BlackMarketController.IsVisiting()
		and not Hud.Guide.IsHeld()
end

-- Early: the pad told of before the pads' views exist (a friend's invite, as they join): every screen of a party reads
-- its view. In one local with Join, the main chunk being at its 200.
local padJoining = { Early = nil :: number? }

-- Batched: vide runs effects as each source is set, so CurrentPad alone would open the queue screen (EXIT live)
-- for the moment before IsChoosing follows.
function padJoining.Join(index: number)
	stunnedUntil = -math.huge
	vide.batch(function()
		state.CurrentPad(index)
		if index == 0 then state.Members({}) end
		updateCover()
		updateControls()
		updateChoosing()
	end)
	tintPads()
end

ServerNetworkLobby.PadJoined.On(function(index: number)
	padJoining.Early = if index ~= 0 and not pads[index] then index else nil
	if not padJoining.Early then padJoining.Join(index) end
end)

-- Who sat down and who voted is told by what changed, so each is shown as it happens.
ServerNetworkLobby.PadMembers.On(function(members: { { UserId: number, Vote: number } })
	local now = UiClock.Now()
	local before = state.Members()
	local isFirst = #before == 0
	local after: { Types.TPartyMember } = table.create(#members)
	local hasNews, hasJoined = false, false
	for index, member in members do
		local old: Types.TPartyMember? = nil
		for _, each in before do
			if each.UserId == member.UserId then old = each end
		end
		if old and old.Vote == member.Vote then
			after[index] = old
			continue
		end
		hasNews = hasNews or not isFirst
		hasJoined = hasJoined or (not isFirst and old == nil)
		after[index] = {
			UserId = member.UserId,
			Vote = member.Vote,
			VoteFrom = if old then old.Vote else 0,
			JoinedAt = if old then old.JoinedAt elseif isFirst then -math.huge else now,
			VotedAt = if member.Vote == 0 then -math.huge else now,
		}
	end
	state.Members(after)
	stir(now + Party.SETTLE_SECONDS)
	if not hasNews or not state.IsChoosing() then return end
	if hasJoined then
		uiSounds.Play("Deal", 1)
	else
		uiSounds.Count(0)
	end
end)

ServerNetworkLobby.PadFriends.On(function(count: number)
	state.PadFriends(count)
end)

ServerNetworkLobby.PadRefused.On(function(index: number, reason: number)
	-- Only PLAY is refused this way: it shakes its head.
	if reason == ERefusal.NoFreePad then
		local now = UiClock.Now()
		state.PlayRefusedAt(now)
		stir(now + Hud.PLAY_SECONDS)
		uiSounds.Play("Back")
		showNotice("PadsFull", Translate.Mark("Try again in a moment."))
		return
	end

	local pad = pads[index]
	local mission = if pad then MissionsCore.Of(pad.Mission()) else nil
	local map = if mission then MissionsCore.MapOf(mission) else nil
	if reason == ERefusal.Locked and mission and not PartyParts.IsMissionOpen(state, mission.Id) then
		showNotice("Locked", PartyParts.LockSentence(state, mission))
	elseif reason == ERefusal.Locked and map and not isMapOpen(map) then
		showNotice("Locked", MapsCore.RequirementText(map, Translate.T))
	elseif reason == ERefusal.Locked and pad and mission then
		local bests = state.DifficultyBests()[mission.Name]
		showNotice("Locked", MapsCore.DifficultyRequirementText(pad.Difficulty(), bests, Translate.T))
	elseif reason == ERefusal.FriendsOnly then
		showNotice("FriendsOnly", Translate.Mark("Only the host's friends can join this party."))
	elseif reason == ERefusal.Busy then
		showNotice("Note", Translate.Mark("Someone is setting up this party."))
	elseif reason == ERefusal.Idle then
		showNotice("TimeUp", Translate.Mark("The pad is free again."))
	elseif reason == ERefusal.Expired then
		showNotice("TimeUp", Translate.Mark("That invite has run out."))
	end
end)

-- Puts a party's invite in line: shown at once if nothing else is. The same party asking again only renews the one it
-- already has, wherever it is in line.
local function queueInvitation(invitation: Types.TInvitation)
	local current = state.Invitation()
	if current and current.Pad == invitation.Pad and state.InvitationGoneAt() < state.InvitationAt() then
		state.Invitation(invitation)
		return
	end

	for position, waiting in invitationQueue do
		if waiting.Pad ~= invitation.Pad then continue end
		table.remove(invitationQueue, position)
		break
	end
	if #invitationQueue >= InviteTune.QUEUE then table.remove(invitationQueue, 1) end
	table.insert(invitationQueue, invitation)
end

ServerNetworkLobby.Invited.On(function(index: number, userId: number, seconds: number)
	local inviter = Players:GetPlayerByUserId(userId)
	if not inviter or not pads[index] then return end
	local invitation: Types.TInvitation =
		{ Pad = index, UserId = userId, DisplayName = inviter.DisplayName, EndsAt = os.clock() + seconds }
	-- Their face falls onto the card: fetched first, or its frame falls empty and the face pops in after.
	task.spawn(function()
		ToastParts.FetchFace(userId, InviteTune.FACE_WAIT)
		queueInvitation(invitation)
	end)
end)

-- What came of an invite this player sent: its card stamps the answer. Joining sounds here; the rest sound as they
-- matter (turned down), or not at all (what the card already showed).
ServerNetworkLobby.InviteAnswered.On(function(userId: number, result: number)
	local last = state.InviteResults()[userId]
	if last and last.Result == result then return end
	setInviteResult(userId, result)
	stir(UiClock.Now() + Invite.SETTLE_SECONDS)
	if result == EInvite.Joined then
		uiSounds.Play("Stamp")
	elseif result ~= EInvite.Sent then
		uiSounds.Play("Back")
	end
end)

-- Every Upgrade and Buy is answered with one, a refused one too, in the order they were asked.
ServerNetworkClasses.Sync.On(function(classes: { { Class: number, Levels: { number }, Owned: boolean } })
	local byClass, owned = {}, {}
	for _, entry in classes do
		byClass[entry.Class] = entry.Levels
		owned[entry.Class] = entry.Owned or nil
	end
	state.OwnedClasses(owned)

	-- A purchase's answer: a class bought is put on at once, as a gun bought is equipped.
	local bought = buyAsked
	if bought then
		buyAsked = nil
		state.ClassLevels(byClass)
		if owned[bought] then
			uiSounds.Unlock()
			equipClass(bought)
		else
			uiSounds.Play("Back")
		end
		return
	end

	-- Only an answer flies Gems: the Sync on joining, or one nobody asked for, sets the levels as they are.
	local asks = state.UpgradeAsks()
	local ask = asks[1]
	if not ask then
		state.ClassLevels(byClass)
		return
	end

	-- Each level that rose flies its Gems into its star, on its own stamp: its star lights as they land.
	local before = state.ClassLevels()
	local now = UiClock.Now()
	local flights = state.UpgradeFlights()
	local rose = 0
	for classId, levels in byClass do
		-- One not owned shows the levels it would start at, which rise with the others' and were not paid for.
		if not owned[classId] then continue end
		local old = before[classId]
		for slot, level in levels do
			local from = if old then old[slot] or 1 else 1
			if level <= from then continue end
			if rose == 0 then flights = table.clone(flights) end
			local key = Classes.UpgradeKey(classId, slot)
			local count
			flights[key], count = LevelStars.SetOff(flights[key], from, level, now, rose)
			rose += count
		end
	end

	local oldLevels = before[ask.Class]
	local newLevels = byClass[ask.Class]
	local isGranted = newLevels ~= nil
		and (newLevels[ask.Slot] or 1) > (if oldLevels then oldLevels[ask.Slot] or 1 else 1)
	local rest = table.clone(asks)
	table.remove(rest, 1)
	vide.batch(function()
		state.ClassLevels(byClass)
		state.UpgradeAsks(rest)
		state.UpgradeFlights(flights)
	end)
	if rose > 0 then stir(now + LevelStars.STAGGER_SECONDS * rose + Classes.FLIGHT_SECONDS + Classes.SETTLE_SECONDS) end
	if not isGranted then refuseUpgrade() end
end)

-- The class worn: on joining and from the console as it is, or the answer to an Equip, stamped and sounded in the
-- class's rarity when it is the one asked for.
ServerNetworkClasses.Equipped.On(function(pickedId: number)
	state.PickedClass(pickedId)
	-- Switched off live, it is not the one worn (the server plays the default meanwhile, as here).
	local classId = AbilitiesCore.PlayedClass(pickedId).Id
	local asked = equipAsked
	equipAsked = nil
	if not asked then
		state.EquippedClass(classId)
		return
	end

	local class = DataCore.Classes.ById[classId]
	if classId ~= asked or not class then
		state.EquippedClass(classId)
		uiSounds.Play("Back")
		return
	end

	local now = UiClock.Now()
	vide.batch(function()
		state.EquippedClass(classId)
		state.ClassEquippedAt(now)
	end)
	stir(now + Classes.SETTLE_SECONDS)
	-- A whole body put on: one material for every class.
	uiSounds.Equip("Leather")
end)

type TMissionRecord = {
	DifficultyBests: { number },
	Shown: number,
	IsDone: boolean,
	IsBought: boolean,
	IsShown: boolean,
}
ServerNetworkLobby.MapRecords.On(function(records: { BossKills: { number }, Missions: { TMissionRecord } })
	local bossKills, difficultyBests, difficultyShown = {}, {}, {}
	local done, bought, seen = {}, {}, {}
	for index, map in MapsCore.LIST do
		bossKills[map.Name] = records.BossKills[index] or 0
	end
	for index, mission in MissionsCore.LIST do
		local record = records.Missions[index]
		difficultyBests[mission.Name] = if record then record.DifficultyBests else {}
		difficultyShown[mission.Name] = if record then record.Shown else 1
		if not record then continue end
		done[mission.Name], bought[mission.Name], seen[mission.Name] = record.IsDone, record.IsBought, record.IsShown
	end

	vide.batch(function()
		state.BossKills(bossKills)
		state.DifficultyBests(difficultyBests)
		state.DifficultyShown(difficultyShown)
		state.MissionsDone(done)
		state.MissionsBought(bought)
		state.MissionsShown(seen)
	end)
	-- One bought with the map up unlocks there and then.
	picking.Refresh()
	tintPads()
end)

-- What is turned off live has changed (SwitchNoticeController: this main chunk has no local left to hear it): the class
-- worn, what the host had picked on the mission map, and which pads are open.
function LobbyController.FollowSwitches()
	vide.batch(function()
		state.EquippedClass(AbilitiesCore.PlayedClass(state.PickedClass()).Id)
		state.PickDifficulty(MapsCore.DifficultyOn(state.PickDifficulty()))
	end)
	if not PartyParts.IsMissionOpen(state, state.PickMission()) and state.IsHost() then
		actions.PickMission(MissionsCore.FirstFor(PartyParts.Standing(state)).Id)
	end
	tintPads()
end

-- The class picked while it is switched off live, nil when it is the one worn.
function LobbyController.PickedOff(): { Id: number, Name: string }?
	local picked = AbilitiesCore.ClassOf(state.PickedClass())
	return if AbilitiesCore.PlayedClass(picked.Id) ~= picked then picked else nil
end

-- Puts mission `id` on the map's page: where the globe came to rest by hand (MissionMapController).
function LobbyController.PickMission(id: number)
	actions.PickMission(id)
end

-- The party's buttons, for the benchmark (Client/Bench): what a press on each does.
LobbyController.StepMission = actions.StepMission
LobbyController.StartParty = actions.StartParty
LobbyController.StartNow = actions.StartNow
LobbyController.OpenInvite = actions.OpenInvite
LobbyController.CloseInvite = actions.CloseInvite
-- The HUD's two slabs the tutorial's lobby part has pressed, as a press on each is (held to what it allows).
LobbyController.OpenWeapons = actions.OpenWeapons
LobbyController.OpenClasses = actions.OpenClasses
LobbyController.Leave = actions.Leave

LobbyController.OnSelfCharacterAdded = function(character)
	selfRoot = character.HumanoidRootPart
	bodyWalk.SetBody(character.Humanoid)
	-- A new body while held (a respawn on the pad) is held still too.
	if isMovementSunk then bodyWalk.Hold(true) end
end

LobbyController.OnSelfCharacterRemoving = function()
	selfRoot = nil
	bodyWalk.SetBody(nil)
end

LobbyController.OnCharacterAdded = function(character: TCharacter.TCharacter)
	bodies[character] = character.HumanoidRootPart
end :: TCharacterEvents.OnCharacterAdded

LobbyController.OnCharacterRemoving = function(character: TCharacter.TCharacter)
	bodies[character] = nil
end :: TCharacterEvents.OnCharacterRemoving

LobbyController.OnPlayerConnected = function(player: Player)
	if player == LocalPlayer then return end
	invitePlayers[player.UserId] = {
		UserId = player.UserId,
		Name = player.Name,
		DisplayName = player.DisplayName,
	}
	listInvitePlayers()
	listFriends()
end :: TPlayerEvents.OnPlayerConnected

LobbyController.OnPlayerDisconnected = function(player: Player)
	if not invitePlayers[player.UserId] then return end
	invitePlayers[player.UserId] = nil
	listInvitePlayers()
	listFriends()
	setInviteResult(player.UserId, nil)
end :: TPlayerEvents.OnPlayerDisconnected

LobbyController.OnStart = function()
	CameraController.UseRobloxMouse()
	-- A locked class's own look pressed in the locker, the class having no bundle to show: the class, on CLASSES.
	EquipmentController.ShowClass = function(classId: number)
		actions.PickClassesPage("Classes")
		actions.PickClass(classId)
	end
	-- The class on show is the player's own until the screen is first opened, so what it opens on is built ahead of it
	-- (Classes' page, Kept.Later) rather than in the frame it opens.
	vide.root(function()
		vide.effect(function()
			local own = state.EquippedClass()
			vide.untrack(function()
				if state.ClassesToggledAt() == -math.huge then state.ShownClass(own) end
			end)
		end)
	end)
	-- A friend's invite asked from the list goes to SENT as Roblox's prompt shuts (it never says whether one went).
	SocialService.GameInvitePromptClosed:Connect(function(player: Player)
		if player ~= LocalPlayer then return end
		for userId, invite in state.FriendInvites() do
			if invite.Phase == "Asking" then setFriendInvite(userId, "Sent") end
		end
	end)
	SettingsController.SetTopReach(panelTop.Reach)
	DebugInfoController.SetClear(Hud.RAIL_CLEAR)

	for index, part in PadsCore.GetPads() do
		pads[index] = {
			Index = index,
			Part = part,
			Phase = source(EPhase.Empty),
			Count = source(0),
			Bots = source(0),
			MaxPlayers = source(PadsCore.DEFAULT_PLAYERS),
			Mission = source(MissionsCore.LIST[1].Id),
			Difficulty = source(1),
			IsFriendsOnly = source(false),
			HostId = source(0),
			Seconds = source(-1),
			Total = source(0),
			IsTimeAdded = source(false),
		}
		applyPad(index)
	end

	-- Local only: each player sees his own colours, and the server's Workspace stays the pads alone.
	local artFolder = Instance.new("Folder")
	artFolder.Name = "PadArt"
	artFolder.Parent = Workspace
	for index, pad in pads do
		arts[index] = PadArt.Build(pad.Part, artFolder)
		padSpots[index] = Shot.SpotsOf(pad.Part)
	end
	local folder = Instance.new("Folder")
	folder.Name = "PartyGhosts"
	folder.Parent = Workspace
	ghostFolder = folder
	-- In viewport px, as the camera projects the bodies.
	local layer = Instance.new("ScreenGui")
	layer.Name = "PartyGhosts"
	layer.ResetOnSpawn = false
	layer.IgnoreGuiInset = true
	layer.ScreenInsets = Enum.ScreenInsets.None
	layer.DisplayOrder = 4
	-- On only while there are bodies in it (updateGhosts).
	layer.Enabled = false
	layer.Parent = LocalPlayer:WaitForChild("PlayerGui")
	ghostLayer = layer

	updateScale()
	Theme.OnScreenChanged(updateScale)
	-- The AFK world's panel hangs under the HUD's top row and comes and goes with it (nothing in the lobby).
	AfkController.Mount({
		IsCovered = LobbyController.IsCovered,
		Away = LobbyController.Away,
		Landing = LobbyController.Landing,
		TopRowBottom = Hud.TOP_ROW_BOTTOM,
	})

	update()
	updateChoosing()
	local early = padJoining.Early
	if early and pads[early] then
		padJoining.Early = nil
		padJoining.Join(early)
	end
	tintPads()
	MusicController.SetLevel("Lobby", 1, MUSIC_FADE_SECONDS)
	-- Made in the order they stand, left to right: Daily, Codes, Settings. Each takes the place of any screen up
	-- (swapTo), the shop and the pages included. Daily wears the count of what waits on its screen, and calls in light while there is any.
	local dailyIcon = TopbarPlus.new()
	dailyIcon
		:setName("Daily")
		:setImage(Icons.Pictures[EIcons.GiftBox].Image)
		:modifyTheme({ "IconImage", "ImageRectOffset", Icons.Pictures[EIcons.GiftBox].Offset })
		:modifyTheme({ "IconImage", "ImageRectSize", Icons.PICTURE_CELL_SIZE })
		:setCaption("Daily")
		:align("Right")
		:bindEvent("selected", function()
			swapTo(DailyController.Open, DailyController.IsOpen)
		end)
		:bindEvent("deselected", DailyController.Close)
	firstRightIcon = dailyIcon.widget
	dailyIcon.widget:GetPropertyChangedSignal("AbsolutePosition"):Connect(updateTopbarRoomRight)
	updateTopbarRoomRight()
	Topbar.Dress(dailyIcon, {
		IsSelected = DailyController.IsOpen,
		Now = state.Now,
		OnPress = stir,
		IsShown = LobbyController.IsTopbarShown,
		Count = DailyController.Waiting,
		CallAt = state.CallAt,
	})
	local codesIcon = TopbarPlus.new()
	codesIcon
		:setName("Codes")
		:setImage(Icons.Pictures[EIcons.Ticket].Image)
		:modifyTheme({ "IconImage", "ImageRectOffset", Icons.Pictures[EIcons.Ticket].Offset })
		:modifyTheme({ "IconImage", "ImageRectSize", Icons.PICTURE_CELL_SIZE })
		:setCaption("Codes")
		:align("Right")
		:bindEvent("selected", function()
			-- Let go of once its own press is over: nothing it opened shuts to let go of it.
			if LobbyController.IsClosed("Codes") then
				task.defer(codesIcon.deselect, codesIcon)
				return
			end
			swapTo(CodesController.Open, CodesController.IsOpen)
		end)
		:bindEvent("deselected", CodesController.Close)
	Topbar.Dress(codesIcon, {
		IsSelected = CodesController.IsOpen,
		Now = state.Now,
		OnPress = stir,
		IsShown = LobbyController.IsTopbarShown,
	})
	local settingsIcon = TopbarPlus.new()
	settingsIcon
		:setName("Settings")
		:setImage(Icons.Pictures[EIcons.Gear].Image)
		:modifyTheme({ "IconImage", "ImageRectOffset", Icons.Pictures[EIcons.Gear].Offset })
		:modifyTheme({ "IconImage", "ImageRectSize", Icons.PICTURE_CELL_SIZE })
		:setCaption("Settings")
		:align("Right")
		:bindEvent("selected", function()
			swapTo(SettingsController.Open, SettingsController.IsOpen)
		end)
		:bindEvent("deselected", SettingsController.Close)
	lastRightIcon = settingsIcon.widget
	settingsIcon.widget:GetPropertyChangedSignal("AbsolutePosition"):Connect(updateTopbarRightEdge)
	settingsIcon.widget:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateTopbarRightEdge)
	updateTopbarRightEdge()
	Topbar.Dress(settingsIcon, {
		IsSelected = SettingsController.IsOpen,
		Now = state.Now,
		OnPress = stir,
		IsShown = LobbyController.IsTopbarShown,
	})

	-- The pad (GamepadController). Select brings its selection onto the HUD at PLAY, from where the d-pad reaches every
	-- card and slab, a second Select takes it up to the top bar's icons and back, and B lets go. Each window takes it
	-- as it opens and gives it back as it shuts.
	local isCursorUp = function(): boolean
		return false
	end
	local playButton = GamepadController.FirstIn("Lobby", { "PLAY" })
	-- The cards' and slabs' own buttons the cursor's menu would quiet: they still open what they open. Not the d-pad's,
	-- which walk the cursor.
	local cursorKeys: { [Enum.KeyCode]: () -> () } = {}
	for _, entry in Hud.PAD_KEYS do
		if string.sub(entry.Key.Name, 1, 4) == "DPad" then continue end
		cursorKeys[entry.Key] = function()
			local action = (actions :: any)[entry.Action]
			if action then action() end
		end
	end
	GamepadController.PushButton(Enum.KeyCode.ButtonSelect, function()
		if isScreenUp() then return end
		local topbarButton = dailyIcon:getInstance("ClickRegion")
		if isCursorUp() then
			local selected = GuiService.SelectedObject
			local isOnTopbar = selected == topbarButton
				or selected == codesIcon:getInstance("ClickRegion")
				or selected == settingsIcon:getInstance("ClickRegion")
			GamepadController.SetFocus(if isOnTopbar then playButton else topbarButton)
			return
		end
		_, isCursorUp = GamepadController.PushCursor(playButton, cursorKeys)
	end)
	GamepadController.MenuChanged:Connect(updateControls)
	-- Each card and slab has a pad button of its own (Hud.PAD_KEYS, worn on its corner), heard only with nothing up:
	-- a screen, the pad's cursor and the range's gun strip (its shoulders) have these buttons.
	local padActions: { [Enum.KeyCode]: string } = {}
	local padKeys = table.create(#Hud.PAD_KEYS)
	for index, entry in Hud.PAD_KEYS do
		padActions[entry.Key] = entry.Action
		padKeys[index] = entry.Key
	end
	Hud.Emotes.Build(function(key: Enum.KeyCode): boolean
		return padActions[key] ~= nil
	end, showNotice)
	Hud.IsKeyTaken = function(key: Enum.KeyCode): boolean
		if not RangeController.IsInside() then return false end
		local value = key.Value
		return KeybindsCore.IsBound(EKeybinds.PreviousGun, value)
			or KeybindsCore.IsBound(EKeybinds.NextGun, value)
			or KeybindsCore.IsBound(EKeybinds.AbilityOne, value)
			or KeybindsCore.IsBound(EKeybinds.AbilityTwo, value)
			or KeybindsCore.IsBound(EKeybinds.Ultimate, value)
	end
	ContextActionService:BindAction("LobbyPadKeys", function(_, inputState, input: InputObject)
		-- As it goes down, or for the emote wheel's own key as a tap of it is let go.
		if not Hud.Emotes.Acts(inputState, input.KeyCode) then return Enum.ContextActionResult.Pass end
		-- In the range, the keys that step through its guns (the shoulders by default) and cast the class's abilities
		-- are its own.
		if isScreenUp() or GamepadController.IsMenuOpen() or Hud.IsKeyTaken(input.KeyCode) then
			return Enum.ContextActionResult.Pass
		end
		local action = (actions :: any)[padActions[input.KeyCode]]
		if not action then return Enum.ContextActionResult.Pass end
		action()
		return Enum.ContextActionResult.Sink
	end, false, table.unpack(padKeys))

	local classNames = table.create(#AbilitiesCore.ClassesByRarity + 1)
	for index, class in AbilitiesCore.ClassesByRarity do
		classNames[index] = class.Name
	end
	table.insert(classNames, "Exit")
	local pages: { Types.TClassesPage } = { "Classes", "Equipment", "Cosmetics" }
	local function turnClassesPage(step: number)
		local index = table.find(pages, state.ClassesPage()) or 1
		actions.PickClassesPage(pages[(index - 1 + step) % #pages + 1])
	end
	-- The class on show's ability cards: the triggers walk them.
	local function abilityCount(): number
		return AbilitiesCore.UltimateSlot(Classes.Shown(state))
	end
	-- The triggers walk the ability cards beside them; the equipment page has no row for them.
	local function stepRow(step: number)
		SoundsCore.PlayHover()
		actions.PickAbility((state.ShownAbility() - 1 + step) % abilityCount() + 1)
	end
	local function hasRow(): boolean
		return state.ClassesPage() == "Classes"
	end
	local function isOnEquipment(): boolean
		return state.ClassesPage() == "Equipment"
	end
	local function isOnCosmetics(): boolean
		return state.ClassesPage() == "Cosmetics"
	end
	-- The triggers turn the slot tabs, whose cards are dealt again: a selection on the old cards lands on the new tab's
	-- piece, or its first card, in the new tab's page (named the tab, never the old one sweeping out); one on the tab row
	-- moves to the new tab.
	local function turnFilter(offset: number)
		local filter = EquipmentController.TurnFilter(offset)
		local selected = GuiService.SelectedObject
		if not filter or not selected then return end
		if selected.Parent and selected.Parent.Name == "Filters" then
			GamepadController.SetFocus(GamepadController.FirstIn("Classes", { `{filter}Tab` }))
			return
		end
		local cards = selected:FindFirstAncestor("Cards")
		if not cards then return end
		GamepadController.SetFocus(function(): GuiObject?
			local name = EquipmentController.SelectedName()
			return (if name then GamepadController.Find(cards:FindFirstChild(filter), { name }) else nil)
				or GamepadController.Find(cards, { `{filter}>` })
		end)
	end
	-- The containers whose buttons A presses itself (the engine's press): a tab or a slot walked onto, the locker's rail,
	-- slots, cards, colour rows, gradient switch and stops, quick colours, outfits, number fields (A types in one) and the
	-- stage's buttons. Anywhere else A is the slab's.
	local OWN_PRESS = table.freeze({
		Filters = true,
		EquipmentSlots = true,
		Rail = true,
		LockerSlots = true,
		LockerCards = true,
		ColorRows = true,
		GradientRows = true,
		QuickColors = true,
		EmoteSlots = true,
		EmoteCards = true,
		OutfitCards = true,
		NumberField = true,
		StageButtons = true,
		GearHelp = true,
		HowTo = true,
	})
	-- Each page its own first: the classes, or the piece or look picked on the equipment page (never the cards of the page leaving,
	-- still drawn as it fades, which the engine then left for the slot tabs). With no look card on show (a locker tab
	-- turned to COLORS or ADJUST), the locker tab's own first: its colour rows or its first number field ("Box").
	local anyClass = GamepadController.FirstIn("Classes", classNames)
	-- The class on show (theirs, as the screen opens): walked onto, a card is picked, so landing on the list's first
	-- turned the screen to another class.
	local function firstClass(): GuiObject?
		local class = DataCore.Classes.ById[state.ShownClass()]
		if not class then return anyClass() end
		-- Not another class while its card is still to be built.
		return GamepadController.FirstIn("Classes", { class.Name, "Exit" })()
	end
	-- Only the page's own are looked for: a turned page is not drawn for its first frames, and a card taken off the one
	-- leaving is hidden a moment later, when the engine throws the selection anywhere (a leaderboard in the plaza).
	local firstOfLocker = GamepadController.FirstIn(
		"Classes",
		{ "LockerCards>", "ColorRows>", "Box", "EmoteCards>", "OutfitCards>", "Rail>", "Exit" }
	)
	local function firstPiece(): GuiObject?
		if state.ClassesPage() == "Equipment" then return EquipmentController.PickedCard() end
		local name = EquipmentController.SelectedName()
		return (if name then GamepadController.FirstIn("Classes", { name })() else nil) or firstOfLocker()
	end
	-- The triggers turn the locker's tab: a selection on what the old tab showed (hidden at once) lands on the new tab's
	-- first; one on the rail, the slots or the stage stays.
	local function turnTab(offset: number)
		if not EquipmentController.TurnTab(offset) then return end
		if GamepadController.CanTake(GuiService.SelectedObject) then return end
		GamepadController.SetFocus(firstPiece)
	end
	-- What the benchmark presses on the screen's pages: every class, and the equipment's and the locker's own parts.
	local function benchPresses()
		local presses = EquipmentController.BenchPresses(2, 3)
		for _, class in DataCore.Classes.All do
			table.insert(presses, {
				Name = `class {class.Name}`,
				Press = function()
					actions.PickClass(class.Id)
				end,
			})
		end
		return presses
	end
	GamepadController.Screen({
		IsOpen = state.IsClassesOpen,
		Close = actions.CloseClasses,
		Bench = { Open = actions.OpenClasses, Presses = benchPresses() },
		First = function(): GuiObject?
			if state.ClassesPage() == "Classes" then return firstClass() end
			return firstPiece()
		end,
		-- A slot tab is picked by walking onto it, and the selection stays there, as it does on a locker section pressed.
		Refocus = function(): string
			return `{state.ClassesPage()}/{EquipmentController.RefocusKey()}`
		end,
		Prev = function()
			turnClassesPage(-1)
		end,
		Next = function()
			turnClassesPage(1)
		end,
		Root = GamepadController.RootOf("Classes"),
		Gui = "Classes",
		Tabs = { First = "Tab1", Last = "Tab3" },
		-- The pad walks the class list, the pieces, the slot tabs over them and the WEARING slots beside the avatar, and
		-- on COSMETICS the locker's rail, slots, cards, colour rows, gradient switch and stops, quick colours, the
		-- emotes' slots and cards, outfits and the stage's buttons (walking onto a card or a tab picks it, a rail's section only A), and its number
		-- fields (a TextBox is no button, so never taken out of reach: left and right step one, Y resets it); every other
		-- button is a key, from anywhere on the page. A equips (the class, the picked piece on or off, the locker's foot;
		-- on a button of OWN_PRESS its own press), X levels up the ability on show, Y opens the ?, L2 / R2 walk the
		-- ability cards (in the slots the row draws in to leave beside it), on EQUIPMENT turn the slot tabs and on
		-- COSMETICS the locker's ITEMS | COLORS | ADJUST (never walked onto: turnTab).
		List = {
			"ClassList",
			"Cards",
			"Filters",
			"EquipmentSlots",
			"Rail",
			"LockerSlots",
			"LockerCards",
			"ColorRows",
			"GradientRows",
			"QuickColors",
			"EmoteSlots",
			"EmoteCards",
			"OutfitCards",
			"StageButtons",
			"GearHelp",
			"HowTo",
		},
		-- The right stick turns the avatar on either page (avatarTurntable).
		OwnsStick = true,
		Keys = {
			{
				Key = Enum.KeyCode.ButtonA,
				Button = { "Slab2", "Slab" },
				-- Any container up the tree, not the parent alone: a card in a scrolling list sits in the window's
				-- Content, and A pressed it and the foot too (a look worn and taken off at once).
				When = function(): boolean
					local selected = GuiService.SelectedObject
					local node = if selected then selected.Parent else nil
					while node and not node:IsA("LayerCollector") do
						if OWN_PRESS[node.Name] then return false end
						node = node.Parent
					end
					return true
				end,
				Press = function()
					if state.ClassesPage() ~= "Classes" then
						EquipmentController.Press()
					else
						actions.GetClass(state.ShownClass())
					end
				end,
			},
			-- One entry for both of X's jobs: a second push of a key would shadow the first.
			{
				Key = Enum.KeyCode.ButtonX,
				Button = { "Slab1", "Colors" },
				When = hasRow,
				Press = function()
					actions.UpgradeAbility(state.ShownClass(), state.ShownAbility())
				end,
			},
			{
				Key = Enum.KeyCode.ButtonY,
				Button = { "Help" },
				Press = function()
					if state.ClassesPage() ~= "Classes" then
						if not EquipmentController.ResetPicked() then EquipmentController.ToggleHelp() end
						return
					end
					if EquipmentController.IsTeaching() then return end
					SoundsCore.PlayClick()
					state.IsAbilityHelpOpen(not state.IsAbilityHelpOpen())
				end,
			},
			{
				Key = Enum.KeyCode.ButtonL2,
				Button = { "PadSlotAbilityPrev" },
				Place = "Slot",
				When = hasRow,
				Press = function()
					stepRow(-1)
				end,
			},
			{
				Key = Enum.KeyCode.ButtonR2,
				Button = { "PadSlotAbilityNext" },
				Place = "Slot",
				When = hasRow,
				Press = function()
					stepRow(1)
				end,
			},
			{
				Key = Enum.KeyCode.ButtonL2,
				Button = { "AllTab" },
				Place = "Before",
				When = isOnEquipment,
				Press = function()
					turnFilter(-1)
				end,
			},
			{
				Key = Enum.KeyCode.ButtonR2,
				Button = { "AccessoryTab" },
				Place = "After",
				When = isOnEquipment,
				Press = function()
					turnFilter(1)
				end,
			},
			{
				Key = Enum.KeyCode.ButtonL2,
				Button = { "PadSlotLockerTabPrev" },
				Place = "Slot",
				When = isOnCosmetics,
				Press = function()
					turnTab(-1)
				end,
			},
			{
				Key = Enum.KeyCode.ButtonR2,
				Button = { "PadSlotLockerTabNext" },
				Place = "Slot",
				When = isOnCosmetics,
				Press = function()
					turnTab(1)
				end,
			},
		},
	})
	-- On a pad: the mission map while the host chooses (LB / RB step the missions), then the queue's open
	-- places, their bodies on the pad first; B is the pad's EXIT.
	GamepadController.Screen({
		IsOpen = function()
			return state.CurrentPad() ~= 0 and state.IsChoosing()
		end,
		Close = actions.Leave,
		First = GamepadController.FirstIn("Party", { "Create" }),
		Root = GamepadController.RootOf("Party"),
		Gui = "Party",
		ExitGui = "PadExit",
		Keys = {
			{
				Key = Enum.KeyCode.ButtonL1,
				Button = { "PadSlotMissionPrev" },
				Place = "Slot",
				Press = function()
					SoundsCore.PlayClick()
					actions.StepMission(-1)
				end,
			},
			{
				Key = Enum.KeyCode.ButtonR1,
				Button = { "PadSlotMissionNext" },
				Place = "Slot",
				Press = function()
					SoundsCore.PlayClick()
					actions.StepMission(1)
				end,
			},
		},
	})
	GamepadController.Screen({
		Name = "Queue",
		IsOpen = function()
			return state.CurrentPad() ~= 0 and not state.IsChoosing()
		end,
		Close = actions.Leave,
		First = function()
			return GamepadController.FirstIn("PartyGhosts", { "Ghost*" })()
				or GamepadController.FirstIn("Queue", { "Empty" })()
				or GamepadController.FirstIn("PadExit", { "Exit" })()
		end,
		ExitGui = "PadExit",
	})
	GamepadController.Screen({
		Name = "Invite",
		IsOpen = state.IsInviteOpen,
		Close = actions.CloseInvite,
		First = GamepadController.FirstIn("Invite", { "Here1", "Friend1", "AllFriends", "Exit" }),
		Root = GamepadController.RootOf("Invite"),
	})
	GamepadController.Screen({
		Name = "Invitation",
		IsOpen = function()
			return state.Invitation() ~= nil and state.InvitationGoneAt() < state.InvitationAt()
		end,
		Close = function()
			actions.AnswerInvitation(false)
		end,
		First = GamepadController.FirstIn("Invitation", { "Join" }),
		Root = GamepadController.RootOf("Invitation"),
	})

	-- The loading screen holds until the profile is in, and the HUD comes in as it lifts, so its arrival is seen.
	if ProfileController.IsLoaded then LoadingGate.MarkReady() end
	ProfileController.OnChanged:Connect(LoadingGate.MarkReady)
	LoadingGate.OnLifted(function()
		-- Not under the screen, whose images are in while the lobby is still being built: the join would be slower.
		warmAssets.Shown()
		warmAssets.Place("Lobby")
		state.EnteredAt(UiClock.Now() + ENTER_DELAY)
		stir(state.EnteredAt() + Hud.ARRIVE_SECONDS)
		nextAt.Daily = state.EnteredAt()
		nextAt.Buttons = state.EnteredAt() + Hud.ARRIVE_SECONDS
		nextAt.GemGlint = state.EnteredAt() + Hud.ARRIVE_SECONDS + GEM_GLINT_SECONDS
		nextAt.Play = nextAt.GemGlint + PLAY_CALL_OFFSET
		if ProfileController.IsLoaded then showProfile() end
		ProfileController.OnChanged:Connect(showProfile)
	end)
	syncLevel()
	ProfileController.OnChanged:Connect(syncLevel)

	-- A click or a tap on an open place's body that no button took. A tap has no hover, so it is aimed from its own
	-- point (inset-excluded, which ScreenPointToRay expects).
	UserInputService.InputBegan:Connect(function(input: InputObject, isProcessed: boolean)
		if isProcessed or state.IsInviteOpen() then return end
		local ghost
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			ghost = hoveredGhost
		elseif input.UserInputType == Enum.UserInputType.Touch and ghostPad ~= 0 then
			-- A button switched off (Active = false) lets a touch through unprocessed: it is still the target.
			local point = Vector2.new(input.Position.X, input.Position.Y)
			if not isButtonAt(point) then
				ghost = ghostAlong(Workspace.CurrentCamera:ScreenPointToRay(point.X, point.Y))
			end
		end
		if ghost then pressGhost(ghost) end
	end)

	-- The free rewards, asked for by the plaza's gift or by their gun's slab on the weapons screen, in place of any screen
	-- up.
	local function openFreeRewards()
		swapTo(FreeRewardsController.Open, FreeRewardsController.IsOpen, "FreeRewards")
	end
	FreeRewardsController.Asked:Connect(openFreeRewards)
	WeaponsController.FreeRewardsAsked:Connect(function(gunId: number)
		if LobbyController.IsClosed("FreeRewards") then return end
		openFreeRewards()
		swap.Back = { IsOpen = FreeRewardsController.IsOpen, Gun = gunId }
	end)
	-- The black market's screen comes up by itself while she holds the player, so it never takes the place of a screen
	-- the player opened: it is asked for again until none is up. A black-market-only gun's slab on the weapons screen
	-- calls the player into her legs, the screens shut (the screen then opens on that gun); where she cannot take them,
	-- it brings her ALL page in its place.
	BlackMarketController.Asked:Connect(function()
		if isPlayerScreenUp() then return end
		BlackMarketController.Open()
	end)
	WeaponsController.MarketAsked:Connect(function(gunId: number)
		if LobbyController.IsClosed("BlackMarket") then return end
		if BlackMarketController.Summon(gunId) then
			closeScreens()
			return
		end
		swapTo(function()
			BlackMarketController.OpenAll(gunId)
		end, BlackMarketController.IsOpen)
		swap.Back = { IsOpen = BlackMarketController.IsOpen, Gun = gunId }
	end)
	-- A gun an achievement gives: the ACHIEVEMENTS tab in its place, on that one.
	WeaponsController.AchievementAsked:Connect(function(name: string, gunId: number)
		if LobbyController.IsClosed("Orders") then return end
		swapTo(function()
			OrdersController.Open(name)
		end, OrdersController.IsOpen)
		swap.Back = { IsOpen = OrdersController.IsOpen, Gun = gunId }
	end)
	-- A daily reward's gun asked for on the weapons screen: the daily screen in its place, on that day's card.
	WeaponsController.DayAsked:Connect(function(day: number, gunId: number)
		DailyRewardsController.Focus(day)
		swapTo(function()
			DailyController.Open(1)
		end, DailyController.IsOpen)
		swap.Back = { IsOpen = DailyController.IsOpen, Gun = gunId }
	end)
	-- A piece or a look a day gives, asked for on its own screen: the same, with nothing to go back to.
	EquipmentController.ShowDay = function(day: number)
		DailyRewardsController.Focus(day)
		swapTo(function()
			DailyController.Open(1)
		end, DailyController.IsOpen)
	end
	-- The screen a gun's slab opened, shut by its own EXIT (B, its dim, its icon): the weapons screen in its place once it
	-- has left (as swapTo would), on that gun. Never over another screen, one on its way included.
	local function backToWeapons()
		local back = swap.Back
		if not back or back.IsOpen() then return end
		swap.Back = nil
		if swap.Open or state.CurrentPad() ~= 0 or isPlayerScreenUp() then return end
		local gunId = back.Gun
		swap.Open = function()
			WeaponsController.Open(gunId)
		end
		swap.At = UiClock.Now() + SWAP_SECONDS
		-- The HUD stays covered through the swap, whichever effect saw the screen shut first.
		updateCover()
	end
	vide.mount(function()
		-- The two stages stand one avatar: the classes stage wears what the equipment page says is worn, and the
		-- equipment page's is the class worn.
		vide.effect(function()
			local dress = EquipmentController.WornDress()
			vide.untrack(function()
				if not classAvatar.IsSame(state.WornDress(), dress) then state.WornDress(dress) end
			end)
		end)
		vide.effect(function()
			local copy, classId = EquipmentController.StageCopy()
			vide.untrack(function()
				state.WornCopy(if copy then { Copy = copy, Class = classId } else nil)
			end)
		end)
		vide.effect(function()
			local classId = state.EquippedClass()
			vide.untrack(function()
				EquipmentController.SetBody(classId)
			end)
		end)
		vide.effect(function()
			FreeRewardsController.IsOpen()
			DailyController.IsOpen()
			BlackMarketController.IsOpen()
			OrdersController.IsOpen()
			vide.untrack(backToWeapons)
		end)
		vide.effect(function()
			local isUp = ShopController.IsPopupUp()
			vide.untrack(function()
				coverClasses(isUp)
			end)
		end)
		-- The settings screen shuts by its own X too: the icon is let go with it.
		vide.effect(function()
			if not SettingsController.IsOpen() then settingsIcon:deselect() end
		end)
		vide.effect(function()
			if not CodesController.IsOpen() then codesIcon:deselect() end
		end)
		-- The daily screen shuts by its EXIT and its dim, and opens by itself once a visit: the icon follows it (its selected
		-- event then finds the screen up, and swapTo leaves it).
		vide.effect(function()
			if DailyController.IsOpen() then
				dailyIcon:select()
			else
				dailyIcon:deselect()
			end
		end)
		vide.effect(function()
			WeaponsController.IsOpen()
			IndexController.IsOpen()
			OrdersController.IsOpen()
			LevelRewardsController.IsOpen()
			LobbyEnteringController.IsOpen()
			DailyController.IsOpen()
			SettingsController.IsOpen()
			CodesController.IsOpen()
			FreeRewardsController.IsOpen()
			ShopController.IsOpen()
			ShopController.IsPopupUp()
			MutationController.IsOpen()
			BlackMarketController.IsOpen()
			BlackMarketController.IsVisiting()
			for _, screen in swap.Screens() do
				screen.IsOpen()
			end
			vide.untrack(updateCover)
		end)
		-- In the shooting range the gun's crosshair takes the pointer's place, as in a match; anywhere else, and over
		-- any screen, the lobby keeps Roblox's pointer.
		vide.effect(function()
			local isAiming = RangeController.IsInside()
				and not isScreenUp()
				and not DailyController.IsOpen()
				and not SettingsController.IsOpen()
				and not CodesController.IsOpen()
			CrosshairController.SetShown(isAiming)
		end)
		vide.effect(function()
			state.IsDailyReady(DailyRewardsController.IsClaimable())
			state.IsDailyWaiting(DailyController.Waiting() > 0)
		end)
		vide.effect(function()
			state.IndexCount(IndexController.NewCount())
		end)
		vide.effect(function()
			Hud.Guide.IsHeld()
			vide.untrack(updateControls)
		end)
		vide.effect(function()
			state.OrdersReady(OrdersController.UnseenCount())
		end)
		vide.effect(function()
			LevelRewardsController.SetWaitingXp(OrdersController.WaitingXp())
		end)
		vide.effect(function()
			LevelRewardsController.SetOwnedClasses(state.OwnedClasses())
		end)
		vide.effect(function()
			state.LevelsReady(LevelRewardsController.ReadyCount())
		end)
		vide.effect(function()
			state.CanUpgradeWeapons(WeaponsController.CanUpgrade())
		end)
		vide.effect(function()
			state.CanBrew(MutationController.CanBrew())
		end)
		vide.effect(function()
			state.CanUpgradeClasses(Classes.HasAnyOffer(state))
		end)
		vide.effect(function()
			state.HasNewCosmetic(EquipmentController.HasNew("Cosmetics"))
		end)
		vide.effect(function()
			state.HasNewPiece(EquipmentController.HasNew("Equipment"))
		end)
		vide.effect(function()
			local held = DailyRewardsController.HeldGems()
				+ SpinsController.HeldGems()
				+ OrdersController.HeldGems()
				+ LevelRewardsController.HeldGems()
				+ CodesController.HeldGems()
				+ FreeRewardsController.HeldGems()
				+ ShopController.HeldGems()
				+ AfkController.HeldGems()
				+ IndexController.HeldGems()
			local isFed = DailyRewardsController.IsLandingGems()
				or SpinsController.IsLandingGems()
				or OrdersController.IsLandingGems()
				or LevelRewardsController.IsLandingGems()
				or CodesController.IsLandingGems()
				or FreeRewardsController.IsLandingGems()
				or ShopController.IsLandingGems()
				or AfkController.IsLandingGems()
				or IndexController.IsLandingGems()
			for _, screen in swap.Screens() do
				held += if screen.HeldGems then screen.HeldGems() else 0
				isFed = isFed or (screen.IsLandingGems ~= nil and screen.IsLandingGems())
			end
			vide.untrack(function()
				holdGems(held, isFed)
			end)
		end)
		-- A spin's, a code's, an order's, the index's or an AFK payout's XP rolls into the plate a slice at a time as
		-- it lands.
		vide.effect(function()
			local held = SpinsController.HeldXp()
				+ CodesController.HeldXp()
				+ AfkController.HeldXp()
				+ OrdersController.HeldXp()
				+ IndexController.HeldXp()
			vide.untrack(function()
				if held == state.XpHeld() then return end
				state.XpHeld(held)
				if isProfileShown then showProfile() end
			end)
		end)

		return {
			create("ScreenGui")({
				Name = "Lobby",
				ResetOnSpawn = false,
				IgnoreGuiInset = true,
				ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
				ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
				vide.action(function(instance: Instance)
					local gui = instance :: ScreenGui
					local function measure()
						lobbyRightEdge = gui.AbsolutePosition.X + gui.AbsoluteSize.X
						updateRightMargin()
					end
					gui:GetPropertyChangedSignal("AbsolutePosition"):Connect(measure)
					gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
					measure()
				end),
				-- Scaled from a 1080-tall design, as the HUD is, under Roblox's top bar. The level plate and the Gems
				-- counter have their own gui (below).
				create("Frame")({
					Name = "Root",
					BackgroundTransparency = 1,
					Position = function()
						return UDim2.fromOffset(0, state.TopInset())
					end,
					Size = function()
						local scale = state.Scale()
						return UDim2.new(1 / scale, 0, 1 / scale, -state.TopInset() / scale)
					end,
					create("UIScale")({ Scale = state.Scale }),
					Hud.Build(state, actions),
					TopNotice.Build(state, AfkController.PanelBottom),
				}),
			}),
			Party.Build(state, actions),
			Queue.Build(state, actions, Party.BACK_SECONDS),
			Invite.Build(state, actions),
			PadExit.Build(state, actions),
			Kept.Later(function()
				return Invitation.Build(state, actions)
			end, function(): boolean
				return state.Invitation() ~= nil
			end),
			Classes.Build(state, actions, {
				Pieces = EquipmentController.BuildPage(state.PageScale),
				FadeSeconds = EquipmentController.FADE_SECONDS,
				Over = EquipmentController.BuildOver(),
				ExitAway = EquipmentController.ExitAway,
			}),
			-- The level plate and the Gems counter over every lobby screen and its dim (they are at 5) and over the
			-- shop's receipt and the codes (6), whose Gems and XP fly into them, under the settings (10). Laid from the
			-- screen's top, as the pages are: they stand up in Roblox's top bar strip.
			create("ScreenGui")({
				Name = "Top",
				ResetOnSpawn = false,
				IgnoreGuiInset = true,
				ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
				ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
				DisplayOrder = 7,
				create("Frame")({
					Name = "Root",
					BackgroundTransparency = 1,
					Size = function()
						local scale = state.Scale()
						return UDim2.fromScale(1 / scale, 1 / scale)
					end,
					create("UIScale")({ Scale = state.Scale }),
					Hud.BuildTop(state, actions),
				}),
			}),
			Board.Build(state),
		}
	end, LocalPlayer:WaitForChild("PlayerGui"))

	RunService.Heartbeat:Connect(frameLabel("LobbyController", function()
		vide.batch(update)
	end))
end

return Ignis.Register(LobbyController)
