-- The Banner Bearer form (PlanEnemies.md section 4, "Forms"; its standard Models.md 104): a wave body carrying its
-- family's standard on its back, the monsters round it moving faster. The server rolls it on a wave's body and hastes
-- the crowd round it (RoundService, EnemyMovementService); every client draws the one standard model on its bearer's
-- Torso (Client/Utils/bannerShow). Both sides read this.
local BannerCore = {}

-- Its number on the wire (Enemies.Added's form): 0 is none.
BannerCore.FORM = 1
-- The standard: a plain MeshPart under ReplicatedStorage.Models.Enemies (Assets/models/Enemies/Mummy/
-- export_standard.py).
BannerCore.MODEL = "MummyStandard"

-- Bodies within RADIUS studs of a bearer, the bearer too, walk HASTE times as fast.
BannerCore.RADIUS = 18
BannerCore.HASTE = 1.35
-- A wave body of a type that can bear it (MOUNTS) comes as a bearer one in CHANCE_IN, from wave FROM_ROUND, while
-- fewer than MOST bear one: a few leaders in a crowd, each worth finding.
BannerCore.CHANCE_IN = 30
BannerCore.FROM_ROUND = 4
BannerCore.MOST = 3

-- Where the standard's socket sits on each look's back, in that look's pixels up from its root on the floor and
-- forward (the generator's), and how far its pole leans back, degrees (banner.py's MOUNTS: change them together).
local MOUNT = table.freeze({ At = Vector3.new(0, 20.5, -7.5), Lean = 12 })
BannerCore.MOUNTS = table.freeze({
	Mummy = MOUNT,
	Mummy2 = MOUNT,
	Mummy3 = MOUNT,
	Mummy4 = MOUNT,
	-- the queen: her crown stands far behind her head
	Mummy5 = table.freeze({ At = Vector3.new(0, 20.5, -7.5), Lean = 16 }),
	MummyGuard = MOUNT,
	MummyPriest = MOUNT,
	MummyUshabti = table.freeze({ At = Vector3.new(0, 19.5, -7.5), Lean = 12 }),
	MummyEmbalmer = table.freeze({ At = Vector3.new(0, 29, -8.5), Lean = 12 }),
	MummyCat = table.freeze({ At = Vector3.new(0, 18, -6.4), Lean = 12 }),
	MummyCroc = table.freeze({ At = Vector3.new(0, 38, -8.6), Lean = 12 }),
	MummyFalcon = table.freeze({ At = Vector3.new(0, 26, -8.1), Lean = 12 }),
})
-- The standard's middle from its socket, in its own frame (export_standard.py prints it): Roblox places a MeshPart by
-- its middle.
BannerCore.SOCKET_TO_MIDDLE = CFrame.new(0, 4.0875, 0.140625)

-- The look a body of `enemyData` with `instanceId` wears (EnemiesController's rigKeyOf picks the same).
function BannerCore.LookOf(enemyData: any, instanceId: number): string
	local looks = enemyData.Looks
	if not looks or #looks < 2 then return enemyData.ModelName end

	return looks[instanceId % #looks + 1]
end

-- Whether a body of `enemyData` can bear the standard: a type with a mount on every look of it.
function BannerCore.CanBear(enemyData: any): boolean
	for _, look in enemyData.Looks or { enemyData.ModelName } do
		if not BannerCore.MOUNTS[look] then return false end
	end

	return true
end

-- The standard's middle on its bearer, from the bearer's Torso bone: `look` its look, `torsoRest` that bone's rest
-- place from the root. An enemy rig faces +Z in its own space (the generator's forward, as a yaw of 0 walks), so a
-- mount behind the body is -Z, and a lean back tips the pole's top toward -Z.
function BannerCore.FromTorso(look: string, torsoRest: Vector3): CFrame?
	local mount = BannerCore.MOUNTS[look]
	if not mount then return nil end
	local pixels = mount.At / 8
	local fromRoot = Vector3.new(-pixels.X, pixels.Y, pixels.Z)

	return CFrame.new(fromRoot - torsoRest) * CFrame.Angles(math.rad(-mount.Lean), 0, 0) * BannerCore.SOCKET_TO_MIDDLE
end

return table.freeze(BannerCore)
