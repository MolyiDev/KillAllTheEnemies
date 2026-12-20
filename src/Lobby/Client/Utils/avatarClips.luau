-- The lobby's avatars' own clips (Assets/animations/StageWalk, ids.json), never Roblox's: the idle and the cheer of the
-- results stage and the classes screen's turntable (StageIdleAtEase, a 6 s loop; StageCheerFistPump, 2.5 s, from the
-- stand back to it), and the results stage's walk from the pods (StageWalkStroll, one cycle in place, played at the
-- body's speed over WALK_SPEED, its left foot down at 0).
return table.freeze({
	IDLE = "rbxassetid://93604590719712",
	CHEER = "rbxassetid://128175060501321",
	WALK = "rbxassetid://107521091977878",
	WALK_SPEED = 4.8,
})
