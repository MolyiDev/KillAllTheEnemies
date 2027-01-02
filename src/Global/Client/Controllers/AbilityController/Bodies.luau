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
-- Drive, for one flung into the air: its driver's second frame is how it is drawn there, tumbling (its feet's frame
-- turned). The range's dummies fly too, though nothing carries one off its stand.
Bodies.Fly = function(_: number, _: (() -> (CFrame?, CFrame?))?) end
-- Tints its own Highlight `color`, resting `clear` see-through, or with nil takes that off: one in a fire's heart is a dark
-- shape. A place that draws no tint of its own ignores it.
Bodies.SetTint = function(_: number, _: Color3?, _: number?) end
-- The colour body `id` is known by (TEnemy.Pieces), nil where that is not told.
Bodies.HueOf = function(_: number): Color3?
	return nil
end
-- (id: number, at: Vector3): a body went down, its feet at `at`.
Bodies.Killed = Signal.new()
-- The bodies drawn within a radius of a point across the floor.
Bodies.IdsNear = function(_: Vector3, _: number): { number }
	return {}
end
-- Body `id` is inside something that eats it: it goes on being drawn (Drive says where), and killed there it is only
-- gone, with no fall, bricks or sound of its own (the eater draws its end); or with false it dies as any body again.
Bodies.Swallow = function(_: number, _: boolean) end
-- Body `id` is drawn by nobody for now (one in a belly past those seen in it): "Away", its rig put by with its clips
-- stopped; "Ready", still unseen but its clips running, ahead of the moment it comes out; nil, drawn again. Its driver is
-- kept, and is where a blow on it is meanwhile. A place that keeps every body drawn ignores it.
Bodies.Stow = function(_: number, _: ("Away" | "Ready")?) end

return Bodies
