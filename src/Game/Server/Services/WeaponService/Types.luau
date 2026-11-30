-- What a spell (Spells/, one module a TGunSpell) answers to: the shots of a gun that fires no bullet.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local TData = require(ReplicatedStorage.Types.TData)

export type TSpell = {
	-- Shot number `count` of `gun`, already allowed, from the head at `origin` toward the client's `aimPoint`.
	Cast: (casterEntity: jecs.Entity<any>, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, count: number) -> (),
	-- Each frame the match runs: the game clock and the game seconds since the last step.
	Step: (now: number, dt: number) -> (),
	-- A new run: everything still out goes, harming nothing.
	Clear: () -> (),
}

return nil
