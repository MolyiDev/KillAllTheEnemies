-- How a stage throws away what it drew: at once, or, as the next takes its place, left where it stands for the owner to sweep up a few a frame (coreLava's sweep).
-- Thrown away in the one frame, a phone stood still for it (145 to 174 ms).
local Bin = {}

-- The folder that will be swept, nil for at once.
local home: Instance? = nil

function Bin.Leave(made: Instance?)
	home = made
end

function Bin.Throw(thing: Instance)
	if home and thing:IsDescendantOf(home) then return end
	thing:Destroy()
end

return Bin
