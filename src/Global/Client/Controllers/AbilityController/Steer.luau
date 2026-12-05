-- The local body run by an ability instead of the keys (a charge, a leap): a leaf the kinds write. AbilityController
-- hands `Way` to the body each frame after the PlayerModule has handed it the keys', and TimeController, the only
-- writer of the walk speed, lays `Pace` on it.
local Steer = {}

-- The flat way the body is made to walk, whatever the keys say; nil leaves it to the keys.
Steer.Way = nil :: Vector3?
-- The flat way the body is turned meanwhile, never onto the aim (CameraController turns the root; the kind asks
-- BodyPoseController.Ahead for the torso, the head and the gun): the way it runs, or the way it is held to once the
-- keys have it back (Hold). nil leaves the facing to the aim.
Steer.Face = nil :: Vector3?
-- What the body's walk speed is multiplied by meanwhile.
Steer.Pace = 1
-- Where the keys (or the stick) say to go meanwhile, flat in the world, as long as they are pressed (0 to 1): for a
-- kind that lets the player steer what it runs (a leap's landing).
Steer.Keys = Vector3.zero

-- Runs the body along `way` at `pace` times its walk, or with nil gives it back to the keys.
function Steer.Run(way: Vector3?, pace: number?)
	Steer.Way = way
	Steer.Face = way
	Steer.Pace = if way then pace or 1 else 1
end

-- Keeps the body turned to `face` while the keys walk it (a charger roaring where it stopped), or with nil gives the
-- facing back to the aim. For a body that is not being run.
function Steer.Hold(face: Vector3?)
	if Steer.Way then return end
	Steer.Face = face
end

return Steer
