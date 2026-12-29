-- The map's own parts as the lava's stages take them: found by the field's rows (folder, name and middle), and taken out of this client's world for as long as
-- any stage has them out. One stage is built while the one before still stands, so each takes them under a name of its own, and a part comes back only when
-- the last of them lets go: nothing of the map is seen to blink as one gives way to the other.
local Workspace = game:GetService("Workspace")

local MapParts = {}

type TRow = { [string]: any }
type TOut = { Home: Instance?, By: { [any]: true } }

-- Matched by where they are, this near.
local NEAR = 0.06

-- The arena they are of, all of its parts and by folder and whole studs of X.
local arena: Instance? = nil
local all: { BasePart } = {}
local inFolder: { [string]: { BasePart } } = {}
local byFolder: { [string]: { [number]: { BasePart } } } = {}
local out: { [Instance]: TOut } = {}
local hidden: { [BasePart]: { [any]: true } } = {}

-- Read once a map; `rest` between two of them.
function MapParts.Read(rest: () -> ())
	local now = Workspace:FindFirstChild("Arena")
	if now == arena then return end
	arena = now
	table.clear(all)
	table.clear(byFolder)
	table.clear(inFolder)
	for _, folder in if now then now:GetChildren() else {} do
		local index: { [number]: { BasePart } } = byFolder[folder.Name] or {}
		byFolder[folder.Name] = index
		local own = inFolder[folder.Name] or {}
		inFolder[folder.Name] = own
		local things = folder:GetDescendants()
		table.insert(things, folder)
		for _, part in things do
			if not part:IsA("BasePart") then continue end
			rest()
			table.insert(all, part)
			table.insert(own, part)
			local key = math.floor(part.Position.X)
			local list = index[key]
			if not list then
				list = {}
				index[key] = list
			end
			table.insert(list, part)
		end
	end
end

-- Those of one of its folders, out of the world or not.
function MapParts.Of(name: string): { BasePart }
	return inFolder[name] or {}
end

function MapParts.All(): { BasePart }
	return all
end

-- The map is another, or as it was: read again the next time.
function MapParts.Forget()
	arena = nil
	table.clear(all)
	table.clear(byFolder)
	table.clear(inFolder)
end

-- The part each row names, in the rows' order; one that is not there is left out.
function MapParts.Find(rows: { TRow }): { BasePart }
	local found = {}
	-- Two crossed bars have one middle: each row takes one of its own.
	local claimed: { [BasePart]: boolean } = {}
	for _, row in rows do
		local index = byFolder[row.folder] or {}
		local at = Vector3.new(row.at[1], row.at[2], row.at[3])
		local size = Vector3.new(row.size[1], row.size[2], row.size[3])
		local best: BasePart? = nil
		for key = math.floor(at.X - NEAR), math.floor(at.X + NEAR) do
			if best then break end
			for _, part in index[key] or {} do
				if claimed[part] or part.Name ~= row.name or (part.Position - at).Magnitude > NEAR then continue end
				if (part.Size - size).Magnitude > NEAR then continue end
				best = part
				break
			end
		end
		if not best then continue end
		claimed[best] = true
		table.insert(found, best)
	end
	return found
end

-- Out of the world, for `by`. Hidden alone its Textures would go on being drawn, a draw call each.
function MapParts.Out(by: any, thing: Instance)
	local row = out[thing]
	if not row then
		row = { Home = thing.Parent :: Instance?, By = {} }
		out[thing] = row
		thing.Parent = nil
	end
	row.By[by] = true
end

-- Hidden and no more, for `by`, but for its pictures: ground, which this player's own body stands on.
function MapParts.Hide(by: any, part: BasePart)
	local row = hidden[part]
	if not row then
		row = {}
		hidden[part] = row
		part.LocalTransparencyModifier = 1
	end
	row[by] = true
end

-- A copy of it that only moves.
function MapParts.Copy(part: BasePart): BasePart
	local made = part:Clone()
	for _, child in made:GetDescendants() do
		if child:IsA("Light") or child:IsA("ParticleEmitter") then child:Destroy() end
	end
	made.LocalTransparencyModifier = 0
	made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch, made.CastShadow = true, false, false, false, false
	return made
end

-- All that `by` had out or hidden: back, but for what another still has.
function MapParts.Release(by: any)
	for part, row in hidden do
		row[by] = nil
		if next(row) then continue end
		hidden[part] = nil
		part.LocalTransparencyModifier = 0
	end
	for thing, row in out do
		row.By[by] = nil
		if next(row.By) then continue end
		out[thing] = nil
		-- Its map may be gone already.
		pcall(function()
			thing.Parent = row.Home
		end)
	end
end

return MapParts
