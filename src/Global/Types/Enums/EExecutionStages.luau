-- What a boss's execution of a player has come to, sent as a u8 with Bosses.Execution (boss, player, stage, spot,
-- value). Append only.
--   Claim    the player's body, just killed, is the boss's: it lies where it fell instead of bursting, turned for a
--            boss standing at `spot` and facing the yaw in value.
--   Start    the boss stands at `spot` facing the yaw in value and the scene's clip begins.
--   Kill     the ending is settled, a little before the clip's trigger: the body is finished.
--   Escape   the ending is settled: the player breaks out, and their new body stands at `spot`.
--   Abort    the scene is off (the boss died or could not reach the body): the body bursts where it is.
--   Approach the boss is on its way to `spot` on its legs, or waiting on it: it carries itself as one about to eat
--            until the Start.
--   Crawl    the claimed body is awake: it goes down on its front where the Claim lays it (thrown there first when
--            that is far from where it was killed) and crawls on the way the Claim faces toward `spot`, never past
--            it, its crawl's clock starting value seconds after the Claim.
--   Snare    the boss stands at `spot` facing the yaw in value and brings the body to it (TEnemySnare): its web's
--            clip starts now.
return table.freeze({
	Claim = 1,
	Start = 2,
	Kill = 3,
	Escape = 4,
	Abort = 5,
	Approach = 6,
	Crawl = 7,
	Snare = 8,
})
