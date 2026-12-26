-- The line GOOBER says over the HUD (DialogueController's, out of a scene) stands over the Gold counter, and the toast
-- under the crosshair (HudController/Toast) rises out of its way while it is up: where its top stands is kept here for
-- both, in px at 1080 (under the HUD's scale) over the screen's bottom, and what stands between it and the counter. The
-- potions banner (MutationController) stands there too: it comes once neither is up, and the next toast waits for it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)

type TTop = {
	-- Where the line's top stood and stands (0: no line), and when it changed (UiClock time).
	From: number,
	To: number,
	At: number,
}

local hudLine = {}

-- Px at 1080 between the Gold counter's top (its brackets' included) and the line's lowest edge.
hudLine.OVER_GOLD = 18
-- And what is on the counter under the line, its gap with it: the first-person health bar (Hotbar writes it), or 0.
hudLine.Raised = 0
-- When the toast up has gone (UiClock; HudController's), whether the potions banner is up, and a toast that cannot wait
-- for it (a weapon just bought) asking it to go.
hudLine.ToastUntil = -math.huge
hudLine.IsBannerUp = false
hudLine.IsBannerCut = false
-- Whether the squad screen is open (HudController's): the line stands under it.
hudLine.IsSquadUp = false

-- Seconds what makes room takes to get there: about the face's slam, so the two never meet.
local MOVE_SECONDS = 0.14

local top = vide.source({ From = 0, To = 0, At = -math.huge } :: TTop)

-- The line's top now `px` over the screen's bottom (0: gone), at UiClock time `now`.
function hudLine.Set(px: number, now: number)
	local current = top()
	if px == current.To then return end
	top({ From = current.To, To = px, At = now })
end

-- Whether a line is up.
function hudLine.IsUp(): boolean
	return top().To > 0
end

-- How far a piece whose bottom stands `bottom` px over the screen's bottom must rise at `now` to stand `gap` px over the
-- line, eased from where it stood. Reactive: read in a vide derive, it runs again as the line comes and goes.
function hudLine.RoomAt(now: number, bottom: number, gap: number): number
	local current = top()
	local from = if current.From > 0 then math.max(0, current.From + gap - bottom) else 0
	local to = if current.To > 0 then math.max(0, current.To + gap - bottom) else 0
	local u = Motion.Decelerate(math.clamp((now - current.At) / MOVE_SECONDS, 0, 1))
	return from + (to - from) * u
end

return hudLine
