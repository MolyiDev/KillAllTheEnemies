-- What the lobby's pieces read and what they may ask for. init.luau owns every source and writes them from the
-- network; the pieces only read them and call the actions.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)

type Source<T> = vide.Source<T>

export type TPadView = {
	Index: number,
	Part: BasePart,
	-- PadsCore.EPhase.
	Phase: Source<number>,
	Count: Source<number>,
	-- The bots its host added (PartyBotsController): places taken, though a player who comes has one before them.
	Bots: Source<number>,
	MaxPlayers: Source<number>,
	-- TMission.Id.
	Mission: Source<number>,
	-- MapsCore.DIFFICULTIES index.
	Difficulty: Source<number>,
	IsFriendsOnly: Source<boolean>,
	-- Who hosts it (a UserId, 0 for nobody).
	HostId: Source<number>,
	-- Whole seconds left on the countdown, or -1 for none; what it runs down from; and whether its host's +15s is used.
	Seconds: Source<number>,
	Total: Source<number>,
	IsTimeAdded: Source<boolean>,
}

-- One member of this player's party (Lobby.PadMembers), in the order they came in: the mission they vote for now
-- (TMission.Id, 0 for none) and before, and the UiClock times they sat down and last voted.
export type TPartyMember = {
	UserId: number,
	Vote: number,
	VoteFrom: number,
	JoinedAt: number,
	VotedAt: number,
}

-- A mission's badge on the map, in page px (MissionMapController/Turn): its place on the ground, the way it lies from the
-- globe's middle (x right, y up), where its badge stands and how far round the back it is (0 to 1).
export type TMapPin = { Place: Vector2, Way: Vector2, Badge: Vector2, Hidden: number }

-- The classes screen's two pages, picked by its tabs.
export type TClassesPage = "Classes" | "Equipment" | "Cosmetics"

-- Another player in this server, as the invite list shows them. One table per player for as long as they are here, so
-- the list keeps their card when it is rebuilt.
export type TInvitePlayer = {
	UserId: number,
	Name: string,
	DisplayName: string,
}

-- A Roblox friend online somewhere else, as the invite list shows them: where they are ("Lobby": another server of
-- this lobby, "Match": a run of this game, "Online": anywhere else on Roblox). One table per friend and place, so the
-- list keeps their card while they stay where they are.
export type TFriendWhere = "Lobby" | "Match" | "Online"
export type TOnlineFriend = {
	UserId: number,
	Name: string,
	DisplayName: string,
	Where: TFriendWhere,
}

-- Where this player's Roblox invite to a friend stands: "Asking" while Roblox's prompt is up, "Sent" once it shut,
-- "Refused" when Roblox would not let one go; and the os.clock() it got there.
export type TFriendPhase = "Asking" | "Sent" | "Refused"
export type TFriendInvite = {
	Phase: TFriendPhase,
	At: number,
}

-- What the server last answered about an invite to a player (PadsCore.EInvite), and when.
export type TInviteResult = {
	Result: number,
	At: number,
}

-- A party's invite to this player (Lobby.Invited): its pad, who sent it, and the os.clock() it lapses at.
export type TInvitation = {
	Pad: number,
	UserId: number,
	DisplayName: string,
	EndsAt: number,
}

-- An ability upgrade asked for: its key (Classes.UpgradeKey), its slot, and the Gems and shards it costs.
export type TUpgradeAsk = { Key: string, Class: number, Slot: number, Cost: number, Shards: { ShardsCore.TCost }? }

export type TNoticeKind =
	"Locked"
	| "PadsFull"
	| "FriendsOnly"
	| "Vote"
	| "TimeUp"
	| "Closed"
	| "Note"
	| "DapSuper"
	| "DapMega"
export type TNotice = { Kind: TNoticeKind, Text: string }

export type TLobbyState = {
	-- The HUD's: 1080 design px under Roblox's top bar.
	Scale: Source<number>,
	-- The screens' (classes, party, queue): his 1920 x 1080 fitted to the whole window and centred, as every other
	-- lobby screen fits it, so their pieces and EXIT land where the weapons', shop's and orders' do.
	PageScale: Source<number>,
	-- Roblox's top bar, in screen px: the HUD stands under it.
	TopInset: Source<number>,
	-- From the right of Roblox's buttons on the top bar to the screen's middle, in HUD px: the level plate's room.
	TopbarRoom: Source<number>,
	-- Design px from the screen's middle to the first of our icons on the top bar's right.
	TopbarRoomRight: Source<number>,
	-- Page px (the 1080 page's) from the screen's right edge to the right edge of the top bar's last button's panel
	-- (Settings), nil until it is laid out: what stands on the screen's right ends level with it (the player list, a
	-- party's invite, the surprise gift's toast).
	RightMargin: Source<number?>,
	-- Screen px from the top to the pages' 1080, which are fitted whole in the middle of the screen.
	PageTop: Source<number>,
	-- Where the pages' panels start, in their 1080 (panelTop).
	PanelTop: Source<number>,
	-- How far past 1920 the pages reach on each side (pageSpread): the docked counter follows the right panel out.
	PageSpread: Source<number>,
	Pads: { TPadView },
	-- The pad this player is on, 0 for none.
	CurrentPad: Source<number>,
	-- The party on his pad is still being picked: the mission map is up, for its host and whoever they invited; and
	-- whether he is the host, whose picks they are.
	IsChoosing: Source<boolean>,
	IsHost: Source<boolean>,
	-- Who is in his party.
	Members: Source<{ TPartyMember }>,
	-- Where each mission's badge stands on the map, in MissionsCore.LIST's order (MissionMapController); empty until the
	-- map is up.
	MapPins: Source<{ TMapPin }>,
	-- How many of the others on his pad are his Roblox friends (Lobby.PadFriends): the queue's FRIEND BOOST.
	PadFriends: Source<number>,
	-- Per map, by map name (Lobby.MapRecords): the times its boss fell with this player in the run.
	BossKills: Source<{ [string]: number }>,
	-- Per mission, by its Name: the best at each difficulty (MapsCore.BossBest), in MapsCore.DIFFICULTIES order, and the
	-- hardest difficulty whose unlock this player has been shown.
	DifficultyBests: Source<{ [string]: { number } }>,
	DifficultyShown: Source<{ [string]: number }>,
	-- By mission Name (TProfile.Missions): the ones this player finished, bought before their level, and has seen unlock.
	MissionsDone: Source<{ [string]: boolean }>,
	MissionsBought: Source<{ [string]: boolean }>,
	MissionsShown: Source<{ [string]: boolean }>,
	-- When the padlock of the mission on the page starts to give (-math.huge for none: Parts.MissionLock), when one last
	-- gave, and when a mission was last asked for with Robux.
	MissionOpenAt: Source<number>,
	MissionPoppedAt: Source<number>,
	BuyAskedAt: Source<number>,
	-- The unlocks playing on the mission on the page: when the first padlock starts to give (-math.huge for none), and
	-- the hardest difficulty shown open before them. The next ones follow (Parts.DifficultyLocks).
	UnlockAt: Source<number>,
	UnlockFrom: Source<number>,
	-- The player's level (Profile.Sync): the maps open on it too.
	Level: Source<number>,
	-- The host's picks on the map, which a friend choosing with them is shown as they are made. PickMission (a
	-- TMission.Id) is each player's own: the mission on their page, which a friend votes for by pressing.
	PickPlayers: Source<number>,
	PickDifficulty: Source<string>,
	PickMission: Source<number>,
	PickFriendsOnly: Source<boolean>,
	-- When the map's screen comes in (once the view is down on it), or last went.
	ChoosingAt: Source<number>,
	-- When the mission on the page was last changed (-math.huge since the map opened), and the one before it.
	MissionAt: Source<number>,
	MissionFrom: Source<number>,
	-- When the difficulty was last picked, and what it was before.
	DifficultyAt: Source<number>,
	DifficultyFrom: Source<string>,
	-- Whether this player has the piece of equipment of this data Id (EquipmentController.OwnsPiece): the
	-- armor among the prizes.
	OwnsPiece: (pieceId: number) -> boolean,
	-- When CREATE last went through, and when a press on something locked was refused.
	CreatedAt: Source<number>,
	PartyRefusedAt: Source<number>,
	-- When the light last crossed CREATE (every few seconds while the screen is up).
	PartyCallAt: Source<number>,
	-- The class picked (Classes.Equipped), which is not the one worn while it is switched off live (EquippedClass).
	PickedClass: Source<number>,
	-- The notice at the top (TopNotice): what it says, when it came in, when it was last asked for while up, and when it
	-- went (up while it came in later than it went).
	Notice: Source<TNotice>,
	NoticeAt: Source<number>,
	NoticeAskedAt: Source<number>,
	NoticeGoneAt: Source<number>,
	-- The invite list over the queue: whether it is up and when it last opened or shut; every other player in this
	-- server; what the server answered about each one invited (by user id); and the pad each one stands on (by user id,
	-- none for none), seen from their bodies while the list is up.
	IsInviteOpen: Source<boolean>,
	InviteAt: Source<number>,
	InvitePlayers: Source<{ TInvitePlayer }>,
	InviteResults: Source<{ [number]: TInviteResult }>,
	InviteOnPad: Source<{ [number]: number }>,
	-- This player's Roblox friends online elsewhere (nil until first read), the ones worth inviting first, and each
	-- invite sent to one through Roblox (by user id).
	OnlineFriends: Source<{ TOnlineFriend }?>,
	FriendInvites: Source<{ [number]: TFriendInvite }>,
	-- The party's invite on show (kept while it leaves), when it came in and when it went (-math.huge while it is up),
	-- how it went ("Join", "Decline" or "Lapse"), its whole seconds left, and when the light last crossed JOIN.
	Invitation: Source<TInvitation?>,
	InvitationAt: Source<number>,
	InvitationGoneAt: Source<number>,
	InvitationAnswer: Source<string>,
	InvitationSeconds: Source<number>,
	InvitationCallAt: Source<number>,
	-- UiClock time, written only while a timed gesture runs (the HUD's entrance and rolls).
	Now: Source<number>,
	-- When the HUD's pieces start sliding in.
	EnteredAt: Source<number>,
	-- The level plate rolls from one level-and-share (PrizesCore.LevelPoint) to another, from a moment on (Hud.Rolled).
	XpFrom: Source<number>,
	XpTo: Source<number>,
	XpAt: Source<number>,
	-- The Gems pill's roll.
	GemsFrom: Source<number>,
	GemsTo: Source<number>,
	GemsAt: Source<number>,
	-- Gems the profile holds that a screen is still flying into the pill (the daily rewards' claim): the pill shows that
	-- many fewer until each slice lands, and swells while they land.
	GemsHeld: Source<number>,
	IsGemsFed: Source<boolean>,
	-- When the light last caught the counter's stone (every few seconds while the HUD is up).
	GemGlintAt: Source<number>,
	-- The classes or weapons page is up: the Gems counter stands at the right rather than at the top centre.
	IsGemsDocked: Source<boolean>,
	-- Where the page up wants the docked counter's middle, in its 1920 x 1080.
	GemsDockAt: Source<Vector2>,
	-- XP (percents of a level) the profile holds that a screen is still flying into the level bar (a spin's prize):
	-- the plate rolls toward that much less until each slice lands.
	XpHeld: Source<number>,
	-- Whether today's daily reward waits (the daily screen opens by itself once a visit for it).
	IsDailyReady: Source<boolean>,
	-- Whether anything waits on the daily screen at all (a free spin counts): the top bar's Daily button calls for it.
	IsDailyWaiting: Source<boolean>,
	-- What the HUD's buttons wear (Notice): how many index discoveries and finished orders wait, and whether the Gems
	-- held buy or raise a gun or a class ability; and when the light last crossed the buttons that call for what waits
	-- (every 2.6 s while anything does).
	IndexCount: Source<number>,
	OrdersReady: Source<number>,
	CanUpgradeWeapons: Source<boolean>,
	CanUpgradeClasses: Source<boolean>,
	-- The locker (a cosmetic, an emote) and EQUIPMENT (a piece) have something new not shown yet
	-- (EquipmentController.HasNew): CHARACTER and the tab it is on wear "!".
	HasNewCosmetic: Source<boolean>,
	HasNewPiece: Source<boolean>,
	-- A brew could go in the Mutation Lab now (MutationController.CanBrew): the LAB card wears "!".
	CanBrew: Source<boolean>,
	-- How many level rewards wait to be claimed (LevelRewardsController.ReadyCount): the level plate wears "!".
	LevelsReady: Source<number>,
	CallAt: Source<number>,
	-- When PLAY was last pressed, when the server last found no pad for it, and when the light last crossed it (every few
	-- seconds while the HUD is up).
	PlayAt: Source<number>,
	PlayRefusedAt: Source<number>,
	PlayCallAt: Source<number>,
	-- A screen is up over the lobby (classes, weapons, the index, the daily, settings and codes screens), and when the
	-- last one opened or shut: the HUD steps aside, as those screens stand over its pieces.
	IsCovered: Source<boolean>,
	CoveredAt: Source<number>,
	-- The same, less the daily and codes screens: the level plate stays up over them, as their XP flies into it.
	IsPlateCovered: Source<boolean>,
	PlateCoveredAt: Source<number>,
	-- A screen that takes the whole view is up (the results of a run, a pad), or settings, and when that last changed:
	-- even the Gems counter, which stays up over the shops, steps aside.
	IsBare: Source<boolean>,
	BareAt: Source<number>,
	-- The classes screen: whether it is up, and when it last opened or shut.
	IsClassesOpen: Source<boolean>,
	ClassesToggledAt: Source<number>,
	-- The page on show (its tabs: CLASSES, or EQUIPMENT and COSMETICS, EquipmentController's one page on its two tabs),
	-- when the CLASSES page last came or went for another tab (-math.huge while the screen has been on one page since it
	-- opened), and when any tab was last picked (the tab bar's glide). EQUIPMENT to COSMETICS stamps only the second:
	-- the CLASSES page stays gone.
	ClassesPage: Source<TClassesPage>,
	ClassesPageAt: Source<number>,
	-- The tab the screen was on before ClassesPage, from ClassesPageAt: CLASSES' panels come in again after COSMETICS,
	-- whose panels are not theirs to the px.
	ClassesPageFrom: Source<TClassesPage>,
	ClassesTabAt: Source<number>,
	-- The class on its stage (an EClassesIds id), and when it was picked from the list (-math.huge while the one the
	-- screen opened on is up).
	ShownClass: Source<number>,
	ClassPickedAt: Source<number>,
	-- The ability its info panel shows (an index into the class's abilities, the ultimate after them), and when it
	-- was picked.
	ShownAbility: Source<number>,
	AbilityPickedAt: Source<number>,
	-- Whether the ability on show's description is open (its ?, or the pad's Select).
	IsAbilityHelpOpen: Source<boolean>,
	-- Each class's ability levels by slot, the ultimate last (Classes.Sync), and the Gems the profile holds.
	ClassLevels: Source<{ [number]: { number } }>,
	-- The classes the player owns, by id (Classes.Sync).
	OwnedClasses: Source<{ [number]: boolean }>,
	-- The class worn (Classes.Equipped), and when one was last put on from the screen.
	EquippedClass: Source<number>,
	ClassEquippedAt: Source<number>,
	Gems: Source<number>,
	-- The shards held, by EShardsIds (MutationController.Energy): an ability's last levels ask for some.
	Energy: () -> { [number]: number },
	-- The upgrades asked for and not answered yet, oldest first: each ability's key (Classes.UpgradeKey) and the Gems
	-- it costs. Each granted level's moment its Gems set off from the pill, by key and star: its star lights as they
	-- land (LevelStars). When the last press was refused.
	UpgradeAsks: Source<{ TUpgradeAsk }>,
	UpgradeFlights: Source<{ [string]: { [number]: number } }>,
	UpgradeRefusedAt: Source<number>,
	-- The Gems counter's glyph (Hud.BuildTop), where a level's Gems fly from.
	GemsGlyph: Source<GuiObject?>,
	-- A copy of the player's avatar for its stage, bare (the stage dresses a copy of it as the class on show, in
	-- WornDress), taken each time it opens.
	Avatar: Source<Model?>,
	-- What the avatar wears as saved (EquipmentController.WornDress), nil before it is known: the classes stage dresses
	-- another class's copy in it, with what that class comes with put on (EquipmentCore.ChangeClass).
	WornDress: Source<EquipmentCore.TDress?>,
	-- The equipment page's avatar, dressed as the class worn, and that class (EquipmentController.StageCopy): the
	-- classes stage stands this very one on the class worn, so changing tabs never changes the avatar.
	WornCopy: Source<{ Copy: Model, Class: number }?>,
}

export type TLobbyActions = {
	Play: () -> (),
	Leave: () -> (),
	StartParty: () -> (),
	PickDifficulty: (difficulty: string) -> (),
	-- The page has just shown difficulty `index` (MapsCore.DIFFICULTIES) of its mission unlocking.
	DifficultyShown: (index: number) -> (),
	-- Asks to open the mission on the page with Robux, and the page has just shown it unlocking.
	BuyMission: () -> (),
	MissionShown: () -> (),
	-- Puts a mission on the page (a friend choosing with the host votes for it too), and the next one round (1) or the one
	-- before (-1).
	PickMission: (id: number) -> (),
	StepMission: (step: number) -> (),
	-- A hand has taken hold of the globe.
	GrabMap: (input: InputObject) -> (),
	PickPlayers: (count: number) -> (),
	PickFriendsOnly: (isFriendsOnly: boolean) -> (),
	-- Keeps the clock ticking for a gesture a view starts on its own.
	Stir: (seconds: number) -> (),
	InviteFriends: () -> (),
	-- The host's two buttons by the countdown: +15s, once a party, and START NOW.
	AddTime: () -> (),
	StartNow: () -> (),
	-- The invite list over the map or the queue: open it, shut it, and invite a player from it.
	OpenInvite: () -> (),
	CloseInvite: () -> (),
	InvitePlayer: (userId: number) -> (),
	-- Roblox's invite to one friend online elsewhere.
	InviteFriend: (userId: number) -> (),
	-- JOIN (true) or DECLINE on the party's invite on show.
	AnswerInvitation: (isJoining: boolean) -> (),
	OpenClasses: () -> (),
	OpenWeapons: () -> (),
	OpenOrders: () -> (),
	-- The level rewards, from the level plate.
	OpenLevels: () -> (),
	OpenIndex: () -> (),
	OpenLab: () -> (),
	-- The shop, on a section ("Gems" from the pill's +), or on FEATURED.
	OpenShop: (section: string?) -> (),
	-- The Gems pill's glyph, handed over as it is made: where Gems fly into the pill land.
	MarkGemsGlyph: (glyph: GuiObject) -> (),
	-- The level plate's bar, handed over as it is made: where a spin's XP lands.
	MarkXpBar: (bar: GuiObject) -> (),
	CloseClasses: () -> (),
	PickClassesPage: (page: TClassesPage) -> (),
	PickClass: (classId: number) -> (),
	PickAbility: (index: number) -> (),
	UpgradeAbility: (classId: number, slot: number) -> (),
	-- Wears an owned class.
	EquipClass: (classId: number) -> (),
	-- The class slab's press: wears an owned class, or shows the card of the bundle that gives one not owned.
	GetClass: (classId: number) -> (),
}

return nil
