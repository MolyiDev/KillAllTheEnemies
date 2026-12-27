-- Roblox's own screenshot of the world, and its share sheet and save prompt (CaptureService). A shot is this player's
-- alone until they send it. SurfaceGuis are in it, in the Workspace or the PlayerGui; ScreenGuis and Roblox's buttons
-- are not. Studio captures the world only while its window is on show (headless it never answers); Share opens Roblox's
-- own dialog first, which no simulated click can answer (2026-12-27).
local CaptureService = game:GetService("CaptureService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")

local photoShare = {}

-- What Take gives and the rest take: a ScreenshotCapture, its memory held for as long as somebody holds it.
export type TShot = any

-- Whether Roblox lets this player share pictures (their age, country and platform); PromptShareCapture throws for the
-- others. False when it cannot be told. Yields.
function photoShare.MayShareAsync(): boolean
	local isTold, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, Players.LocalPlayer)

	return isTold and policy.IsContentSharingAllowed == true
end

-- The world as it is drawn next, with no UI; `onTaken` hears the shot, or nil and why there is none.
function photoShare.Take(onTaken: (shot: TShot?, why: string) -> ())
	local isAsked, err = pcall(function()
		CaptureService:TakeScreenshotCaptureAsync(function(result: Enum.ScreenshotCaptureResult, shot: TShot?)
			onTaken(if result == Enum.ScreenshotCaptureResult.Success then shot else nil, result.Name)
		end, { UICaptureMode = Enum.UICaptureMode.None })
	end)
	if not isAsked then onTaken(nil, tostring(err)) end
end

function photoShare.ContentOf(shot: TShot): Content
	return Content.fromObject(shot)
end

-- The device's share sheet, with an invite that carries `launchData`; where there is none Roblox offers a download.
-- `onAnswer` hears whether they went on with it, never whether it was sent. False, and why, when it could not be asked.
function photoShare.Share(shot: TShot, launchData: string, onAnswer: (hasAccepted: boolean) -> ()): (boolean, string?)
	return pcall(function()
		CaptureService:PromptShareCapture(photoShare.ContentOf(shot), launchData, function()
			onAnswer(true)
		end, function()
			onAnswer(false)
		end)
	end)
end

-- Into the player's own captures in Roblox's menu.
function photoShare.Save(shot: TShot, onAnswer: (hasAccepted: boolean) -> ()): (boolean, string?)
	return pcall(function()
		CaptureService:PromptSaveCapturesToGallery({ shot }, function(results: { [any]: boolean })
			onAnswer(results[shot] == true)
		end)
	end)
end

return photoShare
