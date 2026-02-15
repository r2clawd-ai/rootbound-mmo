--!strict
-- CombatSystemModule.lua
-- Server-authoritative combat: auto-attacks, TP, skills, XP awards.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local CombatRequest = Remotes:WaitForChild("CombatRequest") :: RemoteEvent
local CombatUpdate = Remotes:WaitForChild("CombatUpdate") :: RemoteEvent

local JobSystem = require(script.Parent.JobSystemModule)
local CharacterData = require(script.Parent.CharacterDataModule)
local EnemyModule = require(script.Parent.EnemyModule)

local Combat = {}

type Cooldowns = { [string]: number }

type PlayerCombatState = {
	TargetGuid: string?,
	InCombat: boolean,
	NextAutoAt: number,
	Cooldowns: Cooldowns,
	LastUpdateAt: number,
}

local PLAYER_STATE: { [number]: PlayerCombatState } = {}

local function now(): number
	return os.clock()
end

local function clamp(n: number, a: number, b: number): number
	if n < a then return a end
	if n > b then return b end
	return n
end

local function getState(plr: Player): PlayerCombatState
	local st = PLAYER_STATE[plr.UserId]
	if not st then
		st = { TargetGuid=nil, InCombat=false, NextAutoAt=0, Cooldowns={}, LastUpdateAt=0 }
		PLAYER_STATE[plr.UserId] = st
	end
	return st
end

local function isAliveCharacter(plr: Player): boolean
	local ch = plr.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

local function distanceToEnemy(plr: Player, enemy: EnemyModule.EnemyState): number
	local ch = plr.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
	local eroot = enemy.Model and enemy.Model.PrimaryPart
	if not hrp or not eroot then
		return math.huge
	end
	return (hrp.Position - eroot.Position).Magnitude
end

local function sendPlayerUpdate(plr: Player, payload: any)
	CombatUpdate:FireClient(plr, payload)
end

local function sendAll(payload: any)
	CombatUpdate:FireAllClients(payload)
end

local function computePhysicalDamage(attAtk: number, def: number, power: number): number
	local raw = (attAtk * power) - (def * 0.7)
	return math.max(1, math.floor(raw + math.random(0, 3)))
end

local function computeMagicalDamage(mAtk: number, mDef: number, power: number): number
	local raw = (mAtk * power) - (mDef * 0.6)
	return math.max(1, math.floor(raw + math.random(0, 4)))
end

local function hitCheck(acc: number, eva: number): boolean
	local chance = clamp(0.75 + (acc - eva) * 0.02, 0.1, 0.95)
	return math.random() < chance
end

local function onEnemyKilled(killer: Player, enemy: EnemyModule.EnemyState)
	-- Award XP + reset combat
	local profOk = CharacterData.HasProfile(killer)
	if profOk then
		local leveled, newLevel = CharacterData.AwardXP(killer, enemy.Def.XPValue)
		sendPlayerUpdate(killer, {
			Type = "XP",
			Amount = enemy.Def.XPValue,
			Leveled = leveled,
			NewLevel = newLevel,
			ToNext = CharacterData.XPToNext(newLevel),
		})
	end

	-- Broadcast death (optional)
	sendAll({ Type="EnemyDied", Guid=enemy.Guid })

	EnemyModule.DespawnEnemy(enemy.Guid, 2)
end

local function tryAutoAttack(plr: Player, pst: PlayerCombatState)
	if not pst.TargetGuid then return end
	if not isAliveCharacter(plr) then return end

	local enemy = EnemyModule.GetEnemyState(pst.TargetGuid)
	if not enemy or not enemy.Alive then
		pst.TargetGuid = nil
		pst.InCombat = false
		return
	end

	-- Range check
	if distanceToEnemy(plr, enemy) > 12 then
		return
	end

	local prof = CharacterData.GetProfile(plr)
	local stats = CharacterData.GetDerivedStats(plr)
	local job = JobSystem.GetJob(prof.JobId)

	-- Attack timer with haste
	local haste = stats.Haste / 100
	local delay = job.AutoAttack.Delay * (1 - math.clamp(haste, 0, 0.35))
	if now() < pst.NextAutoAt then return end
	pst.NextAutoAt = now() + delay

	-- Hit roll
	local hit = hitCheck(stats.Accuracy + job.AutoAttack.AccuracyBonus, enemy.Def.Evasion)
	if not hit then
		sendAll({ Type="Hit", Source=plr.UserId, Target=enemy.Guid, Amount=0, Kind="Miss" })
		return
	end

	-- Damage
	local dmg = computePhysicalDamage(stats.Attack, enemy.Def.Defense, job.AutoAttack.Power)
	local remaining = EnemyModule.DamageEnemy(enemy.Guid, dmg)

	-- TP gain
	CharacterData.AddTP(plr, job.AutoAttack.TPgain)

	sendAll({
		Type="Hit",
		Source=plr.UserId,
		Target=enemy.Guid,
		Amount=dmg,
		Kind="Auto",
		EnemyHP=remaining,
	})

	if remaining <= 0 then
		onEnemyKilled(plr, enemy)
	end
end

local function enemyAutoAttack(enemy: EnemyModule.EnemyState)
	if not enemy.TargetUserId or not enemy.Alive then return end
	if now() < enemy.NextAttackAt then return end

	local plr = Players:GetPlayerByUserId(enemy.TargetUserId)
	if not plr or not isAliveCharacter(plr) then
		enemy.TargetUserId = nil
		return
	end

	local profOk = CharacterData.HasProfile(plr)
	if not profOk then return end

	-- Range check
	if distanceToEnemy(plr, enemy) > 12 then
		return
	end

	enemy.NextAttackAt = now() + enemy.Def.AutoAttackDelay

	local stats = CharacterData.GetDerivedStats(plr)
	local hit = hitCheck(enemy.Def.Accuracy, stats.Evasion)
	if not hit then
		sendAll({ Type="Hit", Source=enemy.Guid, Target=plr.UserId, Amount=0, Kind="EnemyMiss" })
		return
	end

	local dmg = computePhysicalDamage(enemy.Def.Attack, stats.Defense, 1.0)
	local prof = CharacterData.GetProfile(plr)
	CharacterData.SetHP(plr, prof.HP - dmg)

	sendAll({ Type="Hit", Source=enemy.Guid, Target=plr.UserId, Amount=dmg, Kind="EnemyAuto", PlayerHP=CharacterData.GetProfile(plr).HP })
end

local function applyUtilitySkill(plr: Player, skill: JobSystem.SkillDef)
	local prof = CharacterData.GetProfile(plr)
	local stats = CharacterData.GetDerivedStats(plr)

	if skill.Id == "WS_GUARD" then
		-- Simple: heal a bit + reduce TP (stance vibe)
		CharacterData.SetHP(plr, prof.HP + math.floor(stats.MAXHP * 0.12))
		sendAll({ Type="Skill", Source=plr.UserId, Target=plr.UserId, SkillId=skill.Id, Amount=0, Note="Guard" })
	elseif skill.Id == "WS_FOCUS" then
		CharacterData.AddTP(plr, 40)
		sendAll({ Type="Skill", Source=plr.UserId, Target=plr.UserId, SkillId=skill.Id, Amount=0, Note="Focus" })
	elseif skill.Id == "WS_CURE" then
		local heal = math.floor(stats.MND * skill.Power + 15)
		CharacterData.SetHP(plr, prof.HP + heal)
		sendAll({ Type="Skill", Source=plr.UserId, Target=plr.UserId, SkillId=skill.Id, Amount=heal, Kind="Heal" })
	elseif skill.Id == "WS_SHIELD" then
		-- Simple: restore MP a bit (Phase 1 placeholder)
		CharacterData.SetMP(plr, prof.MP + math.floor(stats.MAXMP * 0.18))
		sendAll({ Type="Skill", Source=plr.UserId, Target=plr.UserId, SkillId=skill.Id, Amount=0, Note="Ward" })
	elseif skill.Id == "WS_EVADE" then
		-- Simple: quick heal + small TP refund to feel "escape-y"
		CharacterData.SetHP(plr, prof.HP + math.floor(stats.MAXHP * 0.08))
		CharacterData.AddTP(plr, 20)
		sendAll({ Type="Skill", Source=plr.UserId, Target=plr.UserId, SkillId=skill.Id, Amount=0, Note="Evade" })
	else
		sendPlayerUpdate(plr, { Type="Error", Message="Utility skill not implemented." })
	end
end

local function useSkill(plr: Player, skillId: string)
	if not CharacterData.HasProfile(plr) then return end
	local pst = getState(plr)
	local prof = CharacterData.GetProfile(plr)
	local job = JobSystem.GetJob(prof.JobId)
	local skill = JobSystem.GetSkill(prof.JobId, skillId)
	if not skill then
		sendPlayerUpdate(plr, { Type="Error", Message="Unknown skill for your job." })
		return
	end

	-- Cooldown check
	local cdReadyAt = pst.Cooldowns[skillId] or 0
	if now() < cdReadyAt then
		sendPlayerUpdate(plr, { Type="Error", Message="Skill on cooldown." })
		return
	end

	-- TP check
	if prof.TP < skill.TPcost then
		sendPlayerUpdate(plr, { Type="Error", Message="Not enough TP." })
		return
	end

	-- Spend TP
	CharacterData.AddTP(plr, -skill.TPcost)

	-- Start cooldown
	pst.Cooldowns[skillId] = now() + skill.Cooldown

	-- Utility skills (self)
	if skill.Kind == "Utility" then
		applyUtilitySkill(plr, skill)
		return
	end

	-- Needs an enemy target
	if not pst.TargetGuid then
		sendPlayerUpdate(plr, { Type="Error", Message="No target." })
		return
	end

	local enemy = EnemyModule.GetEnemyState(pst.TargetGuid)
	if not enemy or not enemy.Alive then
		sendPlayerUpdate(plr, { Type="Error", Message="Target invalid." })
		return
	end

	-- Range check
	if distanceToEnemy(plr, enemy) > 14 then
		sendPlayerUpdate(plr, { Type="Error", Message="Out of range." })
		return
	end

	local stats = CharacterData.GetDerivedStats(plr)

	-- Hit check
	local hit = hitCheck(stats.Accuracy, enemy.Def.Evasion)
	if not hit then
		sendAll({ Type="Skill", Source=plr.UserId, Target=enemy.Guid, SkillId=skill.Id, Amount=0, Kind="Miss" })
		return
	end

	local dmg = 0
	if skill.Kind == "Physical" then
		dmg = computePhysicalDamage(stats.Attack, enemy.Def.Defense, skill.Power)
	else
		dmg = computeMagicalDamage(stats.MagicAttack, enemy.Def.Defense, skill.Power)
	end

	local remaining = EnemyModule.DamageEnemy(enemy.Guid, dmg)
	sendAll({ Type="Skill", Source=plr.UserId, Target=enemy.Guid, SkillId=skill.Id, Amount=dmg, EnemyHP=remaining })

	if remaining <= 0 then
		onEnemyKilled(plr, enemy)
	end
end

local function setTarget(plr: Player, targetGuid: string?)
	local pst = getState(plr)
	if targetGuid == nil or targetGuid == "" then
		pst.TargetGuid = nil
		pst.InCombat = false
		return
	end

	local enemy = EnemyModule.GetEnemyState(targetGuid)
	if not enemy or not enemy.Alive then
		sendPlayerUpdate(plr, { Type="Error", Message="Invalid target." })
		return
	end

	pst.TargetGuid = targetGuid
	pst.InCombat = true

	-- Encourage enemy to aggro you when you target/engage
	enemy.TargetUserId = plr.UserId

	sendPlayerUpdate(plr, { Type="TargetSet", Guid=targetGuid })
end

CombatRequest.OnServerEvent:Connect(function(plr: Player, action: any)
	if type(action) ~= "table" then return end
	if not CharacterData.HasProfile(plr) then
		-- Players must create a character first
		sendPlayerUpdate(plr, { Type="Error", Message="Create your character first." })
		return
	end

	local t = action.Type
	if t == "SetTarget" then
		setTarget(plr, action.Guid)
	elseif t == "UseSkill" then
		if type(action.SkillId) == "string" then
			useSkill(plr, action.SkillId)
		end
	elseif t == "ClearTarget" then
		setTarget(plr, nil)
	end
end)

-- Heartbeat: drive auto-attacks both directions
RunService.Heartbeat:Connect(function(_dt)
	for _, plr in ipairs(Players:GetPlayers()) do
		if CharacterData.HasProfile(plr) then
			local pst = getState(plr)
			if pst.InCombat then
				tryAutoAttack(plr, pst)
			end
		end
	end

	for _, enemy in pairs(EnemyModule.ListActive()) do
		if enemy.Alive then
			enemyAutoAttack(enemy)
		end
	end
end)

Players.PlayerRemoving:Connect(function(plr)
	PLAYER_STATE[plr.UserId] = nil
end)

return Combat
