-- How wide what is held swings with its holder's steps (0 to 1). The steps are counted off the ground, so they come quicker with
-- every stud a second: past a match's own walk the swing narrows by as much, and a hand goes no faster in the lobby (33) or
-- with every Speed upgrade than it does there. Carried (a flight, a mount) there are no steps and no swing.
local FULL_SPEED = 22

return function(speed: number, isCarried: boolean?): number
	if isCarried then return 0 end
	return math.min(FULL_SPEED / math.max(math.abs(speed), 1), 1)
end
