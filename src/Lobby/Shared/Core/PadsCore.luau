-- The queue pads and their drop bays, as both sides see them. A pad is a Part under Workspace.Lobby.Pads, a Model whose
-- ModelStreamingMode is Persistent (set in Studio): the lobby streams, and a client must hold every pad all the time,
-- to light it, hang its board and know which one it stands on. The first player on an empty pad is its host and
-- picks the party (mission, difficulty, size, access), with whoever they invite voting beside them; the rest who step on
-- once it is made are its party. Each member is sat in a drop pod in the bay behind the pad, and when its countdown runs
-- out the pods fall through their hatches and the party is teleported into a match together.
--
-- Pads are numbered by NAME ORDER on both sides, which is what lets the network name a pad with one byte.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PadsCore = {}

-- A pad's phase, as the network carries it.
PadsCore.EPhase = table.freeze({
	Empty = 0,
	-- The host is picking the party; only who they invited can join yet.
	Choosing = 1,
	Open = 2,
	Teleporting = 3,
})

-- Why a step onto a pad was refused, as the network carries it.
PadsCore.ERefusal = table.freeze({
	Locked = 1,
	FriendsOnly = 2,
	NoFreePad = 3,
	-- Its host is still picking the party.
	Busy = 4,
	-- To the host himself: he took longer than CHOOSE_SECONDS to pick and was taken off.
	Idle = 5,
	-- JOIN on an invite that had run out, or whose party had left or broken up.
	Expired = 6,
})

-- What came of an invite, as the network carries it to the player who sent it.
PadsCore.EInvite = table.freeze({
	Sent = 1,
	Joined = 2,
	Declined = 3,
	-- On a pad already (this one or another).
	InParty = 4,
	Full = 6,
	-- Not ready for it: still loading, or between bodies.
	Away = 7,
})

-- How long an invite stands, and how long a party that was turned down waits before it may invite that player again,
-- in seconds.
PadsCore.INVITE_SECONDS = 20
PadsCore.INVITE_DECLINED_SECONDS = 30

-- TBD (GDD 23: party-size limit). The arena's own server size must be at least this.
PadsCore.MAX_PLAYERS = 4
-- What the host's menu opens on.
PadsCore.DEFAULT_PLAYERS = 4

-- Seconds a host has to pick the party before he is taken off the pad, so an idle player never holds one. A friend
-- coming in starts it over, up to CHOOSE_MOST in all.
PadsCore.CHOOSE_SECONDS = 30
PadsCore.CHOOSE_MOST = 90
-- What a host who asks to buy a mission is given for Roblox's dialog, asked before CHOOSE_MOST is up: taken off the pad
-- under it, they would not see what they paid for open.
PadsCore.BUY_SECONDS = 60
-- Seconds from the host starting the party to the teleport, and what it drops to once the pad is full or the host
-- presses START NOW (shown while more than that is left).
PadsCore.COUNTDOWN_SECONDS = 15
PadsCore.FULL_COUNTDOWN_SECONDS = 3
-- What the host's one press a party adds. A party that fills after it keeps its time.
PadsCore.ADD_SECONDS = 15
-- How tall the zone above a pad's top face is.
PadsCore.ZONE_HEIGHT = 8
-- A body is on a pad once its feet reach the edge: its root is this far (studs) outside the zone then.
PadsCore.STEP_REACH = 1

-- Behind each pad stands its drop bay: a pod a place, side by side, each standing on the hatch it falls through as the
-- party leaves. The bays are built into the place (Workspace.Lobby.DropBays, tools/lobby/drop_bays.py, which cuts the
-- hatches where these say: change both together). Each pod's frame in pad space on the pad's top face (its floor
-- under its middle, level with the hall's; the pad's +Z is the way out, and a pod's door looks along its own -Z, so
-- each is turned half round), by the order members take them: the host's two in the middle, the rest outside. A pod
-- stands POD_PITCH from the next: a hatch wide enough for its folded legs (5.26 studs out at its corners) and a strip of
-- floor between two hatches.
local POD_PITCH = 11.3
local POD_BACK = -21
local POD_DROP = -0.4
local FACING = CFrame.Angles(0, math.pi, 0)
PadsCore.PODS = table.freeze({
	CFrame.new(-POD_PITCH / 2, POD_DROP, POD_BACK) * FACING,
	CFrame.new(POD_PITCH / 2, POD_DROP, POD_BACK) * FACING,
	CFrame.new(-POD_PITCH * 1.5, POD_DROP, POD_BACK) * FACING,
	CFrame.new(POD_PITCH * 1.5, POD_DROP, POD_BACK) * FACING,
})
-- How whoever sits in each place sits (podClips.POSES), the black body waiting there (Party/Ghosts) as the player who
-- takes it: two sat back, two out at the door, no two alike.
PadsCore.POSES = table.freeze({ "PoseLean", "PoseDoor", "PoseBoss", "PoseEdge" })
-- A member's root in its pod's frame (podClips.SEAT_ROOT): the pose's clip carries the body from there.
PadsCore.SEAT = CFrame.new(0, 3.5, -0.4)
-- The bay's box in pad space, from the pad's top face up: half its width, how far back and forward of the pad's
-- middle it reaches, and its height. A body in it belongs to the pad's party.
PadsCore.BAY = table.freeze({ HalfX = 23.25, Back = -27, Front = -14, Height = 14 })
-- Seconds from the countdown's end to the teleport: the pods shut, the hatches open and they fall (DropBayController
-- plays it, LobbyService waits it out).
PadsCore.LAUNCH_SECONDS = 3.95

type TZone = {
	-- World to the pad's own space.
	ToPad: CFrame,
	HalfX: number,
	HalfZ: number,
	-- The zone's floor and ceiling over the pad's middle, in its own space.
	Bottom: number,
	Top: number,
}

local pads: { BasePart }? = nil
-- Each pad's zone, worked out on its first check.
local zones: { [BasePart]: TZone } = {}

-- Every pad, in name order. Index into this is the pad's network number (1-based; 0 means none).
function PadsCore.GetPads(): { BasePart }
	if pads then return pads end
	-- A client's scripts can start before the place has finished arriving: the Pads folder is there, its parts not yet
	-- (a playtest built the lobby with no pads at all, so no queue, board or pad light ever showed).
	if RunService:IsClient() and not game:IsLoaded() then game.Loaded:Wait() end
	local list = {}
	local lobby = Workspace:WaitForChild("Lobby", 10)
	local folder = if lobby then lobby:WaitForChild("Pads", 10) else nil
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("BasePart") then list[#list + 1] = child end
		end
	end

	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)

	-- An empty list is not kept: the next caller looks again.
	if #list > 0 then pads = list end
	return list
end

-- Whether a point stands on the pad: inside its footprint and within ZONE_HEIGHT above its top face, or no further than
-- `slack` studs outside that.
-- Called per pad per body every frame, so it reads the zone kept for the pad, never the part's properties: pads never
-- move or resize while the place runs.
function PadsCore.IsOnPad(pad: BasePart, point: Vector3, slack: number?): boolean
	local zone = zones[pad]
	if not zone then
		local half = pad.Size / 2
		zone = {
			ToPad = pad.CFrame:Inverse(),
			HalfX = half.X,
			HalfZ = half.Z,
			Bottom = half.Y - 1,
			Top = half.Y + PadsCore.ZONE_HEIGHT,
		}
		zones[pad] = zone
	end

	local reach = slack or 0
	local localPoint = zone.ToPad * point
	if math.abs(localPoint.X) > zone.HalfX + reach or math.abs(localPoint.Z) > zone.HalfZ + reach then return false end
	return localPoint.Y >= zone.Bottom - reach and localPoint.Y <= zone.Top + reach
end

-- Whether a point is the pad's party's: on the pad, or in its drop bay behind it (a member sits in a pod there).
function PadsCore.IsInParty(pad: BasePart, point: Vector3): boolean
	if PadsCore.IsOnPad(pad, point) then return true end
	local zone = zones[pad]
	local bay = PadsCore.BAY
	local localPoint = zone.ToPad * point
	if math.abs(localPoint.X) > bay.HalfX or localPoint.Z < bay.Back or localPoint.Z > bay.Front then return false end
	return localPoint.Y >= zone.Bottom - 1 and localPoint.Y <= zone.Bottom + 1 + bay.Height
end

-- Place `index`'s pod in the world: the floor under its middle, its door toward the pad's front.
function PadsCore.PodAt(pad: BasePart, index: number): CFrame
	return pad.CFrame * CFrame.new(0, pad.Size.Y / 2, 0) * PadsCore.PODS[index]
end

-- Where place `index`'s member's root is held: in its pod's seat, facing out of its door.
function PadsCore.SeatAt(pad: BasePart, index: number): CFrame
	return PadsCore.PodAt(pad, index) * PadsCore.SEAT
end

return PadsCore
