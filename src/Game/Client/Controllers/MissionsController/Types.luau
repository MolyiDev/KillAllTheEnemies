-- The contract every mission answers on this client (Kinds/*, one for each of MissionsService's). A kind owns the
-- drawing of its mission's pieces and listens to its own network events; init.luau owns the Ignis lifecycles, the frame
-- step, which mission the run has and the HUD's word of it. A stage is two bars on the HUD's plate whatever the mission.

-- A stage as the HUD's plate draws it (HudController/MissionPanel): whether one is on, and its bars (0 to 1: a pair
-- of crystals' health; the drill's fuel and its health; the piece of armor the T-Rex is out with). The drill's says more:
-- whether it is broken down, how many players repair it, and whether this one stands in its ring. And the T-Rex's: which
-- piece (BossesCore.ARMOR), and whether he is out, cracked or gone under with it whole (Kinds/TRex's EStand). Rescue Bravo's: its word (Kinds/Bravo's
-- EWord).
export type TStageBar = {
	IsUp: boolean,
	Places: { { State: number, Health: number } },
	IsDown: boolean?,
	Repairers: number?,
	IsInRing: boolean?,
	Piece: number?,
	Stand: number?,
	Rescue: number?,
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
	-- A story scene plays on its ground (true), or is over: its pieces are out of sight meanwhile. Nil: it stands nothing
	-- a scene's camera would see.
	SetHidden: ((isHidden: boolean) -> ())?,
	-- The run has no mission any more, or takes one on: nothing of it is left.
	Clear: () -> (),
}

return nil
