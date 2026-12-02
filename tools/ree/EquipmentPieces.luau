--!nocheck
-- What the game's own code makes of the equipment's model file: for every piece and each of its looks, clones its
-- accessories with equipmentPieces.Clone and welds them to an R6 stand-in, and prints each SurfaceAppearance's
-- ResampleMode as the file carries it and as the copy has it, and any accessory the body has no attachment for. Run
-- it after Assets/models/Equipment/build.sh (Models.md section 22), from the repo root:
--   ree run --harness tools/ree/EquipmentPieces.luau --seconds 0.02 --offline \
--     --context '{"Model":"<absolute path of equipment_models.rbxm>"}' \
--     --mount ReplicatedStorage/Packages=Packages --mount ReplicatedStorage/Types=src/Global/Types \
--     --mount ReplicatedStorage/Data=src/Global/Data --mount ReplicatedStorage/GlobalShared=src/Global/Shared \
--     --mount ReplicatedStorage/GlobalClient=src/Global/Client 2>&1 | grep -o '"message":"[^"]*"'
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- An R6 body's parts and the attachments the pieces are worn by, where a standard body has them.
local BODY = {
	Head = { HatAttachment = Vector3.new(0, 0.6, 0) },
	Torso = { WaistCenterAttachment = Vector3.new(0, -1, 0) },
	["Left Arm"] = { LeftShoulderAttachment = Vector3.new(0, 1, 0) },
	["Right Arm"] = { RightShoulderAttachment = Vector3.new(0, 1, 0) },
	["Left Leg"] = { LeftFootAttachment = Vector3.new(0, -1, 0) },
	["Right Leg"] = { RightFootAttachment = Vector3.new(0, -1, 0) },
}

return function(Context)
	local models = Instance.new("Folder")
	models.Name = "Models"
	models.Parent = ReplicatedStorage
	local mounted = Context.Mount("ReplicatedStorage/EquipmentSource", Context.Model)
	-- The mount is the file's root folder under the mount's own name.
	local equipment = mounted:FindFirstChild("Equipment", true) or mounted
	equipment.Name = "Equipment"
	equipment.Parent = models

	local inFile = {}
	for _, surface in equipment:GetDescendants() do
		if surface:IsA("SurfaceAppearance") then
			local mode = surface.ResampleMode.Name
			inFile[mode] = (inFile[mode] or 0) + 1
		end
	end
	for mode, count in inFile do
		print(`the file: {count} SurfaceAppearances {mode}`)
	end

	local body = Instance.new("Model")
	for name, attachments in BODY do
		local part = Instance.new("Part")
		part.Name = name
		part.Parent = body
		for attachmentName, at in attachments do
			local attachment = Instance.new("Attachment")
			attachment.Name = attachmentName
			attachment.Position = at
			attachment.Parent = part
		end
	end

	local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
	local equipmentPieces = require(ReplicatedStorage.GlobalClient.Utils.equipmentPieces)
	for _, item in EquipmentCore.All do
		for look = 0, #(item.Skins or {}) do
			local worn = EquipmentCore.Look(item, look)
			local parts, modes = {}, {}
			for _, accessory in equipmentPieces.Clone(worn) do
				local piece = equipmentPieces.Attach(body, accessory, body)
				if not piece then
					print(`  {worn.ModelName}.{accessory.Name}: NOT WORN (no attachment on the body)`)
					continue
				end
				local surface = piece.Handle:FindFirstChildOfClass("SurfaceAppearance")
				table.insert(parts, `{accessory.Name} on {piece.BodyAttachment.Parent.Name}`)
				modes[if surface then surface.ResampleMode.Name else "no SurfaceAppearance"] = true
			end
			local seen = {}
			for mode in modes do
				table.insert(seen, mode)
			end
			print(`{item.Name} ({worn.Skin or "its own look"}), {worn.ModelName}: {table.concat(parts, ", ")}: {table.concat(seen, " / ")}`)
		end
	end
end
