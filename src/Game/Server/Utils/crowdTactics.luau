-- How cleverly the crowd hunts (enemiesUpdate), by a run's difficulty (MapsCore.DIFFICULTIES): EnemyMovementService
-- hands the run's to the tick, and the headless benches (tools/lune/passby.luau, swarm.luau) read the same table.
-- A "share of bodies" picks the same bodies every tick, by id, so a body is clever or not for its whole life.

export type TTactics = {
	-- Share of bodies that start a melee swing when the target's run will carry them into its reach as it lands, not
	-- only once they are in it (a runner going past them is hit), and studs those bodies' swings reach further.
	SwingTimed: number,
	SwingReach: number,
	-- Seconds at most a body walking at a runner it has a clear line to steers ahead of them, to cut them off.
	Lookahead: number,
	-- Share of bodies whose warned attack on a target (TEnemyAttack.AtTarget) lands where a runner who keeps on will
	-- be, and, with a warning already there, how many of the other escapes its partners take in turn: 1 stopping, 2
	-- and turning off the run one way, 3 both ways. Never the way back.
	AimAhead: number,
	Cover: number,
	-- An attack round the body itself whose wind-up is at least this many seconds starts when the target's run will
	-- carry them into its reach as it lands (the Colossus's slam). math.huge: none.
	EarlyWindupFrom: number,
	-- Degrees at most a Charge turns off the straight line to its target, toward where its run will carry them.
	ChargeLeadDeg: number,
}

-- A runner going past a body is hit by about SwingTimed of them, a warned attack's partners cover Cover of a runner's
-- escapes, and one way out is always left.
local crowdTactics: { [string]: TTactics } = table.freeze({
	Normal = table.freeze({
		SwingTimed = 0.6,
		SwingReach = 0.5,
		Lookahead = 0.5,
		AimAhead = 0.5,
		Cover = 1,
		EarlyWindupFrom = 1.6,
		ChargeLeadDeg = 15,
	}),
	Hard = table.freeze({
		SwingTimed = 0.75,
		SwingReach = 0.5,
		Lookahead = 0.75,
		AimAhead = 0.7,
		Cover = 2,
		EarlyWindupFrom = 1,
		ChargeLeadDeg = 25,
	}),
	Nightmare = table.freeze({
		SwingTimed = 0.9,
		SwingReach = 0.5,
		Lookahead = 1,
		AimAhead = 0.85,
		Cover = 3,
		EarlyWindupFrom = 0,
		ChargeLeadDeg = 35,
	}),
	Hell = table.freeze({
		SwingTimed = 1,
		SwingReach = 1.5,
		Lookahead = 1,
		AimAhead = 1,
		Cover = 3,
		EarlyWindupFrom = 0,
		ChargeLeadDeg = 45,
	}),
})

return crowdTactics
