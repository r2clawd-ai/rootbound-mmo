--!strict
-- JobSystemModule.lua - FIXED with Adventurer starting job
-- Defines jobs, base stats, scaling, auto-attack profiles, and weapon skills.

local JobSystem = {}

export type Stats = {
	STR: number,
	DEX: number,
	VIT: number,
	INT: number,
	MND: number,
	MAXHP: number,
	MAXMP: number,
	Attack: number,
	Defense: number,
	MagicAttack: number,
	MagicDefense: number,
	Accuracy: number,
	Evasion: number,
	Haste: number,
}

export type SkillDef = {
	Id: string,
	Name: string,
	TPcost: number,
	Cooldown: number,
	Kind: "Physical" | "Magical" | "Utility",
	Power: number,
	Target: "Enemy" | "Self" | "Ally",
}

export type JobDef = {
	Id: string,
	DisplayName: string,
	BaseStats: Stats,
	PerLevel: { [string]: number },
	AutoAttack: {
		Delay: number,
		TPgain: number,
		Power: number,
		AccuracyBonus: number,
	},
	Skills: { SkillDef },
	Resource: "MP" | "None",
}

local JOBS: { [string]: JobDef } = {}

local function stats(t: any): Stats
	return t :: Stats
end

-- ADVENTURER: Starting job, balanced, no specialization
-- Unlock specialized jobs at levels 5-10 via quests
JOBS.Adventurer = {
	Id = "Adventurer",
	DisplayName = "Adventurer",
	Resource = "None",
	BaseStats = stats({
		STR = 7, DEX = 7, VIT = 7, INT = 5, MND = 5,
		MAXHP = 120, MAXMP = 0,
		Attack = 10, Defense = 9, MagicAttack = 5, MagicDefense = 8,
		Accuracy = 10, Evasion = 8, Haste = 0,
	}),
	PerLevel = { 
		STR = 1, DEX = 1, VIT = 1, INT = 1, MND = 1,
		Attack = 1, Defense = 1, MAXHP = 15, Accuracy = 1 
	},
	AutoAttack = { Delay = 2.0, TPgain = 10, Power = 1.0, AccuracyBonus = 1 },
	Skills = {
		{ Id="WS_BASIC_STRIKE", Name="Basic Strike", TPcost=100, Cooldown=10, Kind="Physical", Power=1.8, Target="Enemy" },
	}
}

JOBS.Warrior = {
	Id = "Warrior",
	DisplayName = "Warrior",
	Resource = "None",
	BaseStats = stats({
		STR = 10, DEX = 6, VIT = 10, INT = 3, MND = 3,
		MAXHP = 140, MAXMP = 0,
		Attack = 14, Defense = 12, MagicAttack = 2, MagicDefense = 6,
		Accuracy = 10, Evasion = 6, Haste = 0,
	}),
	PerLevel = { STR = 2, VIT = 2, DEX = 1, Attack = 2, Defense = 2, MAXHP = 18, Accuracy = 1 },
	AutoAttack = { Delay = 2.2, TPgain = 12, Power = 1.05, AccuracyBonus = 1 },
	Skills = {
		{ Id="WS_SUNDER", Name="Sunder", TPcost=100, Cooldown=8, Kind="Physical", Power=2.1, Target="Enemy" },
		{ Id="WS_GUARD", Name="Guard Stance", TPcost=100, Cooldown=14, Kind="Utility", Power=0, Target="Self" },
	}
}

JOBS.Monk = {
	Id = "Monk",
	DisplayName = "Monk",
	Resource = "None",
	BaseStats = stats({
		STR = 8, DEX = 10, VIT = 8, INT = 3, MND = 4,
		MAXHP = 130, MAXMP = 0,
		Attack = 12, Defense = 10, MagicAttack = 2, MagicDefense = 6,
		Accuracy = 12, Evasion = 10, Haste = 5,
	}),
	PerLevel = { STR = 2, DEX = 2, VIT = 1, Attack = 2, MAXHP = 16, Accuracy = 2, Evasion = 1, Haste = 1 },
	AutoAttack = { Delay = 1.8, TPgain = 10, Power = 0.95, AccuracyBonus = 2 },
	Skills = {
		{ Id="WS_PALM", Name="Palm Strike", TPcost=100, Cooldown=7, Kind="Physical", Power=2.0, Target="Enemy" },
		{ Id="WS_FOCUS", Name="Focus", TPcost=100, Cooldown=16, Kind="Utility", Power=0, Target="Self" },
	}
}

JOBS.WhiteMage = {
	Id = "WhiteMage",
	DisplayName = "White Mage",
	Resource = "MP",
	BaseStats = stats({
		STR = 3, DEX = 5, VIT = 6, INT = 6, MND = 12,
		MAXHP = 110, MAXMP = 90,
		Attack = 6, Defense = 7, MagicAttack = 8, MagicDefense = 12,
		Accuracy = 8, Evasion = 7, Haste = 0,
	}),
	PerLevel = { MND = 2, INT = 1, VIT = 1, MagicAttack = 2, MagicDefense = 2, MAXHP = 12, MAXMP = 14 },
	AutoAttack = { Delay = 2.4, TPgain = 10, Power = 0.8, AccuracyBonus = 0 },
	Skills = {
		{ Id="WS_SMITE", Name="Sanctified Smite", TPcost=100, Cooldown=10, Kind="Magical", Power=1.8, Target="Enemy" },
		{ Id="WS_CURE", Name="Cure", TPcost=100, Cooldown=12, Kind="Utility", Power=1.7, Target="Self" },
	}
}

JOBS.BlackMage = {
	Id = "BlackMage",
	DisplayName = "Black Mage",
	Resource = "MP",
	BaseStats = stats({
		STR = 3, DEX = 5, VIT = 5, INT = 14, MND = 6,
		MAXHP = 105, MAXMP = 100,
		Attack = 6, Defense = 6, MagicAttack = 14, MagicDefense = 10,
		Accuracy = 8, Evasion = 7, Haste = 0,
	}),
	PerLevel = { INT = 2, MND = 1, MagicAttack = 3, MAXHP = 10, MAXMP = 16, MagicDefense = 1 },
	AutoAttack = { Delay = 2.6, TPgain = 10, Power = 0.75, AccuracyBonus = 0 },
	Skills = {
		{ Id="WS_EMBER", Name="Ember Burst", TPcost=100, Cooldown=9, Kind="Magical", Power=2.2, Target="Enemy" },
		{ Id="WS_SHIELD", Name="Mana Ward", TPcost=100, Cooldown=16, Kind="Utility", Power=0, Target="Self" },
	}
}

JOBS.Thief = {
	Id = "Thief",
	DisplayName = "Thief",
	Resource = "None",
	BaseStats = stats({
		STR = 6, DEX = 12, VIT = 7, INT = 4, MND = 4,
		MAXHP = 120, MAXMP = 0,
		Attack = 10, Defense = 8, MagicAttack = 3, MagicDefense = 7,
		Accuracy = 13, Evasion = 12, Haste = 6,
	}),
	PerLevel = { DEX = 2, STR = 1, VIT = 1, Attack = 2, Accuracy = 2, Evasion = 2, MAXHP = 14, Haste = 1 },
	AutoAttack = { Delay = 1.9, TPgain = 11, Power = 0.9, AccuracyBonus = 3 },
	Skills = {
		{ Id="WS_BACKSTAB", Name="Backstab", TPcost=100, Cooldown=8, Kind="Physical", Power=2.3, Target="Enemy" },
		{ Id="WS_EVADE", Name="Smoke Veil", TPcost=100, Cooldown=18, Kind="Utility", Power=0, Target="Self" },
	}
}

function JobSystem.IsValidJob(jobId: string): boolean
	return JOBS[jobId] ~= nil
end

function JobSystem.GetJob(jobId: string): JobDef
	assert(JOBS[jobId], ("Unknown job: %s"):format(jobId))
	return JOBS[jobId]
end

function JobSystem.GetAllJobs(): { [string]: JobDef }
	return JOBS
end

function JobSystem.ComputeStats(jobId: string, level: number): Stats
	local job = JobSystem.GetJob(jobId)
	local base = job.BaseStats
	local per = job.PerLevel

	local function add(key: string, v: number): number
		return (base :: any)[key] + (per[key] or 0) * math.max(level - 1, 0)
	end

	local s = stats({
		STR = add("STR", base.STR),
		DEX = add("DEX", base.DEX),
		VIT = add("VIT", base.VIT),
		INT = add("INT", base.INT),
		MND = add("MND", base.MND),

		MAXHP = add("MAXHP", base.MAXHP),
		MAXMP = add("MAXMP", base.MAXMP),

		Attack = add("Attack", base.Attack),
		Defense = add("Defense", base.Defense),
		MagicAttack = add("MagicAttack", base.MagicAttack),
		MagicDefense = add("MagicDefense", base.MagicDefense),

		Accuracy = add("Accuracy", base.Accuracy),
		Evasion = add("Evasion", base.Evasion),
		Haste = add("Haste", base.Haste),
	})
	return s
end

function JobSystem.GetSkill(jobId: string, skillId: string): SkillDef?
	local job = JobSystem.GetJob(jobId)
	for _, sk in ipairs(job.Skills) do
		if sk.Id == skillId then
			return sk
		end
	end
	return nil
end

return JobSystem
