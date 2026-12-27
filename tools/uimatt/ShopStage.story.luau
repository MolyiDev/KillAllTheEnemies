-- The shop hero's 3D scenes alone (ShopController/Stage), for the bench: each class bundle in each
-- look. The guns' and the equipment's meshes and maps are the group's, which offline delivery refuses, so each MeshPart
-- is swapped for a Part with a SpecialMesh reading the local copies (Assets/models/Guns/meshes,
-- Assets/models/Equipment/meshes, the BlockyPack's exports).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
-- The shop's stage loads enemyImpacts, which waits for the place's effect templates; Rojo does not serve them, so
-- offline a stand-in folder lets the requires below finish (the effects draw nothing here).
if not ReplicatedStorage:FindFirstChild("Effects") then
	local effects = Instance.new("Folder")
	effects.Name = "Effects"
	effects.Parent = ReplicatedStorage
end

local vide = require(ReplicatedStorage.Packages.vide)
local Stage = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Stage)

local create = vide.create
local source = vide.source

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/"
local GUN_MAPS = {
	["100036537405007"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Ak47/color.png",
	["123122571772995"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/AutoShotgun/color.png",
	["118287382277454"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/AutoShotgun/123122571772995.png",
	["79352291224943"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Boombox/color.png",
	["77132177126499"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/Boombox/79352291224943.png",
	["82417911516670"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/DiceCup/color.png",
	["109722023054069"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/DiceCup/82417911516670.png",
	["77315466553164"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/DoubleAxe/color.png",
	["90086182657929"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/DoubleAxe/77315466553164.png",
	["108285453674022"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/DoubleBarrel/color.png",
	["109360408598305"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Dragunov/color.png",
	["88845710480669"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/ElectricGuitar/color.png",
	["104695587031404"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/ElectricGuitar/88845710480669.png",
	["129402492315711"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/EyeBook/color.png",
	["84155453037912"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Fireball/color.png",
	["123713033319783"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/Fireball/84155453037912.png",
	["122200788575353"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Glock19/color.png",
	["121005174255654"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/GrenadeLauncher/color.png",
	["138221577822876"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/GrenadeLauncher/121005174255654.png",
	["89575622716420"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/HandCrossbow/color.png",
	["135199187894790"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/HandCrossbow/89575622716420.png",
	["118413824462244"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/LaserCannon/color.png",
	["74764439522671"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/LaserCannon/118413824462244.png",
	["103772031026569"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/LightningStaff/color.png",
	["91238016603514"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/LightningStaff/103772031026569.png",
	["84528452383930"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/M107/color.png",
	["97882098715787"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/M16/color.png",
	["133912397940449"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/M249/color.png",
	["112341633689368"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/M249/133912397940449.png",
	["118799712711918"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/MultiPistol/color.png",
	["92998236747442"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/MultiPistol/118799712711918.png",
	["107605531020006"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/PoisonFlask/color.png",
	["89025857794578"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/PoisonFlask/107605531020006.png",
	["135043427823637"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Revolver/color.png",
	["125342013851444"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/RocketLauncher/color.png",
	["94039838974705"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Scar/color.png",
	["111427357403165"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Spas12/color.png",
	["127440308453564"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Spatula/color.png",
	["90643578004913"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/Spatula/127440308453564.png",
	["123853532110115"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Ump45/color.png",
	["128290269736946"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Uzi/color.png",
	["80436560515607"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Whip/color.png",
	["114729910420742"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/SkullStaff/color.png",
}

local function swapMeshes(folder: Instance, meshRoot: string, mapOf: (string) -> string)
	for _, handle in folder:GetDescendants() do
		if not handle:IsA("MeshPart") then continue end
		local surface = handle:FindFirstChildOfClass("SurfaceAppearance")
		local stand = Instance.new("Part")
		stand.Name = handle.Name
		stand.Size = handle.Size
		stand.CFrame = handle.CFrame
		stand.CanCollide = false
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = meshRoot .. string.match(handle.MeshId, "%d+")
		local map = if surface then surface.ColorMapContent.Uri else handle.TextureID
		mesh.TextureId = if map and map ~= "" then mapOf(string.match(map, "%d+")) else ""
		mesh.Parent = stand
		for _, child in handle:GetChildren() do
			if not child:IsA("SurfaceAppearance") then child.Parent = stand end
		end
		stand.Parent = handle.Parent
		if handle.Parent:IsA("Model") and handle.Parent.PrimaryPart == nil then handle.Parent.PrimaryPart = stand end
		handle:Destroy()
	end
end

local swapped = false
local function swapAll()
	if swapped then return end
	swapped = true
	swapMeshes(ReplicatedStorage.Models.Guns, ROOT .. "Guns/meshes/", function(id)
		return GUN_MAPS[id] or ""
	end)
	swapMeshes(ReplicatedStorage.Models.Equipment, ROOT .. "Equipment/meshes/", function(id)
		return ROOT .. "Equipment/meshes/" .. id .. ".png"
	end)
end

return {
	vide = vide,
	controls = {
		Look = { "Pose", "Turntable", "Move", "Show" },
	},
	story = function(props)
		swapAll()
		local look = props.controls.Look()
		local yes = function()
			return true
		end
		local one = function()
			return 1
		end
		return create("Frame")({
			Name = "Root",
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundColor3 = Color3.fromRGB(40, 30, 50),
			Stage.Bundle({ Bundle = "MinotaurBundle", Look = look, IsActive = yes, Shown = one }, {
				Position = UDim2.fromOffset(0, 0),
				Size = UDim2.fromOffset(640, 540),
			}),
			Stage.Bundle({ Bundle = "LichBundle", Look = look, IsActive = yes, Shown = one }, {
				Position = UDim2.fromOffset(640, 0),
				Size = UDim2.fromOffset(640, 540),
			}),
		})
	end,
}
