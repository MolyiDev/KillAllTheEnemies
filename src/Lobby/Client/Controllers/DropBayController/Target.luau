-- Where a launch falls: as the pods go, the place's planet is turned (on this client, out of sight under the floor) to
-- bring the party's mission under them, and its place lit on the ground in the mission's colour. Put back if the launch
-- goes nowhere. A plain module: DropBayController aims it as this player's bay launches and steps it while they ride.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Turn = require(script.Parent.Parent.MissionMapController.Turn)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local TData = require(ReplicatedStorage.Types.TData)

local SOFT = "rbxassetid://131076345923453"
local FRAME = "rbxassetid://75984748419851"
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- In studs on the place's ground, standing LIFT over it: its light, its mark, and the echo running out of it.
	LIFT = 16,
	GLOW = 520,
	MARK = 170,
	ECHO = 380,
	ECHO_SECONDS = 0.75,
	GLOW_CLEAR = 0.55,
	MARK_CLEAR = 0.1,
	ECHO_CLEAR = 0.25,
})

local Target = {}

-- The planet's pieces that turn, as they stood, and the marks on its ground; nil while nothing is aimed.
export type TAimed = {
	Rest: { [BasePart]: CFrame },
	Folder: Folder,
	Echo: Part,
	EchoDecal: Decal,
	-- The place on the ground, its Y straight up.
	Ground: CFrame,
}

local function slab(folder: Folder, size: number, texture: string, color: Color3, clear: number): (Part, Decal)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(size, 1, size)
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Top
	decal.Texture = texture
	decal.Color3 = color
	decal.Transparency = clear
	decal.Parent = part
	part.Parent = folder
	return part, decal
end

-- Brings `mission`'s place under `middle` (the bay's), for a view whose up is `front`. nil in a place with no planet.
function Target.Aim(mission: TData.TMission, middle: Vector3, front: Vector3): TAimed?
	local planet = Workspace:FindFirstChild("Planet")
	local globe = if planet then planet:FindFirstChild("Globe") else nil
	if not planet or not globe or not globe:IsA("BasePart") then return nil end
	-- The planet itself, not the mission map's: every mission of a map falls at the one place it is.
	local at = MissionsCore.MapOf(mission).At or mission.At
	local place = Turn.Place(at.Yaw, at.Pitch)
	local centre = globe.Position
	local out = (middle - centre).Unit
	local turned = CFrame.lookAt(Vector3.zero, -out, front).Rotation * Turn.At(place.Yaw, place.Pitch)
	local rest: { [BasePart]: CFrame } = {}
	for _, name in { "Globe", "Clouds" } do
		local piece = planet:FindFirstChild(name)
		if not piece or not piece:IsA("BasePart") then continue end
		rest[piece] = piece.CFrame
		piece.CFrame = CFrame.new(piece.Position) * turned
	end

	local folder = Instance.new("Folder")
	folder.Name = "LaunchTarget"
	local radius = globe.Size.X / 2
	local ground = CFrame.new(centre + out * (radius + Tune.LIFT))
	local glow = slab(folder, Tune.GLOW, SOFT, mission.Accent, Tune.GLOW_CLEAR)
	local mark = slab(folder, Tune.MARK, FRAME, mission.Accent, Tune.MARK_CLEAR)
	local echo, echoDecal = slab(folder, Tune.MARK, FRAME, mission.Accent, 1)
	glow.CFrame = ground
	mark.CFrame = ground + UP * 2
	echo.CFrame = ground + UP * 3
	folder.Parent = Workspace

	return { Rest = rest, Folder = folder, Echo = echo, EchoDecal = echoDecal, Ground = ground }
end

-- `t` seconds into the launch.
function Target.Step(aimed: TAimed, t: number)
	local beat = (t % Tune.ECHO_SECONDS) / Tune.ECHO_SECONDS
	local wide = Tune.MARK + Tune.ECHO * (1 - (1 - beat) ^ 3)
	aimed.Echo.Size = Vector3.new(wide, 1, wide)
	aimed.EchoDecal.Transparency = Tune.ECHO_CLEAR + (1 - Tune.ECHO_CLEAR) * beat
end

function Target.Clear(aimed: TAimed)
	for piece, cframe in aimed.Rest do
		piece.CFrame = cframe
	end
	aimed.Folder:Destroy()
end

return Target
