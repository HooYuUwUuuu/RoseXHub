-- ============================================================================
-- ASIA EPEX Hub — Blox Fruits (Space Hub UI + Custom Icon 79782934897116)
-- Nền tảng nâng cấp từ GLF Copilot | Sáng lập bởi ADMIN ASIA EPEX / (OWNER)
-- UI: Space Hub UI Library (MobileButton + Auto Save Config)
-- ============================================================================

local ICON_ASSET_ID = "rbxassetid://79782934897116"

-- [1] SHIM MÔI TRƯỜNG & DỌN DẸP
local genv = (typeof(getgenv) == "function" and getgenv()) or _G
if genv.RoseXHub_Cleanup then
    local okC, errC = pcall(genv.RoseXHub_Cleanup)
    if not okC then warn("[ASIA EPEX] Cleanup Warning:", errC) end
end

local Connections = {}
local LoopIds = { SchedulerLoop = 0 }

genv.RoseXHub_Cleanup = function()
    LoopIds.SchedulerLoop = LoopIds.SchedulerLoop + 1
    local sched = genv.RoseXHub_Scheduler
    if sched then sched.running = false end
    
    for _, conn in pairs(Connections) do
        if typeof(conn) == "RBXScriptConnection" then
            pcall(function() conn:Disconnect() end)
        elseif typeof(conn) == "table" and typeof(conn.Disconnect) == "function" then
            pcall(conn.Disconnect)
        end
    end
    table.clear(Connections)
    
    local sg = genv["RoseXHub_ESP"]
    if sg and sg.Parent then pcall(function() sg:Destroy() end) end
end

-- [2] TẢI SPACE HUB UI LIBRARY
local okSH, SpaceHub = pcall(function()
    assert(typeof(loadstring) == "function", "Executor thiếu loadstring")
    return loadstring(game:HttpGet("https://raw.githubusercontent.com/hernapepellote2011-star/Official-space-hub/refs/heads/main/Space%20hub%20library.lua"))()
end)

if not okSH or not SpaceHub then
    warn("[ASIA EPEX] Không tải được Space Hub UI Library:", SpaceHub)
    pcall(genv.RoseXHub_Cleanup)
    return
end

-- ═══════════════════════════════════════════════
-- 3. SERVICES & KHỞI TẠO
-- ═══════════════════════════════════════════════
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local LocalPlayer = Players.LocalPlayer

local remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
local CommF_ = remotes and remotes:FindFirstChild("CommF_")
local CommA_ = remotes and remotes:FindFirstChild("CommA_")

if CommF_ and not CommF_:IsA("RemoteFunction") then CommF_ = nil end
if CommA_ and not CommA_:IsA("RemoteEvent") then CommA_ = nil end

-- ═══════════════════════════════════════════════
-- 4. SEA DETECTION
-- ═══════════════════════════════════════════════
local SEA_MAP = {
    [2753915549] = "Sea1", [85211729168715] = "Sea1",
    [4442272183] = "Sea2", [79091703265657] = "Sea2",
    [7449423635] = "Sea3", [100117331123089] = "Sea3",
}
local currentSea = SEA_MAP[game.PlaceId] or "Sea1"

-- ═══════════════════════════════════════════════
-- 5. HELPERS
-- ═══════════════════════════════════════════════
local function getChar() return LocalPlayer.Character end
local function getHum()
    local c = getChar()
    return c and c:FindFirstChildOfClass("Humanoid")
end
local function getHRP()
    local c = getChar()
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function pos()
    local h = getHRP()
    return h and h.Position or Vector3.zero
end
local function dist(a, b) return (a - b).Magnitude end

local function getLevel()
    local stats = LocalPlayer:FindFirstChild("leaderstats")
    if stats then
        local lv = stats:FindFirstChild("Level")
        if lv and typeof(lv.Value) == "number" then return lv.Value end
    end
    return 0
end

local function getEnemiesFolder()
    return workspace:FindFirstChild("Enemies") or workspace:FindFirstChild("NPCs")
end

-- ═══════════════════════════════════════════════
-- 6. QUEST ENGINE
-- ═══════════════════════════════════════════════
local QuestEngine = {}
local Quests, GuideModule = nil, nil

pcall(function()
    local q = ReplicatedStorage:FindFirstChild("Quests")
    if q and q:IsA("ModuleScript") then Quests = require(q) end
end)
pcall(function()
    local g = ReplicatedStorage:FindFirstChild("GuideModule")
    if g and g:IsA("ModuleScript") then GuideModule = require(g) end
end)

function QuestEngine.getCurrentQuest()
    local lvl = getLevel()
    if Quests and typeof(Quests) == "table" then
        local best, bestLv = nil, -1
        for questName, q in pairs(Quests) do
            if typeof(q) == "table" and q.LevelReq and q.Task then
                if lvl >= q.LevelReq and q.LevelReq > bestLv then
                    bestLv = q.LevelReq
                    best = { name = questName, data = q }
                end
            end
        end
        if best then
            for mobName, needed in pairs(best.data.Task) do
                return { name = best.name, mob = mobName, mobCount = needed, levelReq = best.data.LevelReq }
            end
        end
    end
    return nil
end

function QuestEngine.getMobSpawnCFrame(mobName)
    if not mobName then return nil end
    local clean = mobName:gsub("%s*%[Lv%.%s*%d+%]", ""):gsub("%s+", "")
    local spawns = workspace:FindFirstChild("EnemySpawns")
    if spawns then
        for _, sp in ipairs(spawns:GetChildren()) do
            if sp.Name == clean or string.find(sp.Name, clean, 1, true) then
                return sp.CFrame
            end
        end
    end
    return nil
end

function QuestEngine.findLivingMob(mobName, maxDist)
    maxDist = maxDist or 600
    local p = pos()
    local enemies = getEnemiesFolder()
    if not enemies then return nil end
    local best, bestD = nil, maxDist
    for _, mob in ipairs(enemies:GetChildren()) do
        if mob:IsA("Model") then
            local hrp = mob:FindFirstChild("HumanoidRootPart")
            local hum = mob:FindFirstChildOfClass("Humanoid")
            if hrp and hum and hum.Health > 0 then
                if mob.Name == mobName or string.find(mob.Name, mobName, 1, true) then
                    local d = dist(hrp.Position, p)
                    if d < bestD then bestD = d; best = mob end
                end
            end
        end
    end
    return best
end

function QuestEngine.findNearestEnemy(maxDist)
    maxDist = maxDist or 300
    local p = pos()
    local enemies = getEnemiesFolder()
    if not enemies then return nil end
    local best, bestD = nil, maxDist
    for _, mob in ipairs(enemies:GetChildren()) do
        if mob:IsA("Model") then
            local hrp = mob:FindFirstChild("HumanoidRootPart")
            local hum = mob:FindFirstChildOfClass("Humanoid")
            if hrp and hum and hum.Health > 0 then
                local d = dist(hrp.Position, p)
                if d < bestD then bestD = d; best = mob end
            end
        end
    end
    return best
end

function QuestEngine.getAllIslands()
    local list = {}
    local worldOrigin = workspace:FindFirstChild("_WorldOrigin")
    if worldOrigin then
        local locs = worldOrigin:FindFirstChild("Locations")
        if locs then
            for _, loc in ipairs(locs:GetChildren()) do
                if loc.Name ~= "Sea" then
                    local ok, px = pcall(function() return loc.Position or loc:GetPivot().Position end)
                    if ok and px then table.insert(list, { name = loc.Name, pos = px }) end
                end
            end
        end
    end
    return list
end

-- ═══════════════════════════════════════════════
-- 7. CACHE FRUIT & CHEST (OPTIMIZED)
-- ═══════════════════════════════════════════════
local fruitCache = {}
local chestCache = {}
local lastFruitRefresh = 0
local lastChestRefresh = 0

local function refreshFruitCache()
    table.clear(fruitCache)
    local target = workspace:FindFirstChild("Fruits") or workspace
    local count = 0
    for _, child in ipairs(target:GetChildren()) do
        count = count + 1
        if count % 100 == 0 then task.wait() end -- Tránh 400k steps
        if child:IsA("BasePart") and string.find(child.Name, "Fruit") then
            table.insert(fruitCache, child)
        end
    end
end

local function refreshChestCache()
    table.clear(chestCache)
    local target = workspace:FindFirstChild("Chests") or workspace
    local count = 0
    for _, child in ipairs(target:GetChildren()) do
        count = count + 1
        if count % 100 == 0 then task.wait() end
        if child:IsA("Model") and string.find(string.lower(child.Name), "chest") then
            table.insert(chestCache, child)
        end
    end
end

function QuestEngine.findNearestFruit(maxDist)
    if tick() - lastFruitRefresh > 5 then
        lastFruitRefresh = tick()
        task.spawn(refreshFruitCache)
    end
    local p = pos()
    local best, bestD = nil, maxDist or 500
    for _, f in ipairs(fruitCache) do
        if f and f.Parent then
            local d = dist(f.Position, p)
            if d < bestD then bestD = d; best = f end
        end
    end
    return best
end

local function findNearestChest(maxDist)
    if tick() - lastChestRefresh > 5 then
        lastChestRefresh = tick()
        task.spawn(refreshChestCache)
    end
    local p = pos()
    local best, bestD = nil, maxDist or 300
    for _, c in ipairs(chestCache) do
        if c and c.Parent then
            local ok, px = pcall(function() return c:GetPivot().Position end)
            if ok and px then
                local d = dist(px, p)
                if d < bestD then bestD = d; best = c end
            end
        end
    end
    return best
end

-- ═══════════════════════════════════════════════
-- 8. TWEEN MOVEMENT
-- ═══════════════════════════════════════════════
local TWEEN_SPEED = 210
local tweenConn, tweenTarget = nil, nil

local function stopTween()
    if tweenConn then
        tweenConn:Disconnect()
        tweenConn = nil
    end
end

local function flyTo(targetPos)
    tweenTarget = targetPos
    if tweenConn then return end
    local stateCooldown = 0
    tweenConn = RunService.Heartbeat:Connect(function(dt)
        local hrp, hum = getHRP(), getHum()
        if not hrp or not hum or hum.Health <= 0 then return end
        
        -- Noclip logic
        local c = getChar()
        if c then
            for _, p in ipairs(c:GetChildren()) do
                if p:IsA("BasePart") then p.CanCollide = false end
            end
        end

        stateCooldown = stateCooldown - dt
        if stateCooldown <= 0 then
            stateCooldown = 0.5
            if hum:GetState() ~= Enum.HumanoidStateType.Running then
                pcall(function() hum:ChangeState(Enum.HumanoidStateType.Running) end)
            end
        end

        local delta = tweenTarget - hrp.Position
        if delta.Magnitude <= TWEEN_SPEED * dt then
            hrp.CFrame = CFrame.new(tweenTarget)
            stopTween()
        else
            hrp.CFrame = hrp.CFrame + delta.Unit * TWEEN_SPEED * dt
        end
        hrp.AssemblyLinearVelocity = Vector3.zero
    end)
end

table.insert(Connections, { Disconnect = function() stopTween() end })

-- ═══════════════════════════════════════════════
-- 9. SCHEDULER (STABLE)
-- ═══════════════════════════════════════════════
local Scheduler = { features = {}, priorityOverrides = {}, active = nil, running = false }
genv.RoseXHub_Scheduler = Scheduler

function Scheduler.register(feature)
    assert(feature.id, "feature cần id")
    Scheduler.features[feature.id] = feature
    return feature
end

function Scheduler.setEnabled(id, enabled)
    local f = Scheduler.features[id]
    if f then f.enabled = enabled end
end

function Scheduler.getPriority(id)
    return Scheduler.priorityOverrides[id] or (Scheduler.features[id] and Scheduler.features[id].priority) or 0
end

function Scheduler.run()
    if Scheduler.running then return end
    Scheduler.running = true
    local currentLoopId = LoopIds.SchedulerLoop
    local accum = 0
    local busy = false
    
    local schedConn
    schedConn = RunService.Heartbeat:Connect(function(dt)
        if busy or not Scheduler.running or LoopIds.SchedulerLoop ~= currentLoopId then
            if not Scheduler.running and schedConn then schedConn:Disconnect() end
            return
        end
        
        accum = accum + (dt or 0.016)
        if accum < 0.15 then return end
        accum = 0
        busy = true

        local best = nil
        for id, f in pairs(Scheduler.features) do
            if f.enabled and f.shouldRun then
                local ok, want = pcall(f.shouldRun, f)
                if ok and want then
                    local prio = Scheduler.getPriority(id)
                    if not best or prio > best.priority then
                        best = { id = id, priority = prio, feature = f }
                    end
                end
            end
        end

        if best then
            if Scheduler.active ~= best.id then
                if Scheduler.active then
                    local old = Scheduler.features[Scheduler.active]
                    if old and old.onStop then pcall(old.onStop, old) end
                end
                Scheduler.active = best.id
                if best.feature.onStart then pcall(best.feature.onStart, best.feature) end
            end
            if best.feature.update then pcall(best.feature.update, best.feature, 0.15) end
        else
            if Scheduler.active then
                local old = Scheduler.features[Scheduler.active]
                if old and old.onStop then pcall(old.onStop, old) end
                Scheduler.active = nil
            end
        end
        busy = false
    end)
    table.insert(Connections, schedConn)
end

-- ═══════════════════════════════════════════════
-- 10. COMBAT & ESP
-- ═══════════════════════════════════════════════
local function equipMelee()
    local c = getChar()
    local bp = LocalPlayer:FindFirstChild("Backpack")
    if not c or not bp then return false end
    
    local tool = c:FindFirstChildOfClass("Tool")
    if tool and tool.ToolTip == "Melee" then return true end
    
    for _, t in ipairs(bp:GetChildren()) do
        if t:IsA("Tool") and t.ToolTip == "Melee" then
            local hum = c:FindFirstChildOfClass("Humanoid")
            if hum then pcall(function() hum:EquipTool(t) end) return true end
        end
    end
    return false
end

local function attackTarget(targetPart)
    if not targetPart or not targetPart.Parent then return end
    if CommA_ then pcall(function() CommA_:FireServer() end) end
    task.wait(0.02)
    if CommF_ then pcall(function() CommF_:InvokeServer("RegisterHit", targetPart, {}) end) end
end

local espScreen = Instance.new("ScreenGui")
espScreen.Name = "RoseXHub_ESP"
espScreen.ResetOnSpawn = false
espScreen.DisplayOrder = 999
genv.RoseXHub_ESP = espScreen
espScreen.Parent = LocalPlayer:WaitForChild("PlayerGui")

local ESP = { player = false, enemy = false, fruit = false, cache = {} }

local function makeLabel(color, size)
    local g = Instance.new("TextLabel")
    g.Parent = espScreen
    g.BackgroundTransparency = 1
    g.TextColor3 = color
    g.TextSize = size or 14
    g.Font = Enum.Font.GothamBold
    g.Size = UDim2.new(0, 200, 0, 20)
    g.ZIndex = 10
    return g
end

local espConn = RunService.RenderStepped:Connect(function()
    if not (ESP.player or ESP.enemy or ESP.fruit) then
        for _, v in pairs(ESP.cache) do v.Visible = false end
        return
    end
    
    local cam = workspace.CurrentCamera
    local myPos = pos()

    if ESP.enemy then
        local enemies = getEnemiesFolder()
        if enemies then
            for _, mob in ipairs(enemies:GetChildren()) do
                local hrp = mob:FindFirstChild("HumanoidRootPart")
                local hum = mob:FindFirstChildOfClass("Humanoid")
                if hrp and hum and hum.Health > 0 then
                    local pos3d, onScreen = cam:WorldToViewportPoint(hrp.Position)
                    if onScreen then
                        local key = "E_" .. mob:GetDebugId()
                        local label = ESP.cache[key] or makeLabel(Color3.fromRGB(255, 200, 50), 12)
                        ESP.cache[key] = label
                        label.Text = string.format("%s [%d]", mob.Name, math.floor(dist(hrp.Position, myPos)))
                        label.Position = UDim2.new(0, pos3d.X, 0, pos3d.Y - 20)
                        label.Visible = true
                    end
                end
            end
        end
    end
end)
table.insert(Connections, espConn)

-- ═══════════════════════════════════════════════
-- 11. FEATURES REGISTRATION
-- ═══════════════════════════════════════════════
Scheduler.register({
    id = "AutoFruit", priority = 100, enabled = false,
    shouldRun = function(self)
        self.target = QuestEngine.findNearestFruit(500)
        return self.target ~= nil
    end,
    update = function(self)
        if self.target and self.target.Parent then
            if dist(self.target.Position, pos()) < 10 then stopTween() else flyTo(self.target.Position) end
        end
    end,
})

Scheduler.register({
    id = "AutoFarm", priority = 50, enabled = false,
    shouldRun = function(self)
        self.target = QuestEngine.findNearestEnemy(300)
        return self.target ~= nil
    end,
    update = function(self)
        local hrp = self.target:FindFirstChild("HumanoidRootPart")
        if hrp then
            if dist(hrp.Position, pos()) > 15 then flyTo(hrp.Position + Vector3.new(0, 5, 0))
            else stopTween() equipMelee() attackTarget(hrp) end
        end
    end,
})

Scheduler.run()

-- ═══════════════════════════════════════════════
-- 12. SPACE HUB UI (ASIA EPEX BRANDING)
-- ═══════════════════════════════════════════════
local Window = SpaceHub:CreateWindow({
    Name = "ASIA EPEX Hub",
    Icon = ICON_ASSET_ID,
    Theme = "Space",
    Width = 600,
    Height = 420,
    ToggleKey = Enum.KeyCode.RightShift,
    MobileButton = true,
    ConfigurationSaving = { Enabled = true, FolderName = "ASIA_EPEX", FileName = "blox_fruit" }
})

local tabFarm = Window:CreateTab("Farm Main", 93364949241311)
local tabMisc = Window:CreateTab("Misc", 93364949241311)

tabFarm:CreateToggle({
    Name = "Auto Farm Level", Flag = "AutoFarm",
    Callback = function(v) Scheduler.setEnabled("AutoFarm", v) end
})

tabFarm:CreateToggle({
    Name = "Auto Nhặt Trái", Flag = "AutoFruit",
    Callback = function(v) Scheduler.setEnabled("AutoFruit", v) end
})

tabMisc:CreateSlider({
    Name = "WalkSpeed", Range = {16, 300}, Increment = 1, CurrentValue = 16,
    Callback = function(v) local h = getHum() if h then h.WalkSpeed = v end end
})

tabMisc:CreateButton({
    Name = "Xóa UI & Thoát",
    Callback = function()
        pcall(genv.RoseXHub_Cleanup)
        pcall(function() SpaceHub:Destroy() end)
    end
})

print("[ASIA EPEX] Hub Loaded Successfully | UNC Universal Script")
