-- Switches off the Humanoid's own pieces the game does without, in both places: its name and health bar over the
-- head (health is the game's, drawn by its own UI), and its deaths by a lost neck and breaking apart (a downed body
-- keeps its shape where it fell, for every client to draw as one pile of bricks). Its states are its client's to
-- switch off (MovementController).
return function(humanoid: Humanoid)
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
end
