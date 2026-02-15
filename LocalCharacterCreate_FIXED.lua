--!strict
-- LocalCharacterCreate - Fixed for Adventurer-first progression
-- Players spawn as Adventurer, no job selection
-- Jobs unlock at levels 5-10 via quests

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local CreateCharacter = Remotes:WaitForChild("CreateCharacter") :: RemoteEvent
local CombatRequest = Remotes:WaitForChild("CombatRequest") :: RemoteEvent
local CombatUpdate = Remotes:WaitForChild("CombatUpdate") :: RemoteEvent

local skills: {string} = {}

-- Auto-create character as Adventurer (no UI selection)
task.wait(0.5) -- Small delay for services to load
CreateCharacter:FireServer({ 
	Name = player.Name, 
	JobId = "Adventurer" -- Everyone starts as Adventurer
})

-- Listen for character creation response
CombatUpdate.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	
	if payload.Type == "Profile" then
		-- Character created successfully
		local prof = payload.Profile
		local jobs = payload.Jobs
		local job = jobs[prof.JobId]
		
		-- Store skills for hotkeys
		skills = {}
		if job and job.Skills then
			for _, sk in ipairs(job.Skills) do
				table.insert(skills, sk.Id)
			end
		end
		
		print("Character loaded:", prof.Name, "Level:", prof.Level, "Job:", prof.JobId)
		
	elseif payload.Type == "Error" then
		warn("Character creation error:", payload.Message)
	end
end)

-- Click enemy to target
local mouse = player:GetMouse()
mouse.Button1Down:Connect(function()
	local target = mouse.Target
	if not target then return end
	
	local model = target:FindFirstAncestorOfClass("Model")
	if not model then return end
	
	-- Look for enemy GUID attribute
	local guid = model:GetAttribute("Guid")
	if type(guid) == "string" and guid ~= "" then
		CombatRequest:FireServer({ Type="SetTarget", Guid=guid })
	end
end)

-- Hotkeys: 1-5 for skills
local keyToSkillIndex = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
}

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	
	local skillIndex = keyToSkillIndex[input.KeyCode]
	if skillIndex and skills[skillIndex] then
		CombatRequest:FireServer({ 
			Type = "UseSkill", 
			SkillId = skills[skillIndex] 
		})
	end
end)

-- Basic UI: Show HP/MP/TP bars (create simple ScreenGui)
-- TODO: Build proper stat UI once design finalized
