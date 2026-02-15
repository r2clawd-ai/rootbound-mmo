--!strict
-- CharacterDataModule.lua
-- Owns player profiles (job, level, xp, HP/MP/TP) + persistence + safe getters/setters.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")

local JobSystem = require(script.Parent.JobSystemModule)

local CharacterData = {}

export type Profile = {
	Version: number,
	Name: string,
	JobId: string,
	Level: number,
	XP: number,
	HP: number,
	MP: number,
	TP: number, -- 0..300 (Phase 1)
	LastSaveUnix: number,
}

local STORE_NAME = "ROOTBOUND_Profile_v1"
local store = DataStoreService:GetDataStore(STORE_NAME)

local PROFILES: { [number]: Profile } = {}
local DIRTY: { [number]: boolean } = {}

local function nowUnix(): number
	return os.time()
end

local function clamp(n: number, a: number, b: number): number
	if n < a then return a end
	if n > b then return b end
	return n
end

local function xpToNext(level: number): number
	-- Simple MMO-like curve for Phase 1
	return math.floor(75 + (level - 1) * 35 + (level - 1) * (level - 1) * 4)
end

function CharacterData.XPToNext(level: number): number
	return xpToNext(level)
end

function CharacterData.HasProfile(player: Player): boolean
	return PROFILES[player.UserId] ~= nil
end

function CharacterData.GetProfile(player: Player): Profile
	local p = PROFILES[player.UserId]
	assert(p, "Profile not loaded")
	return p
end

function CharacterData.GetDerivedStats(player: Player)
	local prof = CharacterData.GetProfile(player)
	return JobSystem.ComputeStats(prof.JobId, prof.Level)
end

local function defaultProfile(player: Player, chosenName: string, jobId: string): Profile
	local lvl = 1
	local st = JobSystem.ComputeStats(jobId, lvl)
	local mp = st.MAXMP
	return {
		Version = 1,
		Name = chosenName,
		JobId = jobId,
		Level = lvl,
		XP = 0,
		HP = st.MAXHP,
		MP = mp,
		TP = 0,
		LastSaveUnix = nowUnix(),
	}
end

local function sanitizeLoadedProfile(player: Player, data: any): Profile?
	if type(data) ~= "table" then
		return nil
	end
	if type(data.JobId) ~= "string" or not JobSystem.IsValidJob(data.JobId) then
		return nil
	end
	local lvl = tonumber(data.Level) or 1
	lvl = math.max(1, math.floor(lvl))

	local st = JobSystem.ComputeStats(data.JobId, lvl)
	local prof: Profile = {
		Version = 1,
		Name = tostring(data.Name or player.Name),
		JobId = data.JobId,
		Level = lvl,
		XP = math.max(0, math.floor(tonumber(data.XP) or 0)),
		HP = clamp(math.floor(tonumber(data.HP) or st.MAXHP), 0, st.MAXHP),
		MP = clamp(math.floor(tonumber(data.MP) or st.MAXMP), 0, st.MAXMP),
		TP = clamp(math.floor(tonumber(data.TP) or 0), 0, 300),
		LastSaveUnix = tonumber(data.LastSaveUnix) or nowUnix(),
	}
	return prof
end

function CharacterData.LoadOrCreate(player: Player)
	local userId = player.UserId
	local key = tostring(userId)

	local loaded: any = nil
	local ok, err = pcall(function()
		loaded = store:GetAsync(key)
	end)

	if ok and loaded ~= nil then
		local prof = sanitizeLoadedProfile(player, loaded)
		if prof then
			PROFILES[userId] = prof
			DIRTY[userId] = false
			return
		end
	end

	-- No profile yet: wait for CreateCharacter to call CreateNewProfile.
	PROFILES[userId] = nil
	DIRTY[userId] = false
end

function CharacterData.CreateNewProfile(player: Player, chosenName: string, jobId: string): Profile
	assert(JobSystem.IsValidJob(jobId), "Invalid jobId")
	local userId = player.UserId

	local prof = defaultProfile(player, chosenName, jobId)
	PROFILES[userId] = prof
	DIRTY[userId] = true
	return prof
end

function CharacterData.MarkDirty(player: Player)
	DIRTY[player.UserId] = true
end

function CharacterData.SetTP(player: Player, value: number)
	local prof = CharacterData.GetProfile(player)
	prof.TP = clamp(math.floor(value), 0, 300)
	CharacterData.MarkDirty(player)
end

function CharacterData.AddTP(player: Player, delta: number)
	local prof = CharacterData.GetProfile(player)
	CharacterData.SetTP(player, prof.TP + delta)
end

function CharacterData.SetHP(player: Player, value: number)
	local prof = CharacterData.GetProfile(player)
	local st = JobSystem.ComputeStats(prof.JobId, prof.Level)
	prof.HP = clamp(math.floor(value), 0, st.MAXHP)
	CharacterData.MarkDirty(player)
end

function CharacterData.SetMP(player: Player, value: number)
	local prof = CharacterData.GetProfile(player)
	local st = JobSystem.ComputeStats(prof.JobId, prof.Level)
	prof.MP = clamp(math.floor(value), 0, st.MAXMP)
	CharacterData.MarkDirty(player)
end

function CharacterData.HealToFull(player: Player)
	local prof = CharacterData.GetProfile(player)
	local st = JobSystem.ComputeStats(prof.JobId, prof.Level)
	prof.HP = st.MAXHP
	prof.MP = st.MAXMP
	prof.TP = 0
	CharacterData.MarkDirty(player)
end

function CharacterData.AwardXP(player: Player, amount: number): (boolean, number)
	local prof = CharacterData.GetProfile(player)
	amount = math.max(0, math.floor(amount))
	if amount == 0 then
		return false, prof.Level
	end

	prof.XP += amount
	local leveled = false

	while prof.XP >= xpToNext(prof.Level) do
		prof.XP -= xpToNext(prof.Level)
		prof.Level += 1
		leveled = true

		-- On level up: refill HP/MP for Phase 1
		local st = JobSystem.ComputeStats(prof.JobId, prof.Level)
		prof.HP = st.MAXHP
		prof.MP = st.MAXMP
	end

	CharacterData.MarkDirty(player)
	return leveled, prof.Level
end

function CharacterData.Save(player: Player)
	local userId = player.UserId
	local prof = PROFILES[userId]
	if not prof then return end
	if not DIRTY[userId] then return end

	prof.LastSaveUnix = nowUnix()
	local key = tostring(userId)

	local ok, err = pcall(function()
		store:SetAsync(key, prof)
	end)
	if ok then
		DIRTY[userId] = false
	else
		warn("Save failed for", player, err)
	end
end

function CharacterData.SaveAll()
	for _, plr in ipairs(Players:GetPlayers()) do
		CharacterData.Save(plr)
	end
end

Players.PlayerRemoving:Connect(function(plr)
	CharacterData.Save(plr)
	PROFILES[plr.UserId] = nil
	DIRTY[plr.UserId] = nil
end)

return CharacterData
