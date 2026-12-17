-- The contract every mission answers on this client (Kinds/*, one for each of MissionsService's). A kind owns the
-- drawing of its mission's pieces and listens to its own network events; init.luau owns the Ignis lifecycles, the frame
-- step, which mission the run has and the HUD's word of it. A stage is two bars on the HUD's plate whatever the mission.

-- A stage as the HUD's plate draws it (HudController/MissionPanel): whether one is on, and its two bars (0 to 1: a pair
-- of crystals' health; the drill's fuel and its health). The drill's says more: whether it is broken down, how many
-- players repair it, and whether this one stands in its ring.
export type TStageBar = {
	IsUp: boolean,
	Places: { { State: number, Health: number } },
	IsDown: boolean?,
	Repairers: number?,
	IsInRing: boolean?,
}

export type TMissionKind = {
	-- Its data's Name.
	Name: string,
	-- What the HUD's plate draws of a stage, and (), as one comes on; and (whether it is done), as it ends (false: taken
	-- away).
	Bar: TStageBar,
	OnStarted: any,
	OnEnded: any,
	-- Once a frame (PreRender).
	Step: () -> (),
	-- The run has no mission any more, or takes one on: nothing of it is left.
	Clear: () -> (),
}

return nil
