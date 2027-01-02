-- The local player as the ability kinds need it, a leaf so they never require AbilityController: written by
-- AbilityController, read by its kinds; the ultimate's times are the one thing a kind writes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local Local = {}

Local.Character = nil :: Model?
-- The local character's id on the wire: 0 until the server's first State for it.
Local.Id = 0
-- What the crosshair is over on the arena from the local body `root` (AbilityController's own aim, set as it loads):
-- for a kind that aims between presses (the Ghost Axe's rectangle).
Local.AimPoint = nil :: ((root: BasePart) -> Vector3)?
-- AimPoint for what asks every frame: its distance is a moment old, its way is this frame's.
Local.AimAlong = nil :: ((root: BasePart) -> Vector3)?
-- A ray for sight where the local player plays (the arena, or the range's hall: WeaponController.SightParams), set
-- as AbilityController loads: for a kind that feels its way ahead of the server (Bull Rush's wall).
Local.Sight = nil :: ((origin: Vector3, direction: Vector3) -> (RaycastResult?, number))?
-- Where the local player's thrown things leave from instead of their hand (AbilityController.SetThrowFrom).
Local.ThrowFrom = nil :: (() -> Vector3?)?
-- The dances the local player's next dolls do in turn through their life, by decoyPose name, in place of the one
-- their id picks (AbilityController.SetDances).
Local.Dances = nil :: { string }?
-- Whether a place is in where abilities work, for a kind that runs its caster's body and must not run it out (Giant Slime,
-- Dragon Form): the range's hall. Nil in a match: everywhere. Set by the range as it loads.
Local.IsWithin = nil :: ((at: Vector3) -> boolean)?
-- Whether the local player stands as a dragon (Dragon Form). Written by its kind.
Local.IsDragon = false
-- Takes a press of an ability for the body its ultimate has put the local player in (a Dragon Form breathes on the Fire
-- Breath's key): true and the press is its, nothing cast. Written by the ultimate's kind.
Local.TakesPress = nil :: ((ability: TData.TAbility) -> boolean)?
-- The GameClock until which the local player's ultimate is out (0 for none), and how long it lasts.
Local.UltimateUntil = 0
Local.UltimateSeconds = 0
-- The GameClock until which an ultimate empowers the local player's abilities (0 for none): free meanwhile, each
-- back EmpoweredCooldown seconds after its last cast. Written by the ultimate's kind.
Local.EmpoweredUntil = 0
Local.EmpoweredCooldown = 0
-- The kinds of ability it makes free and quick: nil for every one (a Doomsday's Corpse Lance alone).
Local.EmpoweredKinds = nil :: { [string]: true }?
-- How many times their own body the ultimate has made the local player meanwhile: what their abilities grow by.
Local.EmpoweredSize = 1

return Local
