-- The saved profile. Run state (Gold, run upgrades) is never in here: it lives in the match server's
-- memory and is gone when the run ends.

-- Highest round per map and party category ("Baseplate:Solo", "Baseplate:Squad").
export type TRecord = {
	HighestReached: number,
	HighestCompleted: number,
	-- The longest run, in seconds of the match clock. Nil until a run on it ended.
	BestSeconds: number?,
	-- The most kills of this player's own, and the most Gems (a doubling bought on the results included), in one run.
	-- Nil until a run on it ended.
	BestKills: number?,
	BestGems: number?,
	-- The best kills and wave of runs nothing was bought in with Robux, what the leaderboards are posted from
	-- (LeaderboardsCore.BoardBests). Nil in a record no run has raised since they were added: its BestKills and
	-- HighestReached are.
	BoardKills: number?,
	BoardWave: number?,
}

-- One of the squad in the last run, as the lobby stands them over its results.
export type TMatchMember = {
	UserId: number,
	-- The username, never the display name.
	Name: string,
	ClassId: number,
	Kills: number,
	-- What they wore (EquipmentCore.PackDress), for their avatar on the results' stage. Nil in a run saved before it
	-- was added, or when their profile was not open: the avatar stands in its own clothes.
	Dress: { number }?,
}

-- The last run this player played, written by the Game place as it ends or as they leave it, and shown in the lobby
-- (Lobby Entering) until they press LOBBY. The bests are as the run began, so the screen can tell a new one; Xp is
-- in percents of a level, as the profile's, and what the run earned is by source.
export type TMatchRecord = {
	MapName: string,
	Wave: number,
	BestWaveBefore: number,
	Seconds: number,
	BestSecondsBefore: number,
	Gems: number,
	-- Nil in a run saved before they were added: the screen shows this run as the best and stamps no NEW BEST.
	BestGemsBefore: number?,
	-- Its Gems have been doubled, or the doubling bought for them paid in the lobby (UndeliveredService).
	IsDoubled: boolean?,
	Kills: number,
	BestKillsBefore: number?,
	SquadKills: number,
	LevelBefore: number,
	XpBefore: number,
	XpWaves: number,
	XpBosses: number,
	Squad: { TMatchMember },
	-- Something was bought with Robux in the run (PurchasesService.HasSoldForRun): from then on it counted on no
	-- leaderboard, which the lobby's results say. Nil for none.
	WasBought: boolean?,
	-- The tutorial's run, which sets no record and pays nothing: the run Gold earned in it. Nil for any other run.
	TutorialGold: number?,
}

-- Lifetime figures, shown on the head tags. Trophies are runs that set a new best wave on their map.
export type TStats = {
	Deaths: number,
	Trophies: number,
}

-- One enemy type in the index: how many this player has killed, and whether the lobby has yet to show it found (its
-- reveal plays once, the next time its card is on screen).
export type TIndexEntry = {
	Kills: number,
	IsNew: boolean?,
}

-- One of a run's events in the index: how many times it came in a run this player was in, how many of those it paid
-- them as it ended (completed; nil is none), and whether the lobby has yet to show it met (its reveal plays once, the
-- next time its card is on screen).
export type TEventEntry = {
	Met: number,
	Completed: number?,
	IsNew: boolean?,
}

-- One relic in the index: how many times this player has found it in a run, and whether the lobby has yet to show it
-- found (its reveal plays once, the next time its card is on screen).
export type TRelicEntry = {
	Found: number,
	IsNew: boolean?,
}

-- One passive (a run upgrade, Data/Upgrades) in the index: how many of its cards this player has taken in runs (picked at
-- the upgrade pod or bought at the stall), and whether the lobby has yet to show it found.
export type TPassiveEntry = {
	Found: number,
	IsNew: boolean?,
}

-- The daily rewards' streak (DailyRewardsCore): the last day of the cycle claimed (1 to 28) and the UTC day it was
-- claimed on.
export type TDaily = {
	Day: number,
	LastDay: number,
}

-- The gift for coming back (ComebackCore): the last UTC day they were seen in the lobby, the day the gift was last
-- taken (nil: never), and whether one is owed and not taken yet.
export type TComeback = {
	LastSeen: number,
	LastGift: number?,
	IsOwed: boolean?,
}

-- One board of orders (OrdersCore): the period it was dealt for (a UTC day, or a UTC week from Monday), and its orders
-- by Name with how far each has got and whether it is finished (Claimed: its prizes went to Waiting then), in the
-- same order. Seen is each order's progress the last time its player looked at the board in the lobby (nil until the
-- first look): the screen replays what happened since.
export type TOrderBoard = {
	Period: number,
	Names: { string },
	Progress: { number },
	Claimed: { boolean },
	Seen: { number }?,
}

-- What an order or an achievement (its Name) paid and its player has still to get by looking at its tab of ORDERS: the
-- prizes as they were when it was finished. Period: the board an order was on; one from an earlier board waits on as
-- well, its later ones joined to it (Times: how many, nil for one). Title: the one the achievement gives (TitlesCore),
-- theirs with the rest. IsGiven: finished by a console command.
export type TWaitingPrize = {
	Name: string,
	Prizes: { { Kind: string, Amount: number?, Name: string? } },
	Period: number?,
	Times: number?,
	Title: string?,
	IsGiven: boolean?,
}

-- The daily spins (SpinsCore): the UTC day the free ones were last used on and how many of them, and the extra spins
-- bought and not used yet.
-- One action's two key slots (KeybindsCore.TBinding).
export type TKeybind = { Primary: number, Alt: number }

export type TSpins = {
	Day: number,
	Used: number,
	Bought: number,
}

-- A cosmetic box's counts (BoxesCore): how many were opened, how full the bar to a sure Legendary is, and the
-- Legendaries it gave since the last sure Mythic.
export type TBoxSave = {
	Openings: number,
	Fill: number,
	Stars: number,
}

-- The BOX SNACKS held (BoxesCore), each an opening of any box. Those paid for are counted apart: where paid random items
-- are restricted only the free ones open a box.
export type TSnacks = {
	Free: number,
	Bought: number,
}

-- A saved look (the cosmetics locker's OUTFITS): what each look slot draws and how each of those looks is painted and
-- adjusted, as TEquipmentSave keeps them. Never the class.
export type TOutfit = {
	Looks: { [string]: string },
	Colors: { [string]: { string } }?,
	Adjust: { [string]: { number } }?,
}

-- The equipment (EquipmentCore), by data Name. Owned: each piece got, true (an EarlyUnlock piece is everybody's and
-- never in it). Equipped: slot ("Head", "Torso", "Legs", "Accessory") -> Name, or "" for a slot emptied by hand; a slot
-- never picked holds its EarlyUnlock piece. What is drawn is apart from what counts: Looks, each look slot
-- (EquipmentCore.LOOK_SLOTS) -> the Name of the look it draws (an owned piece's own or an owned cosmetic's), "" for
-- none; a slot never set draws what EquipmentCore.FOLLOWS says (the piece its place holds, so a new player sees what
-- they wear) or nothing. CosmeticsOwned: cosmetic Name -> true. CosmeticsHeldUntil: a cosmetic owned only for a while
-- (a champion's crown or aura, TCosmetic.Leaderboard) -> the os.time() it is kept until. New: each piece and cosmetic
-- given and not shown by the classes screen yet, true; what a class comes with is never in it. The optional ones are nil
-- until first written.
export type TEquipmentSave = {
	Owned: { [string]: boolean },
	Equipped: { [string]: string },
	Looks: { [string]: string }?,
	CosmeticsOwned: { [string]: boolean }?,
	CosmeticsHeldUntil: { [string]: number }?,
	New: { [string]: boolean }?,
	-- How each repainted look worn is painted, by its Name: a paint code a slot in order (ColorsCore.Encode), "" for the
	-- slot's own colour. A look taken off forgets its paint (EquipmentCore.Wear).
	Colors: { [string]: { string } }?,
	-- How each moved look sits, by its Name: EquipmentCore.ADJUSTS' values in order, each -100 to 100.
	Adjust: { [string]: { number } }?,
	-- The saved looks, by their slot (EquipmentCore.IsOutfitOpen).
	Outfits: { [string]: TOutfit }?,
	-- Outfit slots bought (EProducts.OutfitSlot), on top of EquipmentCore.FREE_OUTFITS, and those opened by levels
	-- (EquipmentCore.REWARD_OUTFITS).
	OutfitSlots: number?,
	OutfitRewards: number?,
	-- GOOBER's lesson on a boss's piece (EquipmentCore.GuideOf): "Given" once his prize is, "Done" once it is over or skipped,
	-- nil before it.
	Guide: string?,
}

-- One potion brewed and not used up (PotionsCore): its recipe by data Name, its rarity by ERarities key, and the
-- matches it has still to give. Id is the profile's own count (TMutation.NextId), so two of one recipe are told apart.
export type TPotion = {
	Id: number,
	Name: string,
	Rarity: string,
	Matches: number,
}

-- A recipe brewed at least once: how many times, and whether the index has yet to show it found.
export type TPotionFound = {
	Brewed: number,
	IsNew: boolean?,
}

-- The Mutation Lab (PotionsCore). Energy: the shards held, by shard type Name (Data/Shards). Equipped: potion Ids in slot order, never more
-- than the slots open. BrewDay / BrewsUsed: the UTC day brews were last used on and how many. Found: by recipe Name.
-- HasGemSlot: the slot a level's reward opens (PotionsCore.SLOT_LEVEL; sold for Gems until 2026-12-29). BrewsBought:
-- brews bought with Robux and not used yet (nil for none, so adding it needed no store wipe); the day's free ones go
-- first. BagSlots: the bag's slots bought on top of PotionsCore.BAG_FREE (nil for none, so adding it needed no store
-- wipe). Guide: GOOBER's taught first brew (PotionsCore.FIRST): "Given" once its shards are, "Done" once it is over or
-- skipped (nil before it).
export type TMutation = {
	Energy: { [string]: number },
	Potions: { TPotion },
	Equipped: { number },
	NextId: number,
	BrewDay: number,
	BrewsUsed: number,
	Found: { [string]: TPotionFound },
	HasGemSlot: boolean,
	BrewsBought: number?,
	BagSlots: number?,
	Guide: string?,
}

-- The emotes (EmotesCore), by data Name. Which are owned is worked out from the rest of the profile, never kept, but for
-- one given by hand (Granted). Layout: the wheel's slot ("1" on, clockwise from the top) -> Name, "" for a slot emptied by
-- hand; a slot never set holds EmotesCore.DEFAULT's. Bought: the slots bought or opened by a level, by the same number.
-- Seen: each owned one the locker has shown (an owned one not in it is NEW). Told: each owned one the lobby's toast has
-- told of, once.
export type TEmotesSave = {
	Layout: { [string]: string }?,
	Bought: { [string]: boolean }?,
	Seen: { [string]: boolean }?,
	Told: { [string]: boolean }?,
	Granted: { [string]: boolean }?,
}

-- The titles (TitlesCore), by Name: TProfile.Titles.
export type TTitles = {
	Worn: string?,
	Seen: { [string]: boolean }?,
	Toasted: { [string]: boolean }?,
	Granted: { [string]: boolean }?,
}

-- One shop offer's free trial (TrialsCore), by the offer's Name: never two of one offer. StartedAt and EndsAt: os.time()
-- it began and ends. IsOver: ended before EndsAt (bought: IsBought, or the console's `trials end`). IsAsked: its end's
-- question was answered, or needs none (bought).
export type TTrial = {
	StartedAt: number,
	EndsAt: number,
	IsOver: boolean?,
	IsBought: boolean?,
	IsAsked: boolean?,
}

-- One stay on one server (VisitsCore, VisitsService). At: the os.time() their save opened. Place: "Lobby", "Game",
-- "Tutorial" or "AFK". Seconds: how long, as last written. Log: what they did, each line its time and words. Skipped:
-- lines let go from the middle. LoadSeconds: from the join to their loading screen lifting (nil: it never did). End: why
-- they left (VisitsCore.CauseOf; nil while they are there, or when the server crashed). Last: how they were just then.
export type TStay = {
	At: number,
	Place: string,
	Seconds: number,
	Log: { string },
	Skipped: number?,
	Device: string?,
	LoadSeconds: number?,
	-- Their frame rate wave by wave, "1:58 2:55", a "/" between runs (VisitsCore.AddFps).
	Fps: string?,
	-- For a stay that goes on with a visit (VisitsCore.GoOn), nil in a visit's first: the At of that first one, and the
	-- seconds played before this stay, the AFK world's left out.
	VisitAt: number?,
	PlayedBefore: number?,
	End: string?,
	Last: string?,
}

export type TInviteGift = {
	IsPaid: boolean,
	Declines: number,
}

-- A gift paid for: its receipt id, the offer's Name, and who gets it (their display name nil when Roblox would not say).
export type TGiftOut = { Id: string, Offer: string, UserId: number, Name: string? }

export type TProfile = {
	Version: number,
	Gems: number,
	Xp: number,
	Level: number,
	OwnedClasses: { number },
	SelectedClass: number,
	-- The guns (LoadoutCore), by data Name. Owned: Name -> level (1 to LoadoutCore.MAX_LEVEL); a starter is only in it
	-- once upgraded. Equipped: tier ("1".."4") -> Name; a tier never picked holds its starter. Shown: the owned gun worn
	-- on the back (BackGunService), nil for none, so adding it needed no store wipe. Skins: gun Name -> the Name of
	-- the skin it is held in (TData.TGunSkin; none for the gun's own look). SkinsOwned: gun Name -> skin Name -> true.
	-- HasGold: a donor of DonationsCore.GOLD_ROBUX, who owns every gun's gold skin. All nil until the first is got or
	-- picked, so adding them needed none either. Paints: gun Name -> a code a colour slot (GunPaintCore, ColorsCore.Encode),
	-- nil until the first gun is painted.
	Loadout: {
		Owned: { [string]: number },
		Equipped: { [string]: string },
		Shown: string?,
		Skins: { [string]: string }?,
		SkinsOwned: { [string]: { [string]: boolean } }?,
		HasGold: boolean?,
		Paints: { [string]: { string } }?,
	},
	-- The class abilities' levels (AbilitiesCore), by "Class.Ability" Name (2 to AbilitiesCore.MAX_LEVEL); an ability
	-- is only in it once upgraded, or given past level 1 with its class (AbilitiesCore.GiveClass). Nil until then, so
	-- adding it needed no store wipe.
	AbilityLevels: { [string]: number }?,
	-- Nil until the first piece is got, equipped or hidden, so adding it needed no store wipe.
	Equipment: TEquipmentSave?,
	-- Nil until the wheel is first changed or an emote seen, so adding it needed no store wipe.
	Emotes: TEmotesSave?,
	-- The daily and weekly order boards (OrdersCore). Each is nil until its first write, and a board from a past period
	-- is dealt again on the next one, so the default stays {}.
	Orders: {
		Daily: TOrderBoard?,
		Weekly: TOrderBoard?,
	},
	-- Nil until the first claim, so adding it needed no store wipe.
	Daily: TDaily?,
	-- Nil until the first lobby since it was added, so adding it needed no store wipe.
	Comeback: TComeback?,
	-- Nil until the first spin or purchase, so adding it needed no store wipe.
	Spins: TSpins?,
	-- The cosmetic boxes, by data Name (Data/Boxes): a box is only in it once opened. Nil until the player first loads
	-- with a box in the game, which is when their free snack is given, so adding it needed no store wipe.
	Boxes: { [string]: TBoxSave }?,
	-- Nil until the first snack, so adding it needed no store wipe.
	Snacks: TSnacks?,
	-- The level rewards (LevelRewardsCore): the last level claimed on the free row and on the premium row (claims go in
	-- order). Nil until the first claim, so adding it needed no store wipe.
	LevelRewards: { Free: number, Premium: number }?,
	-- Nil until a run has ended and again once its results were seen, so adding it needed no store wipe.
	LastMatch: TMatchRecord?,
	-- Nil until the first death or trophy, so adding it needed no store wipe.
	Stats: TStats?,
	-- The enemies discovered, by data Name: a type is discovered the first time a squad this player is in kills one.
	-- Nil until the first, so adding it needed no store wipe.
	Index: { [string]: TIndexEntry }?,
	-- The run's events met, by data Name (Data/Events): one is met the first time it comes in a run this player is in.
	-- Nil until the first, so adding it needed no store wipe.
	Events: { [string]: TEventEntry }?,
	-- The relics found, by data Name (Data/Relics): one is found each time a run gives it to this player. Nil until the
	-- first, so adding it needed no store wipe.
	Relics: { [string]: TRelicEntry }?,
	-- The passives found, by data Name (Data/Upgrades): one is found each time a run gives this player a card of it.
	-- Nil until the first, so adding it needed no store wipe.
	Passives: { [string]: TPassiveEntry }?,
	-- The index's discoveries whose prize was paid (IndexCore.TEntry.Key: "Monsters:Mummy"), each true. Nil until the
	-- first, so what was found before there were prizes is paid as its page is looked at.
	IndexClaimed: { [string]: boolean }?,
	-- Nil until the first energy is dropped, so adding it needed no store wipe.
	Mutation: TMutation?,
	-- A black market restock bought (BlackMarketCore.RestockNames): the half hour it lasts and its weapons' Names, kept
	-- rather than its seed so a weapon bought from it rolls nothing again. Nil for none, so adding it needed no store
	-- wipe.
	BlackMarket: { Window: number, Stock: { string } }?,
	-- Whether the market's Queen has met this player: kept for her voice's first line, which greets only the first visit
	-- (PlanBlackMarket.md section 12; not made yet). Nil until the first, so adding it needed no store wipe.
	HasMetQueen: boolean?,
	-- The codes redeemed (CodesCore.Normalize'd), each true. Nil until the first, so adding it needed no store wipe.
	RedeemedCodes: { [string]: boolean }?,
	-- Who invited this player (InvitesService), by user id, written on their first load: 0 when nobody did or the
	-- invite did not count (an account too new). Nil only before that first load, which is how a new player is told
	-- from one who has been here.
	InvitedBy: number?,
	-- The friends whose first join by this player's invite paid them (InvitesService), by user id, oldest first. Nil
	-- until the first.
	InvitedFriends: { number }?,
	-- The waves cleared together with each friend (BotsService), by their user id as text: who they play with the most, whom
	-- ADD BOT brings first (botFriends). BotsCore.MOST_PLAYED_WITH of them at most. Nil until the first.
	PlayedWith: { [string]: number }?,
	-- The lobby's surprise gift (InvitesService): whether a friend's join by an invite from its toast has paid it, and
	-- how many times its toast was turned down. Nil until either.
	InviteGift: TInviteGift?,
	-- The titles (TitlesCore), by Name. Owned is worked out from the rest of the profile, never kept, except for one
	-- given by hand (Granted: a console's, each true). Worn: the one over the name, nil for none. Seen: each owned one
	-- the locker's TITLES has shown, true (an owned one not in it is NEW). Toasted: each owned one the lobby's toast
	-- has told, true (it is told once). Those owned when the profile first loads with Toasted nil are Seen and Toasted
	-- at once: a title is news only when won in play. Nil until then, so adding it needed no store wipe.
	Titles: TTitles?,
	-- The free rewards' steps claimed (FreeRewardsCore.STEPS' Keys, Grand for the prize after them all, and
	-- ASKED_KEYS for a claim waiting on a later visit), each true.
	-- Nil until the first, so adding it needed no store wipe.
	FreeRewards: { [string]: boolean }?,
	-- The achievements finished (AchievementsCore), by Name: the os.time() of it, or 0 for one the console gave
	-- (it has no badge). How far an unfinished one has got is worked out from the rest of the profile, never kept.
	Achievements: { [string]: number },
	-- What orders and achievements paid and the player has not got yet, by its tab of ORDERS (waitingPrizes). Nil for
	-- nothing, so what was paid before there was a wait stays as it was.
	Waiting: {
		Daily: { TWaitingPrize }?,
		Weekly: { TWaitingPrize }?,
		Achievements: { TWaitingPrize }?,
	}?,
	-- How far each had got the last time its player looked at the ACHIEVEMENTS tab, by Name: the tab replays what
	-- happened since. Nil until the first look, so adding it needed no store wipe.
	AchievementsSeen: { [string]: number }?,
	-- What a run did that nothing else here keeps (EFeats), by feat name: a sum or a best, counted by the Game place's
	-- FeatsService, never in a run with console commands in it. Nil until the first, so adding it needed no store wipe.
	Feats: { [string]: number }?,
	-- What console commands added to the counts above and below, by count (AchievementsCore.CountsOf): taken off before
	-- an achievement is judged, so no command ever finishes one. Nil for whoever never used one.
	Cheated: { [string]: number }?,
	Records: { [string]: TRecord },
	-- How many of their first real runs this player has begun, NewcomerCore.RUNS at most: what gives those runs softer waves
	-- and a free revive. Nil until a run begins; a save from before it is judged by the rest (NewcomerCore.Begun).
	EarlyRuns: number?,
	-- How many times this player was in the run as a boss fell, by map Name: what opens the map after it (MapsCore).
	-- Nil until the first, so adding it needed no store wipe.
	BossKills: { [string]: number }?,
	-- How many times this player was in the match as each boss fell, by the boss's data Name: its equipment's first
	-- sure piece (EquipmentDropsService). Another version of a boss (TEnemy.VersionOf) counts under the boss's name and
	-- under its own. Nil until the first, so no store wipe.
	BossFights: { [string]: number }?,
	-- How many of those in a row gave this player no new piece of the boss's, by its data Name: what makes the next one
	-- sure (EquipmentCore.SURE). Nil until the first.
	BossDry: { [string]: number }?,
	-- The most bosses of one run killed, as MapsCore.BossBest's waves, per mission and difficulty ("Crystals:Hard",
	-- MapsCore.DifficultyKey): what opens that mission's next difficulty. Keys from before 2026-12-22 name a map
	-- ("FossilDig:Hard") and are read by nothing. Nil until the first, so adding it needed no store wipe.
	DifficultyBest: { [string]: number }?,
	-- The hardest difficulty the mission map has shown unlocking, by mission Name (its place in MapsCore.DIFFICULTIES):
	-- one open past it still has its unlock to play. Nil until the first, so adding it needed no store wipe.
	DifficultyShown: { [string]: number }?,
	-- What this player has of each mission, by its Name (MissionsCore): its goal done with them in the run (its boss is
	-- DifficultyBest's to say), opened with Robux before its level, its unlock played on the mission map, and the BOX SNACK
	-- of its first prize paid. Nil until the first of them, so adding it needed no store wipe.
	Missions: { [string]: { IsDone: boolean?, IsBought: boolean?, IsShown: boolean?, HasSnack: boolean? } }?,
	-- Game passes and one-time products, by name ("DoubleGems", "Vip", "StarterPack").
	Entitlements: { [string]: boolean },
	-- When the Starter Pack stops being offered to them (ShopCore.STARTER_SECONDS), os.time(). Nil until the first lobby
	-- after their first match, so adding it needed no store wipe.
	StarterEndsAt: number?,
	-- The shop's free trials taken, by offer Name (TrialsCore): each offer once. Nil until the first, so adding it
	-- needed no store wipe.
	Trials: { [string]: TTrial }?,
	-- The offers whose free trial's toast in the lobby was turned down with its X, by offer Name: never told again (TRY
	-- on its card still starts one). Nil until the first.
	TrialsDeclined: { [string]: boolean }?,
	-- A gift picked and not paid for yet (ShopService): the offer's Name, who gets it and their display name (nil when
	-- Roblox would not say). Nil until the first gift, so adding it needed no store wipe.
	PendingGift: { Offer: string, UserId: number, Name: string? }?,
	-- Whether PolicyService last said paid random items are restricted for them (ShopService.keepPolicy): read only while
	-- they are away, for a gift of one. Nil until it has answered.
	IsRandomRestricted: boolean?,
	-- Gifts paid for and not yet in their receiver's inbox. Nil until the first.
	GiftsOut: { TGiftOut }?,
	-- Processed purchase receipt ids, newest last (DatabaseService.ClaimReceipt).
	Receipts: { string },
	Tutorial: {
		Step: number,
		-- How many times they have come into the tutorial's run (TutorialService): sent there and never in is not counted.
		-- Nil until the first. (`Sent`, in older saves, counted the sending and is read by nothing.)
		Arrivals: number?,
		-- They have seen the intro down to the pod's landing (TutorialService): left half way, the tutorial starts there
		-- the next time. Nil until then.
		HasLanded: boolean?,
	},
	-- The steps of the first sessions' funnel this player has done (AnalyticsEventsService), each true, and which version
	-- of the steps they began it under. Nil until the first, so adding it needed no store wipe.
	Onboarding: { Version: number, Done: { [string]: boolean } }?,
	Settings: {
		IsAutoSkip: boolean,
		CameraMode: number,
		-- The settings screen's (SettingsCore): each is saved only while it is not its default, so nil is the default.
		-- Volumes are whole percents, the field of view whole degrees.
		MusicVolume: number?,
		SoundEffectsVolume: number?,
		MenuSoundsVolume: number?,
		FieldOfView: number?,
		IsCameraShakeReduced: boolean?,
		IsDragFireToAim: boolean?,
		ShouldShowDamageNumbers: boolean?,
		ShouldShowDebugInfo: boolean?,
		ShouldShowHeadTags: boolean?,
		ShouldShowRewardFlights: boolean?,
		-- The player's key bindings (KeybindsCore), by list ("PC", "Gamepad") then EKeybinds name: only the actions
		-- that differ from the defaults (0 is a slot left empty). Nil until the first, so adding it needed no store wipe.
		Keybinds: { [string]: { [string]: TKeybind } }?,
	},
	-- Their last visits, oldest first, never more than VisitsCore.Limits lets it grow. Nil until the first, so adding it
	-- needed no store wipe.
	Visits: { TStay }?,
	-- A save found damaged as it loaded and repaired (DatabaseService): nil until the first.
	Recovery: TRecovery?,
	-- Kept off every leaderboard by the console's `unboard` (LeaderboardService.SetOffBoards) until `reboard`: nothing of
	-- theirs is posted while it holds. Nil for everybody else.
	IsOffBoards: boolean?,
	-- The Robux they have donated (DonationsCore), which TOP DONATORS is posted from. Nil until their first donation.
	Donations: TDonations?,
}

-- What a player has donated (DonationsCore): all of it, and the week's and the day's (OrdersCore.Period numbers),
-- each count starting again in a new period.
export type TDonations = {
	Robux: number,
	Week: number,
	WeekRobux: number,
	Day: number,
	DayRobux: number,
}

-- What a repaired save keeps until a developer clears it (`savebackup`): the save as it was read before its first
-- repair, whatever shape it had, and what was wrong with it.
export type TRecovery = {
	-- The os.time() of the first repair since the last clear.
	At: number,
	-- What was wrong, oldest first.
	Reasons: { string },
	Backup: any,
	-- Whether the player has been told since the last repair.
	IsTold: boolean?,
}

return nil
