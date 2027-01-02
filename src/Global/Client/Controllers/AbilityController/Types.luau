-- What an ability kind's client side (Kinds/) answers to. A kind draws every player's casts of its TAbilityKind from
-- its own events; AbilityController steps it and hands it the local player's own presses.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

export type TKind = {
	-- The caster's own client, the frame they press and ahead of the server's word: what they see, feel and hear
	-- first.
	CastAhead: (ability: TData.TAbility, root: BasePart, aim: Vector3) -> (),
	-- The local player pressed the slot again while this kind says their last cast is still out: what they see ahead
	-- of the server's word. True when the press is one to send (the Ghost Axe brought down early), false when it is
	-- not (too soon), nil when nothing of theirs is out and the press is a cast like any.
	Recast: ((ability: TData.TAbility, root: BasePart, aim: Vector3) -> boolean?)?,
	-- Where a press of `ability` aims from the local body `root` instead of the crosshair's point on the arena
	-- (`aim`): a kind that picks a body aimed at sends the point on that body, or where its burst does most (Potion
	-- Toss).
	AimAt: ((ability: TData.TAbility, aim: Vector3, root: BasePart) -> Vector3)?,
	-- What a press of `ability` aimed at `aim` costs instead of its slot's own price, or nil (a Spitter Pod aimed at one
	-- of its own feeds it for that level's Gold): what the press is refused by when Gold is short.
	Price: ((ability: TData.TAbility, aim: Vector3, root: BasePart) -> number?)?,
	-- True on the frame the kind wants the local player's slot pressed for them (the Ghost Axe at full size, coming
	-- down by itself along their aim): AbilityController presses it.
	Wants: (() -> boolean)?,
	-- The local player's class has an ability of this kind now: what a cast would wait on (its words on the screen) is
	-- built here, before a fight. Called each time they take such a class.
	Ready: (() -> ())?,
	-- Each frame, on the match's clock: its time and the game seconds since the last.
	Step: ((now: number, dt: number) -> ())?,
	-- The local character is going: whatever of its own is out goes with it.
	SelfRemoving: (() -> ())?,
}

-- Where abilities are cast, the place's own (AbilityController.SetField): the match (its run Gold and cards) or the
-- lobby's shooting range (free, every slot back a moment after its cast is over). Until one is set, nothing casts.
export type TField = {
	-- Whether the local player may cast now (in the lobby: while they stand in the range).
	CanCast: () -> boolean,
	-- The run Gold a cast is paid from; nil where casts are free.
	Gold: (() -> number)?,
	-- What the local player's run cards add up to for one upgrade (an EUpgradesIds); 0 where there are none.
	Stat: (upgradeId: number) -> number,
	-- A slot comes back on the server's word once its cast is over (Abilities.Cooling) rather than on its own cooldown.
	IsQuick: boolean,
}

-- A class passive's client side (Passives/): it draws from its own events, stepped like a kind.
export type TPassive = {
	Step: ((now: number, dt: number) -> ())?,
}

return nil
