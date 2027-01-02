-- The special melee weapons' rules (TGun.Spell "Special"), by their ModelName: who each one hits, when and how hard, written
-- once (MeleeField says what a rule is and what it is dealt on). The match (WeaponService/Spells/Special), the lobby's range
-- (rangeSpecials), every client (SpecialMeleeController: which swing a shot is) and the balance tools run these same files.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BoxingGloves = require(script.BoxingGloves)
local DragonClaw = require(script.DragonClaw)
local FryingPan = require(script.FryingPan)
local Jackhammer = require(script.Jackhammer)
local Katana = require(script.Katana)
local LawnMower = require(script.LawnMower)
local Scythe = require(script.Scythe)
local Vacuum = require(script.Vacuum)
local YoYo = require(script.YoYo)
local MeleeField = require(script.MeleeField)
local TData = require(ReplicatedStorage.Types.TData)

export type TRule = {
	Pick: (gun: TData.TGun, count: number, isAsked: boolean) -> string,
	Reach: (gun: TData.TGun) -> number,
	Wait: ((gun: TData.TGun) -> number)?,
	Asks: ((gun: TData.TGun, told: number) -> boolean)?,
	New: (gun: TData.TGun) -> any,
	Cast: (self: any, field: MeleeField.TField, gun: TData.TGun, cast: MeleeField.TCast) -> (),
	Step: (self: any, field: MeleeField.TField, gun: TData.TGun) -> (),
}

local RULES: { [string]: TRule } = table.freeze({
	BoxingGloves = BoxingGloves,
	DragonClaw = DragonClaw,
	FryingPan = FryingPan,
	Jackhammer = Jackhammer,
	Katana = Katana,
	LawnMower = LawnMower,
	Scythe = Scythe,
	Vacuum = Vacuum,
	YoYo = YoYo,
}) :: any

local MeleeRules = {}

function MeleeRules.Of(gun: TData.TGun): TRule?
	return RULES[gun.ModelName]
end

return table.freeze(MeleeRules)
