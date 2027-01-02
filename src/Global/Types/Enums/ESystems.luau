-- The whole systems a live switch can turn off (SwitchesCore's "Systems", MainConfig.json's Disabled). What each one
-- stops is written beside it: that is what Architecture.md's page on the switches tells whoever is on call.
return table.freeze({
	-- The Web of Fortune: nobody is taken in, nothing is bought there for shards or Robux, no restock, no match toast.
	BlackMarket = "BlackMarket",
	-- The run's weapon pads.
	WeaponPads = "WeaponPads",
	-- GOOBER's loaners: none comes, and one in hand runs out as ever.
	Loaners = "Loaners",
	-- The chests for sale on the map and the ones a boss leaves.
	Chests = "Chests",
	-- The trader robot's stall at the rest after a boss: it does not come, and the rest is its old length.
	Stall = "Stall",
	-- The upgrade pod: hands stay owed and come once it is back on.
	UpgradePod = "UpgradePod",
	-- The Mutation Lab: no brewing, dissolving or slot sold, and no potion is drunk (none is used up either).
	MutationLab = "MutationLab",
	DailySpins = "DailySpins",
	-- The daily streak's claim. Off for two days or more, streaks slip a week (DailyRewardsCore.MAX_GAP).
	DailyRewards = "DailyRewards",
	-- The gift for coming back: its screen does not open and it is not paid; who is owed it stays owed.
	Comeback = "Comeback",
	LevelRewards = "LevelRewards",
	FreeRewards = "FreeRewards",
	Codes = "Codes",
	-- Orders neither count nor pay, and achievements are neither finished nor paid.
	Orders = "Orders",
	-- The index's prizes: none is shown or paid, and what waits is there once they are back on. A page's own prize is
	-- its achievement's (Orders).
	IndexPrizes = "IndexPrizes",
	-- The gift for inviting friends: who came waits in the inbox and is paid once it is back on.
	Invites = "Invites",
	-- The AFK world's Gems and XP: players may stay there, unpaid.
	AfkPay = "AfkPay",
	-- Buying an offer of the shop for somebody else. A gift already paid for still arrives.
	Gifts = "Gifts",
	-- The emotes: none is played or answered, and no slot is sold. LuckyDaps alone: every dap is a plain one.
	Emotes = "Emotes",
	LuckyDaps = "LuckyDaps",
	-- The bots a party's host adds: none can be added, and a party made with some goes without them.
	Bots = "Bots",
	-- What worn pieces do of themselves (TEquipment.Trick); their stats stay.
	Tricks = "Tricks",
	-- Posting to the boards and reading them; crowns are neither given nor taken back meanwhile.
	Leaderboards = "Leaderboards",
	-- Donating: the donate screen stays shut and no donation is offered. One already paid for is still granted.
	Donations = "Donations",
	-- A boss finishing a player it killed in a scene: they go down as by any blow.
	Executions = "Executions",
	-- The missions' story scenes: a run opens with its pods alone, a boss with one comes in his Intro and falls as any.
	StoryScenes = "StoryScenes",
	-- The host's Roblox menu holding the match.
	HostPause = "HostPause",
	-- The watch on where bodies go (bodyWatch): one flying or too fast is neither put back nor kept off the boards.
	BodyWatch = "BodyWatch",
	-- Monsters going under the floor and coming up nearer, and the surges climbing out round a player.
	Burrowing = "Burrowing",
	-- What comes after wave 20 for who stays (DeepCore): off, the run goes on as it did before there was any of it. A run
	-- already changed plays on as it stands.
	Deep = "Deep",
	-- New players sent to the tutorial's run as they first join: they start in the lobby, with no tutorial. One already
	-- in it plays it out.
	Tutorial = "Tutorial",
})
