-- The bodies an ability sets or carries, as the place draws them: the match's enemies (EnemiesController) or the
-- shooting range's dummies (RangeController), named by the id the server sends for them. A leaf the place writes as it
-- starts and the kinds read, so a kind never requires either place's controller. Until one is set no body is drawn.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Packages.Signal)

local Bodies = {}

-- Where body `id` stands as this client draws it (its ground frame, facing its own +Z); nil when it is not drawn.
Bodies.GetCFrame = function(_: number): CFrame?
	return nil
end
-- Its aim shape (chest height, height, half width over the feet, EnemiesCore.AimShape) and whether it is a boss; nil
-- when this client does not know it.
Bodies.Shape = function(_: number): (vector?, boolean)
	return nil, false
end
-- Tints it as a body held stiff, or with nil gives it its own look back.
Bodies.SetStiff = function(_: number, _: Color3?) end
-- Draws it where `driver` says each frame (a ground frame) instead of where the server last put it, or with nil gives
-- it back. A place whose bodies cannot be carried ignores it.
Bodies.Drive = function(_: number, _: (() -> CFrame?)?) end
-- (id: number, at: Vector3): a body went down, its feet at `at`.
Bodies.Killed = Signal.new()

return Bodies
