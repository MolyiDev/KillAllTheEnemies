-- A map's silk laid in its `Silk` folder: the meshes tools/maps/webs.py makes, each where it stands (`parts`: name, middle,
-- size, mesh). Seen and nothing else: it stops no body, no shot and no ray, and casts no shadow.
-- A web is there twice: solid, and `<name>Far`, a picture on a sheet, which stands unseen until a client shows it instead
-- (Client/Utils/mapSilk). The roof's cobwebs (`Corners<n>`) are pictures alone.
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame, Color3, Enum =
	roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum

export type TPart = {
	name: string,
	at: { number },
	size: { number },
	triangles: number,
	mesh: string,
	-- Which of the pictures it wears; nil: solid silk.
	picture: string?,
	turn: { number }?,
	-- Its mesh's own size, where it is laid at another.
	whole: { number }?,
}
-- By name: `silk` the solid threads' paint, `light` what of any of it has a light of its own (all), and the far looks' own.
export type TPictures = { [string]: string }

local silk = {}

-- A faint light of its own: in the cave's shade plain silk is a dull violet.
local GLOW, GLOW_INK = 0.3, Color3.fromRGB(196, 214, 255)
local FAR, BEADS = "Far$", "Beads$"
-- Seen with its picture too, as mapSilk keeps it.
local KEPT = "ThroneBeads"

-- `isFar`: laid as it is seen from far, for the tools' pictures of it. `packs`: each pair of maps' texture pack, by their ids.
function silk.Lay(
	map: any,
	parts: { TPart },
	pictures: TPictures,
	glow: number?,
	isFar: boolean?,
	packs: TPictures?
): any
	local folder = Instance.new("Folder")
	folder.Name = "Silk"
	-- The webs that are there twice, by the solid one's name.
	local hasFar = {}
	for _, piece in parts do
		local name, isPicture = string.gsub(piece.name, FAR, "")
		if isPicture > 0 then hasFar[name] = true end
	end
	local function idOf(picture: string): string
		return string.match(pictures[picture], "%d+") or ""
	end
	for _, piece in parts do
		local part: any = Instance.new("MeshPart")
		local whole, turn = piece.whole or piece.size, piece.turn
		part.Name = piece.name
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.CollisionFidelity = Enum.CollisionFidelity.Box
		-- A thread is two faces and a picture's sheet one: both are drawn on both sides.
		part.DoubleSided = true
		-- As light as it reads already: the engine's own lighter copies tear thin threads.
		part.RenderFidelity = Enum.RenderFidelity.Precise
		part.MeshId = piece.mesh
		part.InitialSize = Vector3.new(whole[1], whole[2], whole[3])
		part.Size = Vector3.new(piece.size[1], piece.size[2], piece.size[3])
		part.CFrame = CFrame.new(piece.at[1], piece.at[2], piece.at[3])
		if turn then part.CFrame = CFrame.new(piece.at[1], piece.at[2], piece.at[3], table.unpack(turn)) end
		local web, isBeads = string.gsub(piece.name, BEADS, "")
		isBeads = isBeads > 0
		part.Color = Color3.fromHex(if isBeads then "d6d4cc" else "e6e5df")
		part.Material = if isBeads then Enum.Material.Neon else Enum.Material.SmoothPlastic
		if not isBeads then
			local skin: any = Instance.new("SurfaceAppearance")
			local picture = piece.picture or "silk"
			skin.ColorMap = pictures[picture]
			if piece.picture then skin.AlphaMode = Enum.AlphaMode.Transparency end
			skin.EmissiveMaskContent = roblox.Content.fromUri(pictures.light)
			skin.EmissiveTint = GLOW_INK
			skin.EmissiveStrength = glow or GLOW
			local pack = if packs then packs[`{idOf(picture)},{idOf("light")}`] else nil
			if pack then skin.TexturePack = pack end
			skin.Parent = part
		end
		-- Of a web that is there twice, the look not asked for is unseen.
		local isUnseen = false
		if string.find(piece.name, FAR) then
			isUnseen = not isFar
		elseif hasFar[web] and piece.name ~= KEPT then
			isUnseen = isFar == true
		end
		part.Transparency = if isUnseen then 1 else 0
		part.Parent = folder
	end
	folder.Parent = map
	return folder
end

return silk
