-- The stall's vases as this player buys out of them (Utils/vaseOpen, over the goods of Goods): each opens for its buyer,
-- a passive going into the body with its rings and LEVEL UP, an ability let go for the hotbar, whose copy waits for it
-- (AbilityController.Arrival). Which goods this player holds the most of already (IsFull). Their sounds, the view's
-- punches and the HUD's toast on their beats. Plain functions over a state StallController keeps.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local HudController = require(script.Parent.Parent.HudController)
local RelicsController = require(script.Parent.Parent.RelicsController)
local Charges = require(script.Parent.Parent.HudController.Charges)
local Cues = require(script.Parent.Cues)
local Goods = require(script.Parent.Goods)
local nearTip = require(script.Parent.Parent.Parent.Utils.nearTip)
local upgradeFx = require(script.Parent.Parent.Parent.Utils.upgradeFx)
local vaseOpen = require(script.Parent.Parent.Parent.Utils.vaseOpen)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local fxLater = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxLater)
local BurstCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BurstCard)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local StallCore = require(ReplicatedStorage.Shared.Core.StallCore)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local UP = Vector3.yAxis
local ABILITIES = StallCore.EStands.Abilities

local Tune = table.freeze({
	-- What goes into the body goes in this far over its root.
	TAKEN_UP = 0.6,
	-- The view punched out as the cap goes and in as its good is taken, easing back over PUNCH_SECONDS.
	POP_PUNCH = 1.3,
	TAKEN_PUNCH = -1,
	PUNCH_SECONDS = 0.12,
	-- An ability's word from the server is one bought at its stand when it says it came from within this of its pad.
	AT_PAD = 1,
})

local Vases = {}

-- Why a press is refused, on the BUY plate, and what the price of a good its player holds the most of is kept as (MAX).
Vases.REFUSALS = table.freeze({
	Full = Translate.Mark("ALREADY MAX"),
	Gold = Translate.Mark("NOT ENOUGH GOLD"),
	Abilities = Translate.Mark("ABILITIES FULL"),
})
Vases.FULL_PRICE = -2

export type TLand = (at: Vector3?, size: number?) -> ()

export type TState = {
	-- The vases bought from, stepped until the last of what they threw is gone.
	Open: { vaseOpen.TVase },
	-- The hotbar copies of the abilities bought, by id, oldest first, waiting for theirs to be let go.
	Landings: { [number]: { TLand } },
}

function Vases.New(): TState
	return { Open = {}, Landings = {} }
end

-- Whether this player holds the most of `good` already: the server refuses it (StallService's canTake). An ability has
-- room again once one is cast, so it is refused at its press alone.
function Vases.IsFull(good: Goods.TGood): boolean
	if good.Kind == "Card" then
		local upgrade = DataCore.Upgrades.ById[good.Id]
		return upgrade ~= nil and HudController.UpgradeLevel(good.Id) >= upgrade.MaxLevel
	end
	return good.Kind == "Relic" and RelicsController.Copies(Players.LocalPlayer, good.Id) >= RelicsCore.MOST_COPIES
end

-- Holds the hotbar's copy of ability `id` until its vase lets it go, when the server's word says it came off the abilities'
-- stand (`from`: a stud over a pad, StallService); false for one from anywhere else. Its buy (Open) comes right after.
function Vases.Await(state: TState, frames: { CFrame }, id: number, from: Vector3, land: TLand): boolean
	for pad = 1, StallCore.PADS[ABILITIES] do
		local at = StallCore.GoodAt(frames, ABILITIES, pad) + UP
		if (at - from).Magnitude > Tune.AT_PAD then continue end
		local waiting = state.Landings[id] or {}
		state.Landings[id] = waiting
		table.insert(waiting, land)
		return true
	end
	return false
end

-- The landing of the oldest copy of ability `id` waiting, nil for none.
function Vases.Landing(state: TState, id: number): TLand?
	local waiting = state.Landings[id]
	return if waiting then table.remove(waiting, 1) else nil
end

-- The HUD's toast for the upgrade or ability `good` is, saying `info`, its picture striking `seconds` from now.
function Vases.Toast(good: Goods.TGood, info: nearTip.TInfo?, seconds: number)
	local isCard = good.Kind == "Card"
	local data: any = if isCard then DataCore.Upgrades.ById[good.Id] else DataCore.Abilities.ById[good.Id]
	if not data or not info then return end
	-- An ability is as rare as its class (the good's own Rarity is only how much its show throws).
	local owner = if isCard then nil else AbilitiesCore.OwnerOf(data)
	HudController.ToastBought(if isCard then "Upgrade" else "Ability", {
		Name = data.Name,
		Icon = data.Icon,
		Rarity = if owner then (ERarities :: { [string]: number })[owner.Rarity] else good.Rarity,
	}, info, math.max(seconds - BurstCard.Timing.FALL, 0))
end

-- What `good`'s vase throws as it opens, made ahead (nothing for a good in none).
function Vases.Warm(good: Goods.TGood)
	if good.Fresh then vaseOpen.Warm(good.Tint) end
end

-- One bought by this player.
export type TBuy = {
	Good: Goods.TGood,
	-- What its tip said, for the toast.
	Info: nearTip.TInfo?,
	-- The last of its stock: its vase stays empty.
	IsLast: boolean,
	-- Its hotbar copy's landing (Landing).
	Land: TLand?,
	-- The buyer's root, the stall's clock, and the calls it owes on it.
	RootOf: () -> BasePart?,
	Clock: () -> number,
	Calls: fxLater.TCalls,
	-- Run as its vase opens for it: at once, or once it is shut again after the buy before.
	OnOpen: () -> (),
}

-- An ability let go of at `at`, its model `size` studs: its picture flies to its slot, heard as it gets there.
local function toHotbar(buy: TBuy, at: Vector3, size: number)
	if buy.Land then buy.Land(at, size) end
	fxLater.Add(buy.Calls, buy.Clock() + Charges.FLY, function()
		SoundsCore.PlayFlatNamed("Stall", "VaseSlot")
	end)
end

-- A passive into its buyer's body.
local function toBody(buy: TBuy)
	local root = buy.RootOf()
	if not root then return end
	upgradeFx.Cast(root, buy.Good.Rarity)
	SoundsCore.PlayNamedOnPart("Upgrades", "LevelUp", root)
end

-- Opens the vase of what was bought; false for a good that stands in none.
function Vases.Open(state: TState, buy: TBuy): boolean
	local good = buy.Good
	if not good.Fresh or good.LeftAt then return false end
	local isAbility = good.Kind == "Ability"
	local vase = Goods.Open(good, buy.Clock(), {
		Target = function(): Vector3?
			local root = buy.RootOf()
			return if root then root.Position + UP * Tune.TAKEN_UP else nil
		end,
		IsHanded = isAbility,
		HasDrawn = if isAbility then UiClock.HasStepped else nil,
		OnOpen = function()
			Vases.Toast(good, buy.Info, if isAbility then vaseOpen.HANDED + Charges.FLY else vaseOpen.TAKEN)
			buy.OnOpen()
		end,
		OnTaken = function(at: Vector3, size: number)
			if isAbility then
				toHotbar(buy, at, size)
			else
				toBody(buy)
			end
		end,
		Fresh = if buy.IsLast then nil else good.Fresh,
	})
	if vase then table.insert(state.Open, vase) end
	return true
end

-- One frame of them, `dt` of the stall's clock, seen from `eye`; those that went with the stall let go once drained.
function Vases.Step(state: TState, dt: number, eye: Vector3)
	local open = state.Open
	if #open == 0 then return end
	vaseOpen.Step(open, dt, eye)
	for index = #open, 1, -1 do
		if vaseOpen.IsDone(open[index]) then table.remove(open, index) end
	end
end

-- Whether any is still standing or has anything left to draw.
function Vases.IsBusy(state: TState): boolean
	return #state.Open > 0
end

-- All of them gone at once: whatever was in the air is its buyer's now.
function Vases.Clear(state: TState)
	for _, vase in state.Open do
		vaseOpen.Destroy(vase)
	end
	table.clear(state.Open)
end

vaseOpen.OnBeat = function(beat: string, at: Vector3, isHanded: boolean)
	Cues.Vase(beat, at, isHanded)
	if beat == "Pop" or beat == "PopShort" then
		fovPunch.Punch(Tune.POP_PUNCH, Tune.PUNCH_SECONDS)
	elseif beat == "Taken" then
		fovPunch.Punch(Tune.TAKEN_PUNCH, Tune.PUNCH_SECONDS)
	end
end

return Vases
