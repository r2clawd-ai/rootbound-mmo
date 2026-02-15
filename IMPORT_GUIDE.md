# ROOTBOUND Phase 1 - ROBLOX STUDIO IMPORT GUIDE

**Time to build:** 15-30 minutes  
**Files ready:** 6 modules (1,358 lines)

---

## 📋 STEP-BY-STEP IMPORT (Copy-Paste Order):

### STEP 1: Create Remote Events (2 minutes)

**ReplicatedStorage:**
1. Right-click ReplicatedStorage → Insert Object → Folder → Name: `Remotes`
2. Right-click Remotes folder → Insert Object → RemoteEvent → Name: `CreateCharacter`
3. Right-click Remotes folder → Insert Object → RemoteEvent → Name: `CombatRequest`
4. Right-click Remotes folder → Insert Object → RemoteEvent → Name: `CombatUpdate`

### STEP 2: Create Server Modules (5 minutes)

**ServerScriptService:**
1. Right-click ServerScriptService → Insert Object → Folder → Name: `Modules`

**Copy these 4 ModuleScripts into Modules folder:**

2. Right-click Modules → Insert Object → ModuleScript → Name: `JobSystemModule`
   - Double-click to open → Select all → Delete → Paste: **JobSystemModule_NEW.lua**

3. Right-click Modules → Insert Object → ModuleScript → Name: `CharacterDataModule`
   - Double-click to open → Select all → Delete → Paste: **CharacterDataModule_NEW.lua**

4. Right-click Modules → Insert Object → ModuleScript → Name: `EnemyModule`
   - Double-click to open → Select all → Delete → Paste: **EnemyModule_NEW.lua**

5. Right-click Modules → Insert Object → ModuleScript → Name: `CombatSystemModule`
   - Double-click to open → Select all → Delete → Paste: **CombatSystemModule_NEW.lua**

**Create Server Bootstrap:**

6. Right-click ServerScriptService → Insert Object → Script → Name: `ServerBootstrap`
   - Double-click to open → Select all → Delete → Paste: **ServerBootstrap_NEW.lua**

### STEP 3: Create Spawn Points (3 minutes)

**Workspace:**
1. Right-click Workspace → Insert Object → Folder → Name: `Spawns`
2. Right-click Spawns → Insert Object → Part → Name: `RootholdSpawn`
   - Properties: Anchored = ✅, CanCollide = ❌
   - Move to a good spawn location (middle of your map)

3. Right-click Workspace → Insert Object → Folder → Name: `EnemySpawns`
4. Right-click EnemySpawns → Insert Object → Part → Name: `EnemySpawn1`
   - Properties: Anchored = ✅, CanCollide = ❌
5. Right-click EnemySpawns → Insert Object → Part → Name: `EnemySpawn2`
   - Properties: Anchored = ✅, CanCollide = ❌
6. Right-click EnemySpawns → Insert Object → Part → Name: `EnemySpawn3`
   - Properties: Anchored = ✅, CanCollide = ❌
   - Spread these around your map (20-50 studs apart)

### STEP 4: Create UI (5 minutes)

**StarterGui:**
1. Right-click StarterGui → Insert Object → ScreenGui → Name: `CharacterCreateGui`
2. Right-click CharacterCreateGui → Insert Object → Frame → Name: `Frame`
   - Properties:
     - Size: `{0.4, 0},{0.5, 0}` (40% width, 50% height)
     - Position: `{0.3, 0},{0.25, 0}` (centered)
     - BackgroundColor3: Your choice (suggest dark gray)

**Add 5 Buttons to Frame:**

3. Right-click Frame → Insert Object → TextButton → Name: `WarriorBtn`
   - Text: "Warrior"
   - Size: `{0.8, 0},{0.15, 0}`
   - Position: `{0.1, 0},{0.05, 0}`

4. Right-click Frame → Insert Object → TextButton → Name: `MonkBtn`
   - Text: "Monk"
   - Size: `{0.8, 0},{0.15, 0}`
   - Position: `{0.1, 0},{0.22, 0}`

5. Right-click Frame → Insert Object → TextButton → Name: `WhiteMageBtn`
   - Text: "White Mage"
   - Size: `{0.8, 0},{0.15, 0}`
   - Position: `{0.1, 0},{0.39, 0}`

6. Right-click Frame → Insert Object → TextButton → Name: `BlackMageBtn`
   - Text: "Black Mage"
   - Size: `{0.8, 0},{0.15, 0}`
   - Position: `{0.1, 0},{0.56, 0}`

7. Right-click Frame → Insert Object → TextButton → Name: `ThiefBtn`
   - Text: "Thief"
   - Size: `{0.8, 0},{0.15, 0}`
   - Position: `{0.1, 0},{0.73, 0}`

**Add Client Script:**

8. Right-click CharacterCreateGui (NOT Frame) → Insert Object → LocalScript
   - Double-click to open → Select all → Delete → Paste: **LocalCharacterCreate_NEW.lua**

### STEP 5: Critical Fix (1 minute)

**Enable Enemy Targeting:**

1. Open ServerScriptService → Modules → `EnemyModule`
2. Find line ~72: `local m = Instance.new("Model")`
3. Add this line RIGHT AFTER it:
   ```lua
   m:SetAttribute("Guid", g)
   ```

**Before:**
```lua
local m = Instance.new("Model")
m.Name = def.DisplayName
```

**After:**
```lua
local m = Instance.new("Model")
m:SetAttribute("Guid", g)
m.Name = def.DisplayName
```

---

## ✅ DONE! Test Your Game:

1. Click "Play" (F5)
2. UI appears with 5 job buttons
3. Click a job (Warrior recommended for first test)
4. You spawn at RootholdSpawn
5. Enemies spawn at EnemySpawn points
6. Click an enemy to target it
7. Press "1" to use first skill (Sunder/Palm Strike/etc)
8. Press "2" to use second skill (Guard Stance/Focus/etc)
9. Watch auto-attacks happen automatically!
10. Kill enemies → gain XP → level up!

---

## 🐛 TROUBLESHOOTING:

**"Profile not loaded" error:**
- Make sure ServerBootstrap is running (check Output window)
- Check that all module names match exactly

**Can't target enemies:**
- Did you add `m:SetAttribute("Guid", g)` to EnemyModule?
- Check enemies spawned (look for models in Workspace)

**Skills don't work:**
- Wait for TP to build up (auto-attack enemies first)
- Check Output window for error messages

**Enemies not spawning:**
- Check EnemySpawns folder exists with 3 parts
- Parts must be anchored and named correctly

---

## 📊 FILE SIZES:

- JobSystemModule: 199 lines (5.8 KB)
- CharacterDataModule: 233 lines (5.8 KB)
- EnemyModule: 240 lines (5.8 KB)
- CombatSystemModule: 369 lines (11 KB)
- ServerBootstrap: 240 lines (5.8 KB)
- LocalCharacterCreate: 77 lines (2.5 KB)

**Total: 1,358 lines (37 KB)**

---

## 🎮 GAME LOOP:

```
START → Pick Job → Spawn at Roothold
  ↓
Click Enemy → Auto-attacks begin → TP builds up
  ↓
Press 1/2 → Use Weapon Skills → Deal big damage
  ↓
Kill Enemy → Gain XP → Level Up!
  ↓
Profile auto-saves every 45 seconds
```

---

## 🚀 NEXT PHASE IDEAS:

After Phase 1 works:
- Add more enemy types (6+ total)
- Create equipment system (weapons/armor)
- Build party system (2-6 players)
- Add quest system (job quests, story)
- Expand skills (4-6 per job)
- Create more zones (Deep Tangle, Canopy, etc.)

---

**Ready to build! 🎮⚔️🌳**

*"Once Rootbound, forever bound."*
