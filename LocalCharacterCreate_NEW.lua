--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local CreateCharacter = Remotes:WaitForChild("CreateCharacter") :: RemoteEvent
local CombatRequest = Remotes:WaitForChild("CombatRequest") :: RemoteEvent
local CombatUpdate = Remotes:WaitForChild("CombatUpdate") :: RemoteEvent

local gui = script.Parent
local frame = gui:WaitForChild("Frame")

local currentJobId: string? = nil
local skills: {string} = {}

local function wire(btnName: string, jobId: string)
	local btn = frame:WaitForChild(btnName)
	btn.MouseButton1Click:Connect(function()
		currentJobId = jobId
		CreateCharacter:FireServer({ Name = player.Name, JobId = jobId })
	end)
end

wire("WarriorBtn", "Warrior")
wire("MonkBtn", "Monk")
wire("WhiteMageBtn", "WhiteMage")
wire("BlackMageBtn", "BlackMage")
wire("ThiefBtn", "Thief")

CombatUpdate.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	if payload.Type == "Profile" then
		-- hide create UI
		gui.Enabled = false

		-- grab two skills for hotkeys
		local prof = payload.Profile
		local jobs = payload.Jobs
		local job = jobs[prof.JobId]
		skills = {}
		for _, sk in ipairs(job.Skills) do
			table.insert(skills, sk.Id)
		end
	elseif payload.Type == "Error" then
		warn(payload.Message)
	end
end)

-- Click enemy to target
local mouse = player:GetMouse()
mouse.Button1Down:Connect(function()
	local target = mouse.Target
	if not target then return end
	local model = target:FindFirstAncestorOfClass("Model")
	if not model then return end

	-- EnemyModule creates model names; we need the GUID from server,
	-- but for this Phase 1 demo we'll use an Attribute you can add later.
	-- For now: target by scanning for a StringValue named Guid if you add it,
	-- or you can extend EnemyModule to set model:SetAttribute("Guid", guid).
	local guid = model:GetAttribute("Guid")
	if type(guid) == "string" and guid ~= "" then
		CombatRequest:FireServer({ Type="SetTarget", Guid=guid })
	end
end)

-- Hotkeys: 1/2 to use your job's first two skills
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.One then
		if skills[1] then CombatRequest:FireServer({ Type="UseSkill", SkillId=skills[1] }) end
	elseif input.KeyCode == Enum.KeyCode.Two then
		if skills[2] then CombatRequest:FireServer({ Type="UseSkill", SkillId=skills[2] }) end
	end
end)
