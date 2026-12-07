-- A champion's crown receipt (Receipts.Crown: Leaderboards.Crowned), the shop's receipt card over the lobby, for rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/CrownReceipt.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 4 \
--     --controls '{"Crown": "KillsCrown"}' --dir <out>
-- Offer, when not "None", draws that shop offer's receipt instead (a bundle's lines, a cosmetic's on its own model).
-- The crown's mesh and map are the group's, which offline delivery refuses: each MeshPart is swapped for a Part with a
-- SpecialMesh reading the local copies (Assets/models/Equipment/meshes, fetch_meshes.py). The renderer needs
-- ROR_ROBLOX_CONTENT set for the viewport to draw. --time picks the moment: the card lands at 0.46 s, its lines are
-- all out past 2 s and CONTINUE is in past 3 s.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Receipt = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Receipt)
local Receipts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Receipts)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)

local source = vide.source
local create = vide.create

local MESHES = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/Equipment/meshes/"

for _, handle in ReplicatedStorage.Models.Equipment:GetDescendants() do
	if not handle:IsA("MeshPart") then continue end
	local surface = handle:FindFirstChildOfClass("SurfaceAppearance")
	local stand = Instance.new("Part")
	stand.Name = handle.Name
	stand.Size = handle.Size
	stand.CFrame = handle.CFrame
	stand.CanCollide = false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = MESHES .. string.match(handle.MeshId, "%d+")
	local map = if surface then surface.ColorMapContent.Uri else handle.TextureID
	mesh.TextureId = if map and map ~= "" then MESHES .. string.match(map, "%d+") .. ".png" else ""
	mesh.Parent = stand
	for _, child in handle:GetChildren() do
		if not child:IsA("SurfaceAppearance") then child.Parent = stand end
	end
	stand.Parent = handle.Parent
	handle:Destroy()
end

local function noop() end

return {
	vide = vide,
	controls = {
		Crown = { "KillsCrown", "WaveCrown", "GrandCrown" },
		Offer = { "None", "StarterPack", "LichBundle" },
	},
	story = function(props)
		local offer = ShopCore.ByName[props.controls.Offer()]
		local receipt = if offer
			then Receipts.Build(offer, { Giver = "", Refund = 0, IsRestricted = false })
			else Receipts.Crown(ECosmeticsIds[props.controls.Crown()]) :: any
		local at = os.clock()
		local state = {
			Scale = source(1),
			ReceiptNow = source(at),
			ReceiptPlan = source(Receipts.Plan(receipt, at)),
			ReceiptLeftAt = source(math.huge),
			ReceiptCalledAt = source(-math.huge),
		}
		local connection = RunService.Heartbeat:Connect(function()
			state.ReceiptNow(os.clock())
		end)
		vide.cleanup(function()
			connection:Disconnect()
		end)

		return create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(1920, 1080),
			Receipt.Build(state :: any, receipt, { Press = noop, Continue = noop }),
		})
	end,
}
