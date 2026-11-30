-- What an ability kind's client side (Kinds/) answers to. A kind draws every player's casts of its TAbilityKind from
-- its own events; AbilityController steps it and hands it the local player's own presses.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

export type TKind = {
	-- The caster's own client, the frame they press and ahead of the server's word: what they see, feel and hear
	-- first.
	CastAhead: (ability: TData.TAbility, root: BasePart, aim: Vector3) -> (),
	-- Each frame, on the match's clock: its time and the game seconds since the last.
	Step: ((now: number, dt: number) -> ())?,
	-- The local character is going: whatever of its own is out goes with it.
	SelfRemoving: (() -> ())?,
}

return nil
