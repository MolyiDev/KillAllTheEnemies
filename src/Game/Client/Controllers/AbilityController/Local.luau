-- The local player as the ability kinds need it, a leaf so they never require AbilityController: written by
-- AbilityController, read by its kinds; the ultimate's times are the one thing a kind writes.
local Local = {}

Local.Character = nil :: Model?
-- The local character's id on the wire: 0 until the server's first State for it.
Local.Id = 0
-- The GameClock until which the local player's ultimate is out (0 for none), and how long it lasts.
Local.UltimateUntil = 0
Local.UltimateSeconds = 0

return Local
