-- COLORS on the weapons screen: the locker's own colour rows (EquipmentController/Locker/Colors) painting the gun on show. The info
-- panel stays, with the gun's name, its small buttons and its bottom slab: only its stats and upgrade give their place to the colours
-- (Info lays them), and the skins under the gun never move. The gun on the stage is repainted as the hand moves. With the STYLE PASS
-- (or its trial) every colour let go of is kept and sent (GunPaintController.Set); without it a paint is only tried on, the bottom
-- slab sells the pass, and the gun is as it was once the colours go.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local GunPaintController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GunPaintController)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local GunPaintCore = require(ReplicatedStorage.GlobalShared.Core.GunPaintCore)
local EquipmentParts = require(script.Parent.Parent.EquipmentController.Parts)
local Colors = require(script.Parent.Parent.EquipmentController.Locker.Colors)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Types)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local derive = vide.derive
local source = vide.source
local LocalPlayer = Players.LocalPlayer

type TPaints = { ColorsCore.TPaint }

-- RECENT holds this many colours.
local RECENT = 5

local Paint = {}

export type TPaint = {
	-- The colours are up, and when they last came up or went.
	IsUp: () -> boolean,
	UpAt: () -> number,
	-- Whether the gun on show can be painted in the look on show.
	CanPaint: () -> boolean,
	-- A paint is tried on without the pass.
	IsSelling: () -> boolean,
	Toggle: () -> (),
	Shut: () -> (),
	-- The colours gone with nothing played, the screen being shut.
	Settle: () -> (),
	Random: () -> (),
	Reset: () -> (),
	-- The colours' rows, built as they are first asked for. `isDrawn`: any of them shows.
	Build: (places: Colors.TPlaces, isDrawn: () -> boolean, row: (order: number, content: { any }) -> any) -> any,
}

-- `hasPass`: the STYLE PASS or a trial of it is on. `stir` keeps the screen's clock ticking.
function Paint.New(state: Types.TWeaponsState, hasPass: () -> boolean, stir: (seconds: number) -> ()): TPaint
	local isUp = source(false)
	local upAt = source(-math.huge)
	-- The gun the colours are up for, and its paints: still theirs as they fade for a look that keeps its own.
	local painted = source(nil :: TData.TGun?)
	local paints = source({} :: TPaints)
	local colorSlot, isBottom, colorSlotAt = source(1), source(false), source(-math.huge)
	local changed = source(nil :: any)
	local recent = source({} :: { Color3 })
	local random = Random.new()

	local function gunNow(): TData.TGun?
		if state.Look() ~= 0 then return nil end
		local gun = DataCore.Weapons.ById[state.Selected()]
		return if gun and state.Levels()[gun.Id] and #GunPaintCore.SlotsOf(gun) > 0 then gun else nil
	end
	local canPaint = derive(function(): boolean
		return gunNow() ~= nil
	end)
	local isSelling = derive(function(): boolean
		return isUp() and not hasPass() and not ColorsCore.IsAllOwn(paints())
	end)

	local function stampNow(at: (number) -> number)
		at(UiClock.Now())
		stir(1)
	end

	-- What the gun wears as the panel opens on it, or as another is picked under it.
	local function read()
		local gun = gunNow()
		if not gun then return end
		painted(gun)
		paints(GunPaintController.PaintsOf(LocalPlayer, gun) or GunPaintCore.Own(gun))
		if colorSlot() > #GunPaintCore.SlotsOf(gun) then colorSlot(1) end
		isBottom(false)
	end

	-- `new` on the gun: kept with the pass once the hand lets go (`isDone`), else drawn for this player alone.
	local function put(new: TPaints, isDone: boolean)
		local gun = gunNow()
		if not gun then return end
		paints(new)
		changed({ Kind = "Paint", Slot = "", Look = gun.Id, At = UiClock.Now(), IsDone = isDone })
		stir(1)
		if hasPass() and isDone then
			GunPaintController.Set(gun, new)
		else
			GunPaintController.Try(gun, new)
		end
	end

	local function change(edit: (old: ColorsCore.TPaint) -> ColorsCore.TPaint, isDone: boolean)
		local new = table.clone(paints())
		new[colorSlot()] = edit(new[colorSlot()] or ColorsCore.OWN)
		put(new, isDone)
	end

	-- A try-on goes back to what is kept.
	local function takeOff()
		for _, gun in DataCore.Weapons.All do
			GunPaintController.Try(gun, nil)
		end
	end

	local function shut()
		if not isUp() then return end
		isUp(false)
		stampNow(upAt)
		takeOff()
	end

	-- The gun as the colour panel knows a look.
	local look = derive(function(): any
		local gun = painted()
		if not gun then return nil end
		return {
			Id = gun.Id,
			Name = gun.Name,
			ModelName = GunPaintCore.MapOf(gun),
			Cosmetic = { Name = gun.Name, Colors = GunPaintCore.SlotsOf(gun) },
		}
	end)

	local actions = {
		Stir = stir,
		PickColorSlot = function(slot: number)
			if colorSlot() == slot then return end
			colorSlot(slot)
			isBottom(false)
			stampNow(colorSlotAt)
		end,
		-- As the locker's: the slot's own colour stands in for a top it has not got.
		SetGradient = function(isOn: boolean)
			local own = EquipmentParts.OwnColor(look(), colorSlot())
			change(function(old)
				if not isOn then return { Top = old.Top, Bottom = nil, Middle = old.Middle, Blend = old.Blend } end
				local top = old.Top or own
				return { Top = top, Bottom = old.Bottom or top, Middle = old.Middle, Blend = old.Blend }
			end, true)
			isBottom(isOn)
			stampNow(colorSlotAt)
		end,
		PickStop = function(isBottomNow: boolean)
			isBottom(isBottomNow)
			stampNow(colorSlotAt)
		end,
		SetColor = function(color: Color3?, isDone: boolean)
			if color and isDone then
				local kept = { ColorsCore.Flat(color).Top :: Color3 }
				for _, other in recent() do
					if #kept < RECENT and not ColorsCore.SameColor(other, color) then table.insert(kept, other) end
				end
				recent(kept)
			end
			change(function(old)
				if not color then return ColorsCore.OWN end
				local flat = ColorsCore.Flat(color).Top
				if isBottom() and old.Bottom then
					return { Top = old.Top, Bottom = flat, Middle = old.Middle, Blend = old.Blend }
				end
				return { Top = flat, Bottom = old.Bottom, Middle = old.Middle, Blend = old.Blend }
			end, isDone)
		end,
		SetFade = function(key: "Middle" | "Blend", value: number, isDone: boolean)
			change(function(old)
				local new = table.clone(old) :: any
				new[key] = math.clamp(math.round(value), 0, 100)
				return new
			end, isDone)
		end,
		RandomColors = function()
			local new = {}
			for index, swatch in ColorsCore.Harmony(#paints(), random) do
				new[index] = ColorsCore.FromSwatch(swatch)
			end
			put(new, true)
			uiSounds.Play("ReelStart")
		end,
		ResetColors = function()
			if ColorsCore.IsAllOwn(paints()) then
				uiSounds.Play("Back")
				return
			end
			put(table.create(#paints(), ColorsCore.OWN), true)
		end,
	}

	-- Another gun picked, or another look of it: its own paint is read, or the colours go with a look that keeps its own.
	vide.effect(function()
		state.Selected()
		state.Look()
		local canStill = canPaint()
		vide.untrack(function()
			if not isUp() then return end
			if canStill then
				read()
			else
				shut()
			end
		end)
	end)
	-- The pass bought with a paint tried on: it is kept.
	vide.effect(function()
		local has = hasPass()
		vide.untrack(function()
			if not has or not isUp() then return end
			if not ColorsCore.IsAllOwn(paints()) then put(paints(), true) end
		end)
	end)

	local function rows(places: Colors.TPlaces, isDrawn: () -> boolean, row: (number, { any }) -> any): Instance
		-- What the rows read of the locker's state.
		local locker = {
			Now = state.Now,
			ColorSlot = colorSlot,
			IsBottom = isBottom,
			ColorSlotAt = colorSlotAt,
			Changed = changed,
			RecentColors = recent,
		} :: any

		return Colors.Build(locker, actions :: any, {
			Look = look,
			Paints = paints,
			IsOn = isDrawn,
			Places = places,
			Row = row,
		})
	end

	return {
		IsUp = isUp,
		UpAt = upAt,
		CanPaint = canPaint,
		IsSelling = isSelling,
		Random = actions.RandomColors,
		Reset = actions.ResetColors,
		Toggle = function()
			if isUp() then
				shut()
				return
			end
			if not canPaint() then return end
			read()
			isUp(true)
			stampNow(upAt)
		end,
		Shut = shut,
		Settle = function()
			if not isUp() then return end
			isUp(false)
			upAt(-math.huge)
			takeOff()
		end,
		Build = function(places, isDrawn, row)
			return vide.show(Kept.Opened(isUp), function()
				return rows(places, isDrawn, row)
			end)
		end,
	}
end

return Paint
