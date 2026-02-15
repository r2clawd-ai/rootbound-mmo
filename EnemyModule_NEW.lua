--!strict
-- EnemyModule.lua
-- Spawns enemies as Models with an internal state table.
-- Provides: SpawnEnemy, GetEnemyState, DamageEnemy, DespawnEnemy, simple AI leash.

local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")

local EnemyModule = {}

export type EnemyDef = {
	Id: string,
	DisplayName: string,
	Level: number,
	MaxHP: number,
	Attack: number,
	Defense: number,
	Accuracy: number,
	Evasion: number,
	XPValue: number,
	AutoAttackDelay: number,
	TPgainOnHit: number,
	MoveSpeed: number,
	LeashRange: number,
	AggroRange: number,
}

export type EnemyState = {
	Guid: string,
	Def: EnemyDef,
	Model: Model,
	HP: number,
	SpawnCFrame: CFrame,
	TargetUserId: number?,
	NextAttackAt: number,
	Alive: boolean,
}

local ENEMIES: { [string]: EnemyDef } = {
	Rootling = {
		Id="Rootling", DisplayName="Rootling",
		Level=1, MaxHP=80, Attack=8, Defense=5, Accuracy=9, Evasion=6,
		XPValue=30, AutoAttackDelay=2.4, TPgainOnHit=10,
		MoveSpeed=10, LeashRange=90, AggroRange=40,
	},
	SapStalker = {
		Id="SapStalker", DisplayName="Sap Stalker",
		Level=3, MaxHP=140, Attack=12, Defense=8, Accuracy=11, Evasion=10,
		XPValue=55, AutoAttackDelay=2.0, TPgainOnHit=11,
		MoveSpeed=12, LeashRange=110, AggroRange=55,
	},
	ThornBeast = {
		Id="ThornBeast", DisplayName="Thorn Beast",
		Level=5, MaxHP=260, Attack=18, Defense=12, Accuracy=12, Evasion=8,
		XPValue=95, AutoAttackDelay=2.6, TPgainOnHit=12,
		MoveSpeed=9, LeashRange=130, AggroRange=60,
	},
}

local ACTIVE: { [string]: EnemyState } = {}

local function guid(): string
	return tostring(math.random(100000, 999999)) .. "-" .. tostring(os.clock())
end

local function makeEnemyModel(def: EnemyDef): Model
	-- Simple placeholder model: a Part with Humanoid for pathing + health display.
	local m = Instance.new("Model")
	m.Name = def.DisplayName

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(3, 3, 3)
	root.Anchored = false
	root.CanCollide = true
	root.Parent = m

	local hum = Instance.new("Humanoid")
	hum.Name = "Humanoid"
	hum.MaxHealth = def.MaxHP
	hum.Health = def.MaxHP
	hum.WalkSpeed = def.MoveSpeed
	hum.Parent = m

	m.PrimaryPart = root

	-- Make it stand up
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(2, 1, 2)
	head.CanCollide = true
	head.Parent = m

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = head
	weld.Parent = root
	head.Position = root.Position + Vector3.new(0, 2, 0)

	return m
end

function EnemyModule.GetEnemyDef(enemyId: string): EnemyDef
	local def = ENEMIES[enemyId]
	assert(def, "Unknown enemyId: " .. enemyId)
	return def
end

function EnemyModule.GetEnemyState(enemyGuid: string): EnemyState?
	return ACTIVE[enemyGuid]
end

function EnemyModule.ListActive(): { [string]: EnemyState }
	return ACTIVE
end

function EnemyModule.SpawnEnemy(enemyId: string, spawnCFrame: CFrame): EnemyState
	local def = EnemyModule.GetEnemyDef(enemyId)
	local m = makeEnemyModel(def)
	m:PivotTo(spawnCFrame)
	m.Parent = workspace

	local g = guid()
	local st: EnemyState = {
		Guid = g,
		Def = def,
		Model = m,
		HP = def.MaxHP,
		SpawnCFrame = spawnCFrame,
		TargetUserId = nil,
		NextAttackAt = 0,
		Alive = true,
	}

	ACTIVE[g] = st

	-- Cleanup on humanoid death (e.g., if something else kills it)
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Connect(function()
			if ACTIVE[g] then
				EnemyModule.DespawnEnemy(g, 2)
			end
		end)
	end

	return st
end

function EnemyModule.DamageEnemy(enemyGuid: string, amount: number): number
	local st = ACTIVE[enemyGuid]
	if not st or not st.Alive then return 0 end
	amount = math.max(0, math.floor(amount))
	if amount == 0 then return 0 end

	st.HP = math.max(0, st.HP - amount)

	local hum = st.Model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Health = st.HP
	end

	if st.HP <= 0 then
		st.Alive = false
	end
	return st.HP
end

function EnemyModule.DespawnEnemy(enemyGuid: string, delaySeconds: number?)
	local st = ACTIVE[enemyGuid]
	if not st then return end
	ACTIVE[enemyGuid] = nil

	if st.Model then
		if delaySeconds and delaySeconds > 0 then
			Debris:AddItem(st.Model, delaySeconds)
		else
			st.Model:Destroy()
		end
	end
end

local function nearestPlayerTo(pos: Vector3, range: number): Player?
	local best: Player? = nil
	local bestDist = range
	for _, plr in ipairs(Players:GetPlayers()) do
		local ch = plr.Character
		local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if hrp and hum and hum.Health > 0 then
			local d = (hrp.Position - pos).Magnitude
			if d <= bestDist then
				bestDist = d
				best = plr
			end
		end
	end
	return best
end

-- Very simple server AI: acquire target in aggro range; leash back if too far.
RunService.Heartbeat:Connect(function(_dt)
	for _, st in pairs(ACTIVE) do
		if st.Model and st.Model.Parent and st.Alive then
			local root = st.Model.PrimaryPart
			local hum = st.Model:FindFirstChildOfClass("Humanoid")
			if not root or not hum then
				continue
			end

			local distFromSpawn = (root.Position - st.SpawnCFrame.Position).Magnitude
			if distFromSpawn > st.Def.LeashRange then
				st.TargetUserId = nil
				hum:MoveTo(st.SpawnCFrame.Position)
				continue
			end

			-- Acquire target if none
			if not st.TargetUserId then
				local p = nearestPlayerTo(root.Position, st.Def.AggroRange)
				if p then
					st.TargetUserId = p.UserId
				end
			else
				local p = Players:GetPlayerByUserId(st.TargetUserId)
				local ch = p and p.Character
				local phrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
				local phum = ch and ch:FindFirstChildOfClass("Humanoid")
				if (not p) or (not phrp) or (not phum) or phum.Health <= 0 then
					st.TargetUserId = nil
				else
					hum:MoveTo(phrp.Position)
				end
			end
		end
	end
end)

return EnemyModule
