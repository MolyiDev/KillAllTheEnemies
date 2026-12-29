-- What the HUD's pieces read and what they may ask for. init.luau owns every source and writes them once a frame
-- from the controllers (a source ignores a write of the value it already holds, so a quiet frame redraws nothing);
-- the pieces only read them and call the actions.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local AbilityColumn = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AbilityColumn)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local nearTip = require(script.Parent.Parent.Parent.Utils.nearTip)
local TData = require(ReplicatedStorage.Types.TData)

type Source<T> = vide.Source<T>

-- Where the run is: "Waiting" for the party, "Preparing" a round, "Fighting" one, "Resting" after a boss (from the rest's
-- start until the next countdown, through any extraction), or "Ended".
export type TPhase = "Waiting" | "Preparing" | "Fighting" | "Resting" | "Ended"

-- A key the HUD draws a sticker for: the player's key for an action in one list (KeybindsController.Key), nil while the
-- action has none there.
export type TKey = () -> Enum.KeyCode?

-- The weapon card and the show of a bought upgrade (WeaponUpgrade.Timing).
export type TWeaponUpgrade = {
	-- The step on offer (nil once the last is bought) and the step in hand.
	Offer: Source<GunsCore.TLadderStep?>,
	Held: Source<GunsCore.TLadderStep?>,
	Step: Source<number>,
	-- The Gold on the counter covers the offer.
	CanAfford: Source<boolean>,
	-- UiClock time while the card or the show is moving, math.huge otherwise (every gesture reads as finished). The
	-- weapon's pieces time themselves off this rather than Now, which ticks for every coin that lands.
	Clock: Source<number>,
	-- UiClock time the server confirmed a buy, and where on the screen its gun is held while a show runs (design px), for
	-- what flies there.
	BoughtAt: Source<number>,
	HandAt: Source<UDim2>,
	-- UiClock time of the last ask, the last refusal, and when the offer last became affordable.
	AskedAt: Source<number>,
	DeniedAt: Source<number>,
	ReadyAt: Source<number>,
}

-- The HEALTH card and the show of a bought level (HealthUpgrade.Timing). Stamps are UiClock time.
export type THealthUpgrade = {
	Level: Source<number>,
	-- The Gold the next level costs (nil once the last is bought) and what the last one bought cost.
	Price: Source<number?>,
	Paid: Source<number>,
	-- The Gold on the counter covers the next level.
	CanAfford: Source<boolean>,
	-- UiClock time while the card or the show is moving, math.huge otherwise, as the weapon card's is.
	Clock: Source<number>,
	-- The server confirmed a buy, the bought level lands in the health bar, the last ask, the last refusal, and when
	-- the next level last became affordable.
	BoughtAt: Source<number>,
	LandAt: Source<number>,
	AskedAt: Source<number>,
	DeniedAt: Source<number>,
	ReadyAt: Source<number>,
	-- The middle of the health bar on the screen while a show runs, for what flies to it and what is stamped on it.
	BarAt: Source<UDim2>,
}

-- One of the class's abilities on its card, and its ultimate (the shared AbilityColumn's).
export type TAbilitySlot = AbilityColumn.TAbilitySlot
export type TUltimate = AbilityColumn.TUltimate

-- One player's row on the squad screen.
export type TSquadMember = {
	Name: string,
	UserId: number,
	IsSelf: boolean,
	-- The class they play this run, as its tag reads.
	ClassName: Source<string>,
	Kills: Source<number>,
	Deaths: Source<number>,
	-- Their run Gold. It rolls toward the real amount while the screen is up.
	Cash: Source<number>,
	-- UiClock time their kills and their deaths last went up with the screen up.
	KilledAt: Source<number>,
	DiedAt: Source<number>,
	-- UiClock time they came into a run this client was already in; -math.huge for everyone here before it.
	JoinedAt: Source<number>,
	-- Their relics' cards on their row, in the order found, and the UiClock time their boost (a Red Moon's) ends (0:
	-- none).
	Relics: Source<{ TRelicSlot }>,
	BoostUntil: Source<number>,
}

-- RETURN TO LOBBY on the squad screen, held to leave. Stamps are UiClock time.
export type TLeave = {
	-- How far the hold has filled the button, 0 to 1, in the steps it draws at.
	Fill: Source<number>,
	-- When a press let go before the button filled (it says to hold), and when a full hold sent the player off.
	TappedAt: Source<number>,
	SentAt: Source<number>,
	-- What the button says: "Rest" (RETURN TO LOBBY), "Hold" (HOLD TO LEAVE, while held and a moment after a tap) or
	-- "Sent" (LEAVING).
	Word: Source<string>,
}

-- The results, up while a wiped run is held (Results.luau). Stamps are UiClock time.
export type TResults = {
	IsOpen: Source<boolean>,
	-- When they last went up or came down.
	ToggledAt: Source<number>,
	-- UiClock time while one of their one-off gestures is running (Results.Seconds), math.huge otherwise: every gesture
	-- reads as finished, and a screen at rest redraws nothing for it.
	Clock: Source<number>,
	-- UiClock time for as long as they are up, 0 otherwise, for the few things that never rest (REVIVE's heart, the lights
	-- on the buttons that are bought).
	Beat: Source<number>,
	Wave: Source<number>,
	IsNewBest: Source<boolean>,
	SquadKills: Source<number>,
	-- Whole seconds the run lasted.
	Seconds: Source<number>,
	-- The Gems the run had earned as it ended, and the profile's Gems then (which already held them).
	Gems: Source<number>,
	TotalGems: Source<number>,
	-- The done mission's Gems the squad fell with, which only a pod home pays (0: no mission, or not done).
	MissionLost: Source<number>,
	-- Of the run's Gems, those the Roblox friends in it added (0: none there).
	FriendGems: Source<number>,
	-- What doubling them costs in Robux, 0 with nothing to double or once it is done.
	DoubleRobux: Source<number>,
	-- An ad that pays the doubling can be shown right now.
	CanWatchAd: Source<boolean>,
	-- A copy of the player's own avatar with its arms folded, once there is one.
	Avatar: Source<Model?>,
	-- The Gems a doubling bought here added (0 before one), and when.
	Doubled: Source<number>,
	DoubledAt: Source<number>,
	-- A revive is sold here.
	CanRevive: Source<boolean>,
	-- The countdown to the lobby: whole seconds left, the share of it left in the bar's own pixels, when it last
	-- ticked down, and whether it is waiting for somebody's purchase.
	ReturnIn: Source<number>,
	ReturnShare: Source<number>,
	ReturnTickAt: Source<number>,
	IsReturnHeld: Source<boolean>,
	-- PLAY AGAIN's count, whether the local player is in it, and when it last changed.
	Votes: Source<number>,
	VotesNeeded: Source<number>,
	HasVoted: Source<boolean>,
	VotesAt: Source<number>,
}

-- One blow a bar took (BarJuice): when, where the bar was cut (a share of its length), how much it took (a share of
-- it) and a random number its chips fly by.
export type TBlow = {
	At: Source<number>,
	Cut: Source<number>,
	Bite: Source<number>,
	Seed: Source<number>,
}

-- The Gold counter as Gold.Step drives it. Every stamp is on Clock, the counter's own UiClock, which runs only while
-- one of its gestures moves: coins land through the whole of a fight, and on the HUD's clock they would run every
-- gesture on screen.
export type TWallet = {
	Clock: Source<number>,
	-- How hard Gold is pouring in, 0 to 1: a smoothed rate of landings, never a kick each (UI.md 5j).
	Fed: Source<number>,
	-- How far the light running across the slab while Gold pours in has gone, 0 to 1.
	Light: Source<number>,
	-- Gold landing in a lump (a streak banked, a pack's last coin): when it strikes the counter and how hard, 0 to 1.
	StruckAt: Source<number>,
	StruckSize: Source<number>,
	SpentAt: Source<number>,
	-- The light catching the coin.
	GlintAt: Source<number>,
}

-- A health bar as BarJuice moves it, in the bar's own units: the fill, and the ghost behind it, which is what was
-- just taken or, while IsHealing, what is being given back.
export type TBarTrack = {
	Fill: Source<number>,
	Ghost: Source<number>,
	IsHealing: Source<boolean>,
	-- The last BarJuice.BLOWS blows, a ring, and how many it has taken in all (which slot the next one overwrites).
	Blows: { TBlow },
	Count: number,
	-- The newest blow's, for the flash.
	HitAt: Source<number>,
	HitBite: Source<number>,
	-- The newest heal's: when, how much it gave and up to where, as shares of the bar.
	GivenAt: Source<number>,
	Given: Source<number>,
	GivenTo: Source<number>,
}

-- One line of the boss's damage share: who ("" for nobody), whether it is the local player, the health they took off
-- as a share of its max (sprung toward the truth) and the lead ahead of it (sprung quicker), how lit it is by the hits
-- coming in (0 to 1), and the UiClock time its player came onto it.
export type TShareRow = {
	Name: Source<string>,
	IsSelf: Source<boolean>,
	Share: Source<number>,
	Lead: Source<number>,
	Glow: Source<number>,
	EnteredAt: Source<number>,
	-- A treasure body's line: the loot this player has of it so far (EventsService's cut).
	Cut: Source<number>,
}

-- One piece the boss on the bar drops: its equipment Id, the chance each player has of it, and whether the local
-- player owned it as the boss came on (a piece owned is never dropped again, EquipmentDropsService).
export type TDropRow = {
	Id: number,
	Chance: number,
	IsOwned: boolean,
}

-- The boss's bar (BossBar.luau).
export type TBossBar = {
	-- The boss on the field, or the one whose fall is still playing; "" for none.
	Name: Source<string>,
	-- Its health as a share of its max, moved by BarJuice; and the segments it has lost, thrown whole (only their
	-- blows are used).
	Bar: TBarTrack,
	Breaks: TBarTrack,
	-- The two who have taken the most off it, first then second, and the UiClock time they last traded places.
	Shares: { TShareRow },
	SwappedAt: Source<number>,
	-- UiClock time it came on; the segment it last lost (1 the leftmost) and when; when it fell (-math.huge while it
	-- stands).
	AppearedAt: Source<number>,
	Broken: Source<number>,
	BrokeAt: Source<number>,
	DefeatedAt: Source<number>,
	-- Its shield's guards still standing, of how many it raised (BossController.OnShield); 0 of anything: no shield.
	Guards: Source<number>,
	GuardsTotal: Source<number>,
	-- The way to the next boss while none is up: the kills on it as a share of what it takes, moved by BarJuice; the
	-- segment it last completed and when; when it filled (-math.huge until it has); and how hard the kills are coming
	-- in, 0 to 1.
	Way: TBarTrack,
	Filled: Source<number>,
	FilledAt: Source<number>,
	FullAt: Source<number>,
	Surge: Source<number>,
	-- The pieces it drops, the rarest first (at most BossBar.MOST_DROPS), and the UiClock time each row's piece was
	-- won (-math.huge until it is).
	Drops: Source<{ TDropRow }>,
	DropWonAt: { Source<number> },
	-- A treasure body on the bar in a boss's place (EventsController.Treasure.Bar), nil for a boss: kept through its
	-- fall. Whether it got away (its fall is GOT AWAY, not JACKPOT), the whole seconds left before it digs (-1 while it
	-- digs) and the UiClock time that last changed, and whether it digs; this player's cut of it, counted up, and the
	-- UiClock time it last rose.
	Treasure: Source<TTreasureLook?>,
	-- Another event's body on the bar in a boss's place (the Cursed Totem, EventsController.Totem.Bar), nil for a boss
	-- or a treasure: kept through its fall. Its tag and colour come before Treasure's, which it sets too for its prize.
	Event: Source<TEventLook?>,
	-- A boss in armor (TEnemyBoss.Armor, the Crystal T-Rex): how many of its pieces the ambushes cracked before it came,
	-- nil for a boss with none. Its bar's segments are the pieces, the last one its heart.
	Armor: Source<number?>,
	-- By segment, left to right: the UiClock time its piece of armor cracked (math.huge while it is whole), and how many
	-- segments still stand (BossArmor).
	CrackedAt: { Source<number> },
	Standing: Source<number>,
	Escaped: Source<boolean>,
	Seconds: Source<number>,
	SecondAt: Source<number>,
	IsDigging: Source<boolean>,
	Cut: Source<number>,
	CutAt: Source<number>,
}

-- What the boss bar draws another event's body in: its colour, its tag's word while it stands, and the tag's word once
-- it has fallen, or got away (Escaped).
export type TEventLook = {
	Accent: Color3,
	Tag: string,
	Fallen: string,
	Escaped: string,
}

-- What the boss bar draws a treasure body in: its loot's colour and picture, and that loot's word (GOLD, GEMS).
export type TTreasureLook = {
	Accent: Color3,
	Icon: string,
	Currency: string,
}

-- Being down (DownedController): the title, the plate with the player's own REVIVE, the spectate card.
export type TDown = {
	-- UiClock time, written every frame only while down or just back up: the down's pieces read it instead of Now.
	Clock: Source<number>,
	-- UiClock time the player went down, the squadmate switch, the body starting to be built back, and it showing.
	At: Source<number>,
	SwitchedAt: Source<number>,
	RebuildAt: Source<number>,
	StoodAt: Source<number>,
	IsRebuilding: Source<boolean>,
	-- The squadmate watched ("" for none) and their health.
	Watched: Source<string>,
	WatchedHealth: Source<number>,
	WatchedMax: Source<number>,
	-- How many squadmates stand to be watched (the arrows show only past one).
	Mates: Source<number>,
}

-- A relic lying on the floor (RelicsController.TDrop): what it is, who dropped it, where its prompt stands (its middle)
-- and its half height round it.
export type TRelicNear = { Relic: TData.TRelic, By: string, At: Vector3, Around: number }

-- What a tip says of anything but a relic, and a world thing's tip (Utils/nearTip; Relics.Tip draws a relic's from the
-- relic).
export type TTipInfo = nearTip.TInfo
export type TGoodNear = nearTip.TNear

-- One of a player's relics, a card on their squad row (Relics). Stamps are UiClock time. A card of something else
-- they hold (an upgrade, a one-use ability: HudController's Held) has `Info`, what its tip says; its Relic is then only
-- its look (its Name, Icon and Rarity), never a relic: it has no DROP and no SELL.
export type TRelicSlot = {
	Relic: TData.TRelic,
	Info: TTipInfo?,
	-- What it is when not a relic (itemKinds: "Upgrade", "Ability"): the mark its card wears.
	Kind: string?,
	-- Its copies as they count now (a Red Moon's extra one included).
	Copies: Source<number>,
	-- It landed in the row (its flight over; -math.huge for one held before this client heard of it), a copy last
	-- joined it, and it last did something.
	LandedAt: Source<number>,
	AddedAt: Source<number>,
	FiredAt: Source<number>,
	-- A copy of it was last thrown on the floor.
	DroppedAt: Source<number>,
	-- A recharge (a Turtle Shell's): when it began and how many seconds it runs, 0 for none.
	RechargeAt: Source<number>,
	Recharge: Source<number>,
}

-- The Crusher's panel (CrusherPanel.NewState): the UiClock times it landed and ended (EndedAt before At while it runs),
-- how it ended (-1 while it runs), its charge (0 to 1, in steps), whether it is armed and how much of its time armed is
-- left (1 to 0, in steps), the monsters under its plate and when that last climbed, the slams landed of how many and
-- when the last landed, the monsters the last one crushed, and the Gold and Gems it paid this player, what each showed
-- before and when each last changed.
-- The Crystal Siege's panel (SiegePanel.NewState): the UiClock times it landed and ended (EndedAt before At while it
-- runs), how it ended (-1 while it runs), its health bar's track (a share of its whole), the share of its time left (in
-- whole px of its bar), whether it stands and whether this player mans a turret, whole seconds before its dome bursts,
-- this player's souls, what they showed
-- before and when they last changed, and the prize step they reach (1 Gold up to 5) and when it last climbed.
export type TSiegeState = {
	At: Source<number>,
	EndedAt: Source<number>,
	Outcome: Source<number>,
	Bar: TBarTrack,
	Time: Source<number>,
	IsStanding: Source<boolean>,
	IsMounted: Source<boolean>,
	ShieldLeft: Source<number>,
	Souls: Source<number>,
	SoulsFrom: Source<number>,
	SoulsAt: Source<number>,
	Step: Source<number>,
	StepAt: Source<number>,
}

-- The run's mission (MissionPanel.NewState): its data Id (0 for none) and the UiClock time its plate landed; how many are
-- done and when the last was; whether it is all done and since when; when its stage came and went (EndedAt before At while
-- it is on), and its two bars as they are drawn; and the drill's word on its plate (MissionPanel's EWord) and when it
-- changed.
export type TMissionState = {
	Id: Source<number>,
	GoalAt: Source<number>,
	Done: Source<number>,
	DoneAt: Source<number>,
	IsDone: Source<boolean>,
	FinishedAt: Source<number>,
	At: Source<number>,
	EndedAt: Source<number>,
	Bars: { TBarTrack },
	Word: Source<number>,
	WordAt: Source<number>,
}

-- The wave's last few (EnemiesLeft.NewState): how many are left as drawn, whether it is up, the UiClock times it landed,
-- its count last changed and it went, and whether it went to the last kill (it pops away white) or to anything else.
export type TEnemiesLeftState = {
	Count: Source<number>,
	IsShown: Source<boolean>,
	At: Source<number>,
	CountAt: Source<number>,
	LeftAt: Source<number>,
	IsCleared: Source<boolean>,
}

-- A loan as LoanerController keeps it (its TLoan), what the HUD reads of it: times are the match clock's.
export type TLoan = {
	Gun: TData.TGun,
	HeldAt: number,
	EndsAt: number?,
	EndedAt: number?,
	Why: number?,
}

-- GOOBER's loaners (Loaner.NewState), stepped on a clock of their own. The charge: the UiClock times its card came and
-- the loan ended (EndedAt before At while it is in hand), whether it ran dry, its weapon, what is left (0 to 1), whether
-- it runs and is in its last seconds, and when the last of those was struck; SentAt, when the next one's shape went up
-- for it. Next: the one coming and its wave, whether it is shown and since when (after another ran dry: IsReturn), when
-- another took its place, how awake it is (Loaner's EWake) and since when, and its last knock.
export type TLoanerState = {
	Clock: Source<number>,
	At: Source<number>,
	EndedAt: Source<number>,
	IsDry: Source<boolean>,
	Gun: Source<TData.TGun?>,
	Charge: Source<number>,
	IsRunning: Source<boolean>,
	IsLow: Source<boolean>,
	TickAt: Source<number>,
	SentAt: Source<number>,
	Next: {
		Gun: Source<TData.TGun?>,
		Wave: Source<number>,
		IsShown: Source<boolean>,
		At: Source<number>,
		IsReturn: Source<boolean>,
		SwappedAt: Source<number>,
		Wake: Source<number>,
		WokeAt: Source<number>,
		KnockAt: Source<number>,
	},
}

export type TCrusherState = {
	At: Source<number>,
	EndedAt: Source<number>,
	Outcome: Source<number>,
	Charge: Source<number>,
	IsArmed: Source<boolean>,
	ArmedLeft: Source<number>,
	Count: Source<number>,
	CountAt: Source<number>,
	Slams: Source<number>,
	SlamsTotal: Source<number>,
	SlamAt: Source<number>,
	LastCount: Source<number>,
	Gold: Source<number>,
	GoldFrom: Source<number>,
	GoldAt: Source<number>,
	Gems: Source<number>,
	GemsFrom: Source<number>,
	GemsAt: Source<number>,
}

-- How a bar's numbers move, in its own units (health, or a share). Plain values, stepped by BarJuice.Step.
export type TChase = {
	Fill: number,
	FillVelocity: number,
	Ghost: number,
	GhostVelocity: number,
	Target: number,
	HoldUntil: number,
	IsHealing: boolean,
}

-- One squadmate's bar over their head (Teammates): whose it is and the body it stands over, their health moved by
-- BarJuice, the max drawn and the one it grows to from GrowsFrom as a HEALTH they bought lands (at LandAt), and the UiClock
-- times it last came up and went.
export type TMate = {
	Player: Player,
	Body: Model,
	Head: BasePart,
	Chase: TChase,
	Max: Source<number>,
	MaxHealth: Source<number>,
	GrowsFrom: number,
	LandAt: Source<number>,
	Track: TBarTrack,
	ShownAt: Source<number>,
	HiddenAt: Source<number>,
	-- Whether their head is near enough and on the screen: nothing of the bar is worked out while it is not.
	IsInView: Source<boolean>,
}

-- The squadmates with a body, and the bars' own UiClock clock, run (Stir) only while one of them moves: a squadmate's
-- blow never redraws what reads the HUD's Now.
export type TMates = {
	List: Source<{ TMate }>,
	Clock: Source<number>,
	Stir: (untilAt: number) -> (),
}

export type THudState = {
	Scale: Source<number>,
	-- How far the top bar's right icons (Settings) reach in from the HUD's right edge, in its 1080 px. They keep their
	-- own size while the HUD scales, so on a phone they stand where SKIP WAVE's block was drawn.
	TopbarRight: Source<number>,
	-- Where its left icons (SQUAD, the admin panel's) end, from the HUD's left edge, in the same px.
	TopbarLeft: Source<number>,
	-- The screen's width in the HUD's design px, 0 before it is measured.
	ScreenWidth: Source<number>,
	-- UiClock time, written only in frames where something is moving (init's motion window), so a quiet HUD redraws
	-- nothing. Every timed gesture reads it against one of the *At stamps below.
	Now: Source<number>,
	-- UiClock time, written every frame only while something breathes (a prompted item, a full ultimate, a player's bar
	-- low on health: init's updateFrame lists them). Their breathing reads it instead of Now, so the fifty-odd gestures on Now do not rerun every frame of a long prompt.
	Breath: Source<number>,

	Phase: Source<TPhase>,
	Round: Source<number>,
	-- UiClock time the phase last changed, and the phase before it.
	PhaseAt: Source<number>,
	PreviousPhase: Source<TPhase>,
	Countdown: Source<number>,
	-- UiClock time of the countdown's last tick down.
	CountdownAt: Source<number>,
	-- The rest (RestController): its choices still open (its timer running or paused), whether the host has paused it,
	-- and the UiClock time it closed.
	IsRestOpen: Source<boolean>,
	-- A giant has fallen (RestController.IsFalling) and no countdown has begun since.
	IsGiantDown: Source<boolean>,
	IsRestPaused: Source<boolean>,
	RestClosedAt: Source<number>,
	Votes: Source<number>,
	VotesNeeded: Source<number>,
	-- The wave being fought has run long enough to be skipped by vote.
	CanSkip: Source<boolean>,
	-- How far SKIP WAVE's cooldown has run (0 to 1, over the countdown and the wave's opening seconds), and the
	-- UiClock time it opened.
	SkipProgress: Source<number>,
	SkipOpenedAt: Source<number>,
	-- When the view last went into first person or out of it (the view button's picture swapping).
	ViewSwappedAt: Source<number>,
	VotesAt: Source<number>,
	IsAutoSkip: Source<boolean>,

	Boss: TBossBar,
	-- The next boss, its picture (an EIcons name) and which boss of the run it is.
	NextBossName: Source<string>,
	NextBossIcon: Source<string>,
	NextBossNumber: Source<number>,

	Gold: Source<number>,
	-- The counter rolls toward Gold rather than jumping (GDD 17).
	GoldShown: Source<number>,
	-- When a purchase was last refused for want of Gold (Wallet's clock).
	GoldDeniedAt: Source<number>,
	-- The Gold counter's life (Gold.Step).
	Wallet: TWallet,

	Health: Source<number>,
	MaxHealth: Source<number>,
	-- What the health bar draws: Health and MaxHealth, but for the moments a bought HEALTH level is still on its way
	-- to the bar, when both are held back by it and then walked up together (the bar's length is its max).
	BarHealth: Source<number>,
	BarMax: Source<number>,
	-- BarHealth as the bar moves it, in health.
	HealthTrack: TBarTrack,
	IsDown: Source<boolean>,
	-- The local character's head, for the health over it, and whether the camera is inside it.
	Head: Source<BasePart?>,
	IsFirstPerson: Source<boolean>,
	Mates: TMates,
	-- The screen edge (GDD 9): a hit flashes it red, low health holds a little red, a wave done flashes it green.
	Vignette: Source<number>,
	VignetteColor: Source<Color3>,
	-- The shock of going down, 0 to 1 (DownedController.Shock): the screen dimmed under the HUD.
	Shock: Source<number>,

	-- Everyone in the run, the local player first.
	Squad: Source<{ TSquadMember }>,
	IsSquadOpen: Source<boolean>,
	SquadToggledAt: Source<number>,
	-- The squad screen offers INVITE: Roblox lets this player invite, the run is on and there is room in it.
	CanInvite: Source<boolean>,
	-- UiClock time an invite was last sent from it.
	InvitedAt: Source<number>,
	Leave: TLeave,
	-- Whole seconds since the run began.
	RunSeconds: Source<number>,

	-- Which buy-all item the moment calls for, the only one on the screen: "Revive" with a squadmate down (HEAL ALL as
	-- REVIVE ALL), then "Heal" at low health, then "Nuke" over a big crowd, "" for none.
	AskedItem: Source<"" | "Revive" | "Nuke" | "Heal">,

	-- The squad item last used, for its banner: "Nuke", "Heal" or "" before any, who used it, the bodies a nuke
	-- kills (an event's first count: its kills or Gold), its second count (an event's Gems, or Gold after kills), and
	-- when.
	Announce: {
		Kind: Source<string>,
		Name: Source<string>,
		Count: Source<number>,
		Second: Source<number>,
		-- When it lands: a banner born out of an event's bar (FromBar) is stamped ahead, at the end of its flight.
		At: Source<number>,
		-- When it flew into an event's bar (Announce.FlyIntoBar; before At for none).
		LeftAt: Source<number>,
		FromBar: Source<boolean>,
	},

	-- The treasure hunt's panel (HuntPanel, from EventsController.Hunt.Bar): the UiClock times it landed and ended
	-- (EndedAt before At while it runs), how it ended (-1 while it runs), its chests and how many are found and when the
	-- last was, the dirt piles left and when one was last dug out, its whole seconds left and when the last ticked.
	Hunt: {
		At: Source<number>,
		EndedAt: Source<number>,
		Outcome: Source<number>,
		Chests: Source<number>,
		Found: Source<number>,
		FoundAt: Source<number>,
		Left: Source<number>,
		DugAt: Source<number>,
		Seconds: Source<number>,
		TickAt: Source<number>,
	},

	-- The Gem Drill's panel (DrillPanel, from EventsController.Drill.Bar): the UiClock times it landed and ended
	-- (EndedAt before At while it runs), how it ended (-1 while it runs), how deep it is (0 to 1, in whole px of its
	-- bar), its health bar's track (a share of its whole), the part its bar over it rides (nil while none) and the
	-- UiClock times that bar was last shown and hidden (up while shown is the later), whether it is jammed, the veins struck and when the last was, and the Gems and Gold it paid this
	-- player, what each showed before and when each last changed.
	Drill: {
		At: Source<number>,
		EndedAt: Source<number>,
		Outcome: Source<number>,
		Depth: Source<number>,
		Bar: TBarTrack,
		Heart: Source<BasePart?>,
		HealthShownAt: Source<number>,
		HealthHiddenAt: Source<number>,
		IsJammed: Source<boolean>,
		IsRushed: Source<boolean>,
		Struck: Source<number>,
		StruckAt: Source<number>,
		Gems: Source<number>,
		GemsFrom: Source<number>,
		GemsAt: Source<number>,
		Gold: Source<number>,
		GoldFrom: Source<number>,
		GoldAt: Source<number>,
	},

	-- The Crusher's panel (CrusherPanel, from EventsController.Crusher.Bar).
	Crusher: TCrusherState,
	-- The Crystal Siege's panel (SiegePanel, from EventsController.Siege.Bar).
	Siege: TSiegeState,
	-- The run's mission (MissionPanel, from MissionsController).
	Mission: TMissionState,
	-- The wave's last few under the middle (EnemiesLeft, from MatchController.Remaining).
	EnemiesLeft: TEnemiesLeftState,
	-- GOOBER's loaners (Loaner, from LoanerController).
	Loaner: TLoanerState,

	-- The Boulder Run's panel (BoulderPanel, from EventsController.Boulder.Bar): the UiClock times it landed and ended
	-- (EndedAt before At while it runs), how it ended (-1 while it runs), who it hunts (a name, "" for nobody) and
	-- whether that is this player and since when, whether a slam has it stunned and since when, the seconds before it
	-- cracks, its size step and when it last grew, and the monsters it flattened, what that showed before and when it
	-- changed.
	Boulder: {
		At: Source<number>,
		EndedAt: Source<number>,
		Outcome: Source<number>,
		Target: Source<string>,
		IsHunted: Source<boolean>,
		HuntedAt: Source<number>,
		IsStunned: Source<boolean>,
		StunnedAt: Source<number>,
		Left: Source<number>,
		Steps: Source<number>,
		GrewAt: Source<number>,
		Kills: Source<number>,
		KillsFrom: Source<number>,
		KillsAt: Source<number>,
	},

	-- The Hot Potato's panel and its mark over the bomb (PotatoPanel, from EventsController.Potato.Bar): the UiClock
	-- times it landed and ended (EndedAt before At while it runs), how it ended (-1 while it runs), whether it is still
	-- falling, its holder's name and whether that is this player, how many times it was passed and when last, when it
	-- last beeped, how hot it is (0 to 1, on to 2 in its last moment, in whole steps), the bomb's heart (nil while none),
	-- and the monsters its blast took, what that showed before and when it changed.
	Potato: {
		At: Source<number>,
		EndedAt: Source<number>,
		Outcome: Source<number>,
		IsFalling: Source<boolean>,
		Holder: Source<string>,
		IsSelfHolder: Source<boolean>,
		Passes: Source<number>,
		PassedAt: Source<number>,
		BeepAt: Source<number>,
		Heat: Source<number>,
		Bomb: Source<BasePart?>,
		Kills: Source<number>,
		KillsFrom: Source<number>,
		KillsAt: Source<number>,
	},

	-- The meteor shower's panel (MeteorPanel, from EventsController.Meteor.Bar): the UiClock times it landed and ended
	-- (EndedAt before At while it runs), how it ended (-1 while it runs), its meteors and how many are down and when
	-- the last came down, when a crystal was last mined out and last burst, the Gold this player mined from it, what it
	-- showed before and when it last changed, and its crystals' places (how many, and each one's state as
	-- EventsController.Meteor.ESlot and when it changed, how far it is mined and when it was last chipped, and the
	-- share of its fuse left). IsRain: it comes off a rock roof, crystals and no meteors.
	Meteor: {
		IsRain: Source<boolean>,
		At: Source<number>,
		EndedAt: Source<number>,
		Outcome: Source<number>,
		Meteors: Source<number>,
		Landed: Source<number>,
		LandedAt: Source<number>,
		MinedAt: Source<number>,
		LostAt: Source<number>,
		Gold: Source<number>,
		GoldFrom: Source<number>,
		GoldAt: Source<number>,
		Crystals: Source<number>,
		Slots: {
			{
				State: Source<number>,
				At: Source<number>,
				Stage: Source<number>,
				StepAt: Source<number>,
				Fuse: Source<number>,
			}
		},
	},

	-- The Gold pack the local player last bought: its Gold and the UiClock time it arrived (Gold's strike,
	-- the pack's slab in Upgrades).
	GoldPack: {
		Amount: Source<number>,
		At: Source<number>,
	},

	-- The order on the notice card (OrderToast): its Id (0 while none is up) and board (OrdersCore.BoardIndex), the
	-- UiClock time it came up, how long it stays past its stamp, and its own clock, written only while it is up.
	-- The local player's relics (Relics; their cards are on their squad row): the relic last thrown on the floor and
	-- when, the relic lying on the floor whose GRAB prompt is up (nil: none), and the clock every relic card's gesture
	-- runs off, written only while one moves.
	Relics: {
		Dropped: Source<TData.TRelic?>,
		DroppedAt: Source<number>,
		Near: Source<TRelicNear?>,
		-- A stall's good whose BUY prompt is up (nil: none): its tip stands over it as a floor relic's does.
		NearGood: Source<TGoodNear?>,
		Clock: Source<number>,
	},

	-- The announcement under the crosshair (Toast), one at a time: what it tells ("New", "Copy" or "Dropped" for a
	-- relic, "Good" for an upgrade or an ability bought at the stall (its slot has Info), "Weapon" for a weapon upgrade bought, "GunReady" and
	-- "UltReady" for what can be used now: ReadyTag draws those), the relic card and copies it tells of, the UiClock time it came, how
	-- long it stays (less with more waiting behind it) and takes to leave (less when a weapon upgrade cuts it short),
	-- and its own clock, written only while one is up.
	Toast: {
		Kind: Source<string>,
		Relic: Source<TRelicSlot?>,
		-- The weapon a black market toast tells of (a gun data Id), 0 for none.
		Gun: Source<number>,
		Copies: Source<number>,
		At: Source<number>,
		Hold: Source<number>,
		Out: Source<number>,
		Clock: Source<number>,
	},

	Order: {
		Id: Source<number>,
		Board: Source<number>,
		At: Source<number>,
		Hold: Source<number>,
		Clock: Source<number>,
	},

	Weapon: TWeaponUpgrade,
	Vital: THealthUpgrade,
	-- The class's abilities, in slot order, and its ultimate; and the class they are (its id), set after their names,
	-- kinds and colours are rewritten, so what draws those draws them again.
	Abilities: { TAbilitySlot },
	-- The trader robot's sell corner: the rest's wave while the local player stands in it (0 out of it), and what SELL
	-- presses with a relic.
	Sell: {
		Round: Source<number>,
		Press: (relicId: number) -> (),
		HasOpened: boolean,
	},
	-- The bought abilities' row (AbilityController.Charges): the abilities bought at the stall in its order (the
	-- newest last) and the copies stacked in each, when one last came in, the slot it went to and where from on the
	-- screen (design px; nil: nowhere) and how big its model stood there (its longest side, design px; nil: it had none), the last cast, when and from which slot, and the last press refused and on which.
	Charges: {
		Abilities: Source<{ TData.TAbility }>,
		Counts: Source<{ number }>,
		GotAt: Source<number>,
		GotIndex: Source<number>,
		From: Source<UDim2?>,
		FromSize: Source<number?>,
		UsedAt: Source<number>,
		UsedIndex: Source<number>,
		Used: Source<TData.TAbility?>,
		DeniedAt: Source<number>,
		DeniedIndex: Source<number>,
	},
	Ultimate: TUltimate,
	ClassId: Source<number>,

	-- The results' revive (EProducts.Revive) and the one during a run (EProducts.QuickRevive) are on sale.
	CanRevive: boolean,
	CanQuickRevive: boolean,
	Down: TDown,
	-- The squadmates down, for a player standing (the chips by the boss strip, and HEAL ALL as REVIVE ALL).
	Downed: Source<{ Player }>,
	-- The bindings the HUD draws caps for, the player's own.
	Keys: { Skip: TKey, Upgrade: TKey, Health: TKey, Charges: { TKey } },
	-- The same on a pad.
	PadKeys: {
		Skip: TKey,
		AutoSkip: TKey,
		Upgrade: TKey,
		Health: TKey,
		Charges: { TKey },
	},

	Results: TResults,
}

export type TActions = {
	VoteStart: () -> (),
	ToggleAutoSkip: () -> (),
	-- The view button (touch): into first person or back out.
	ToggleView: () -> (),
	UpgradeWeapon: () -> (),
	UpgradeHealth: () -> (),
	CastAbility: (slot: number) -> (),
	-- The bought ability in a slot after the gun's (1 beside it), where the crosshair is.
	CastCharge: (index: number) -> (),
	Revive: () -> (),
	-- While down: watch the next squadmate (1) or the one before (-1). During a run: buy their own revive.
	Spectate: (step: number) -> (),
	QuickRevive: () -> (),
	BuyProduct: (productId: number) -> (),
	CloseSquad: () -> (),
	-- The squad screen's INVITE: Roblox's invite screen, into this run.
	InviteFriend: () -> (),
	-- RETURN TO LOBBY is held down or let go.
	HoldLeave: (isHeld: boolean) -> (),
	-- The squad screen's DROP: one copy of the local player's relic thrown on the floor.
	DropRelic: (relicId: number) -> (),
	-- The results' buttons: vote to start over, leave now, buy the doubling, or watch an ad for it.
	WatchAd: () -> (),
	PlayAgain: () -> (),
	LeaveToLobby: () -> (),
	DoubleGems: () -> (),
}

return nil
