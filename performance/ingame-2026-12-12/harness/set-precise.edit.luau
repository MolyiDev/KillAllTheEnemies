-- Run once in the Game place's Edit DataModel (Studio MCP execute_luau), then save: every enemy template but the bosses
-- drawn at full detail. A homed rig's mesh stands far off the camera (EnemiesController's homeRig), where Automatic
-- fidelity would draw its least detail, and a game script cannot write RenderFidelity. Done 2026-12-12 (version 1507).
local folder = game:GetService("ReplicatedStorage").Models.Enemies
local changed = 0
for _, model in folder:GetChildren() do
	if model.Name == "SpiderQueen" or model.Name == "TRex" then continue end
	for _, part in model:GetDescendants() do
		if part:IsA("MeshPart") and part.RenderFidelity ~= Enum.RenderFidelity.Precise then
			part.RenderFidelity = Enum.RenderFidelity.Precise
			changed += 1
		end
	end
end
return changed
