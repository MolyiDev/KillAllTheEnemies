-- The arc of a crowd body's leap (TEnemyAttack.LeapHeight), the same on both sides: the server's body is where shots
-- find it (EnemyMovementService) and this is where the client draws it (CreaturesController's SkullCrawler).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local leapArc = {}

-- The share of its height a leap of no length at all would still have: a short one is no hop.
local LEAST = 0.5

-- How high the top of a leap of `attack` over `studs` of floor is.
function leapArc.Height(attack: TData.TEnemyAttack, studs: number): number
	return (attack.LeapHeight or 0) * (LEAST + (1 - LEAST) * math.clamp(studs / math.max(attack.Range, 1), 0, 1))
end

-- How far over the straight line between its ends the body is, `share` of the way in time.
function leapArc.Lift(height: number, share: number): number
	return height * 4 * share * (1 - share)
end

return leapArc
