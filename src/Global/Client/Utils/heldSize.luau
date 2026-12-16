-- A gun's own model at the size it is held in a match (the armoury's show room, a weapon pad): its length along its
-- barrel (GunsCore.FindAxes) the data's Length, as GlobalServer/Utils/buildGunTool makes the Tool. A book is built at
-- its model's own size.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local TData = require(ReplicatedStorage.Types.TData)

local CORNERS = table.freeze({
	Vector3.new(-1, -1, -1),
	Vector3.new(-1, -1, 1),
	Vector3.new(-1, 1, -1),
	Vector3.new(-1, 1, 1),
	Vector3.new(1, -1, -1),
	Vector3.new(1, -1, 1),
	Vector3.new(1, 1, -1),
	Vector3.new(1, 1, 1),
})

return function(model: Model, gun: TData.TGun)
	if not gun.Length or gun.Hold == "Book" then return end
	local frame = GunsCore.FindAxes(model, gun)
	local low, high = math.huge, -math.huge
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		local half = part.Size / 2
		for _, corner in CORNERS do
			local along = frame:PointToObjectSpace(part.CFrame * (half * corner)).X
			low = math.min(low, along)
			high = math.max(high, along)
		end
	end
	if high > low then model:ScaleTo(model:GetScale() * gun.Length / (high - low)) end
end
