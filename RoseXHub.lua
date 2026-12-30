-- ============================================================================
-- RoseXHub v3.2 — Blox Fruits (Full Optimized & Rayfield Gen2 Edition)
-- Fix: Loại bỏ while-loop vô hạn (chuyển Scheduler sang RunService.Heartbeat),
--      truyền self đúng cho callback, IsA-check remote, LoopId cho Noclip,
--      xử lý pcall có cảnh báo, throttle Fruit ESP.
-- ============================================================================

-- [1] SHIM MÔI TRƯỜNG & DỌN DẸP BẢN CŨ
local genv = (typeof(getgenv) == "function" and getgenv()) or _G
if genv.RoseXHub_Cleanup then
    local okClean, errClean = pcall(genv.RoseXHub_Cleanup)
    if not okClean and errClean then
        warn("[RoseXHub Cleanup Warning]:", errClean)
    end
end

local Connections = {}
local LoopIds = { SchedulerLoop = 0 }

genv.RoseXHub_Cleanup = function()
    LoopIds.SchedulerLoop = LoopIds.SchedulerLoop + 1
    for _, conn in pairs(Connections) do
        if typeof(conn) == "RBXScriptConnection" then
            local okC, errC = pcall(function() conn:Disconnect() end)
            if not okC and errC then
                warn("[RoseXHub Connection Disconnect Error]:", errC)
            end
        elseif typeof(conn) == "table" and typeof(conn.Disconnect) == "function" then
            local okC, errC = pcall(conn.Disconnect)
            if not okC and errC then
                warn("[RoseXHub Table Disconnect Error]:", errC)
            end
        end
    end
    table.clear(Connections)
end

-- [2] TẢI RAYFIELD GEN2 UI
local okRay, Rayfield = pcall(function()
    assert(typeof(loadstring) == "function", "Executor không hỗ trợ loadstring")
    return loadstring(game:HttpGet("https://sirius.menu/gen2"))()
end)

if not okRay or not Rayfield then
    warn("[RoseXHub] Không thể tải Rayfield Gen2 UI!", Rayfield)
    if typeof(genv.RoseXHub_Cleanup) == "function" then
        pcall(genv.RoseXHub_Cleanup)
    end
    return
end

-- ═══════════════════════════════════════════════
-- 3. SERVICES & KHỞI TẠO
-- ═══════════════════════════════════════════════
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local VirtualUser = game:GetService("VirtualUser")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local LocalPlayer = Players.LocalPlayer

local remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
local CommF_ = remotes and remotes:FindFirstChild("CommF_")
local CommA_ = remotes and remotes:FindFirstChild("CommA_")

if CommF_ and not CommF_:IsA("RemoteFunction") then
    warn("[RoseXHub] CommF_ không phải RemoteFunction, bỏ qua.")
    CommF_ = nil
end
if CommA_ and not CommA_:IsA("RemoteEvent") then
    warn("[RoseXHub] CommA_ không phải RemoteEvent, bỏ qua.")
    CommA_ = nil
end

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
-- 5. HELPERS AN TOÀN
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

-- ═══════════════════════════════════════════════
-- 6. QUEST ENGINE (DYNAMIC)
-- ═══════════════════════════════════════════════
local QuestEngine = {}
local Quests = nil
local GuideModule = nil

local okQ, errQ = pcall(function()
    local q = ReplicatedStorage:FindFirstChild("Quests")
    if q and q:IsA("ModuleScript") then Quests = require(q) end
end)
if not okQ and errQ then warn("[RoseXHub Quest Warning]:", errQ) end

local okG, errG = pcall(function()
    local g = ReplicatedStorage:FindFirstChild("GuideModule")
    if g and g:IsA("ModuleScript") then GuideModule = require(g) end
end)
if not okG and errG then warn("[RoseXHub Guide Warning]:", errG) end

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
            local mob, count = nil, 0
            for mobName, needed in pairs(best.data.Task) do
                if typeof(mobName) == "string" and typeof(needed) == "number" then
                    mob = mobName
                    count = needed
                    break
                end
            end
            if mob then
                return { name = best.name, mob = mob, mobCount = count, levelReq = best.data.LevelReq }
            end
        end
    end
    return nil
end

function QuestEngine.getMobSpawnCFrame(mobName)
    if not mobName then return nil end
    local cleanName = mobName:gsub("%s*%[Lv%.%s*%d+%]", ""):gsub("%s+", "")
    local spawns = workspace:FindFirstChild("EnemySpawns")
    if spawns then
        for _, spawn in ipairs(spawns:GetChildren()) do
            if spawn.Name == cleanName or string.find(spawn.Name, cleanName, 1, true) then
                return spawn.CFrame
            end
        end
    end
    return nil
end

function QuestEngine.findLivingMob(mobName, maxDist)
    maxDist = maxDist or 600
    local p = pos()
    local enemies = workspace:FindFirstChild("Enemies")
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
    local enemies = workspace:FindFirstChild("Enemies")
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
                    table.insert(list, { name = loc.Name, pos = loc.Position })
                end
            end
        end
    end
    return list
end

function QuestEngine.findNearestFruit(maxDist)
    maxDist = maxDist or 500
    local p = pos()
    local best, bestD = nil, maxDist
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("BasePart") and string.find(d.Name, "Fruit") and not d:FindFirstAncestorOfClass("Tool") then
            local dd = dist(d.Position, p)
            if dd < bestD then bestD = dd; best = d end
        end
    end
    return best
end

-- ═══════════════════════════════════════════════
-- 7. TWEEN MOVEMENT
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
    tweenConn = RunService.Heartbeat:Connect(function(dt)
        local hrp, hum = getHRP(), getHum()
        if not hrp or not hum or hum.Health <= 0 then return end
        local c = getChar()
        if c then
            for _, p in ipairs(c:GetChildren()) do
                if p:IsA("BasePart") then p.CanCollide = false end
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
-- 8. SCHEDULER (EVENT-DRIVEN, KHÔNG WHILE-LOOP)
-- ═══════════════════════════════════════════════
local Scheduler = { features = {}, priorityOverrides = {}, active = nil, running = false }

function Scheduler.register(feature)
    assert(feature.id, "feature cần id")
    Scheduler.features[feature.id] = feature
    return feature
end

function Scheduler.setEnabled(id, enabled)
    local f = Scheduler.features[id]
    if f then f.enabled = enabled end
end

function Scheduler.setPriority(id, p)
    Scheduler.priorityOverrides[id] = p
end

function Scheduler.getPriority(id)
    local o = Scheduler.priorityOverrides[id]
    if o then return o end
    local f = Scheduler.features[id]
    return f and f.priority or 0
end

function Scheduler.getActive() return Scheduler.active end

function Scheduler.getQueue()
    local list = {}
    for id, f in pairs(Scheduler.features) do
        if f.enabled and id ~= Scheduler.active then
            table.insert(list, { id = id, priority = Scheduler.getPriority(id) })
        end
    end
    table.sort(list, function(a, b) return a.priority > b.priority end)
    return list
end

function Scheduler.run()
    if Scheduler.running then return end
    Scheduler.running = true
    local currentLoopId = LoopIds.SchedulerLoop
    local accum = 0
    local schedConn
    schedConn = RunService.Heartbeat:Connect(function(dt)
        if not Scheduler.running or LoopIds.SchedulerLoop ~= currentLoopId then
            if schedConn then schedConn:Disconnect() end
            return
        end
        accum += dt
        if accum < 0.1 then return end
        accum = 0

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
                    if old and old.onStop then
                        local okS, errS = pcall(old.onStop, old)
                        if not okS then warn("[RoseXHub Scheduler onStop Error]:", errS) end
                    end
                end
                Scheduler.active = best.id
                if best.feature.onStart then
                    local okSt, errSt = pcall(best.feature.onStart, best.feature)
                    if not okSt then warn("[RoseXHub Scheduler onStart Error]:", errSt) end
                end
            end
            if best.feature.update then
                local okU, errU = pcall(best.feature.update, best.feature, 0.1)
                if not okU then warn("[RoseXHub Scheduler update Error]:", errU) end
            end
        else
            if Scheduler.active then
                local old = Scheduler.features[Scheduler.active]
                if old and old.onStop then
                    local okS, errS = pcall(old.onStop, old)
                    if not okS then warn("[RoseXHub Scheduler onStop Error]:", errS) end
                end
                Scheduler.active = nil
            end
        end
    end)
    table.insert(Connections, schedConn)
end

-- ═══════════════════════════════════════════════
-- 9. COMBAT & ESP
-- ═══════════════════════════════════════════════
local function equipMelee()
    local c, bp = getChar(), LocalPlayer:FindFirstChild("Backpack")
    if not c or not bp then return false end
    local eq = c:FindFirstChildOfClass("Tool")
    if eq and (eq.ToolTip == "Melee" or string.find(eq.Name, "Melee")) then return true end
    local melee = bp:FindFirstChild("Melee")
    if melee then
        local hum = c:FindFirstChildOfClass("Humanoid")
        if hum then
            local okE, errE = pcall(function() hum:EquipTool(melee) end)
            if not okE then warn("[RoseXHub Equip Error]:", errE) end
        end
        return true
    end
    return false
end

local function attackTarget(targetPart)
    if not targetPart then return end
    if CommA_ and CommA_:IsA("RemoteEvent") then
        local ok1, err1 = pcall(function() CommA_:FireServer() end)
        if not ok1 then warn("[RoseXHub CommA Error]:", err1) end
    end
    task.wait(0.03)
    if CommF_ and CommF_:IsA("RemoteFunction") then
        local ok2, err2 = pcall(function() CommF_:InvokeServer("RegisterHit", targetPart, {}) end)
        if not ok2 then warn("[RoseXHub CommF Error]:", err2) end
    end
end

local function autoBuso()
    local c = getChar()
    if c and not c:FindFirstChild("HasBuso") then
        if CommF_ and CommF_:IsA("RemoteFunction") then
            local ok, err = pcall(function() CommF_:InvokeServer("Buso") end)
            if not ok then warn("[RoseXHub Buso Error]:", err) end
        end
    end
end

local ESP = { player = false, enemy = false, fruit = false, cache = {} }
local fruitCache = {}
local lastFruitScan = 0

local function clearESP()
    for _, g in pairs(ESP.cache) do
        if g and g.Parent then g:Destroy() end
    end
    table.clear(ESP.cache)
    table.clear(fruitCache)
end

local function makeLabel(color, size)
    local parent = Rayfield.CoreGui or LocalPlayer:FindFirstChild("PlayerGui")
    if not parent then return nil end
    local g = Instance.new("TextLabel")
    g.Parent = parent
    g.BackgroundTransparency = 1
    g.TextColor3 = color
    g.TextSize = size or 14
    g.Font = Enum.Font.GothamBold
    g.Size = UDim2.new(0, 240, 0, 18)
    g.AnchorPoint = Vector2.new(0.5, 0.5)
    g.ZIndex = 3
    return g
end

local espConn = RunService.RenderStepped:Connect(function()
    if not (ESP.player or ESP.enemy or ESP.fruit) then
        if next(ESP.cache) then clearESP() end
        return
    end
    local cam = workspace.CurrentCamera
    local myPos = pos()

    if ESP.player then
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer and plr.Character then
                local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
                if hrp then
                    local ok, sp, on = pcall(function() return cam:WorldToViewportPoint(hrp.Position) end)
                    if ok and on then
                        local key = "P_" .. plr.Name
                        local g = ESP.cache[key]
                        if not g or not g.Parent then
                            g = makeLabel(Color3.fromRGB(255, 80, 80), 14)
                            ESP.cache[key] = g
                        end
                        if g then
                            g.Text = string.format("%s [%d]", plr.Name, math.floor(dist(hrp.Position, myPos)))
                            g.Position = UDim2.new(0, sp.X, 0, sp.Y - 30)
                            g.Visible = true
                        end
                    end
                end
            end
        end
    end

    if ESP.enemy then
        local enemies = workspace:FindFirstChild("Enemies")
        if enemies then
            for _, mob in ipairs(enemies:GetChildren()) do
                local hrp = mob:FindFirstChild("HumanoidRootPart")
                local hum = mob:FindFirstChildOfClass("Humanoid")
                if hrp and hum and hum.Health > 0 then
                    local ok, sp, on = pcall(function() return cam:WorldToViewportPoint(hrp.Position) end)
                    if ok and on then
                        local key = "E_" .. mob:GetDebugId()
                        local g = ESP.cache[key]
                        if not g or not g.Parent then
                            g = makeLabel(Color3.fromRGB(255, 200, 50), 12)
                            ESP.cache[key] = g
                        end
                        if g then
                            g.Text = string.format("%s [%d] HP:%d", mob.Name, math.floor(dist(hrp.Position, myPos)), hum.Health)
                            g.Position = UDim2.new(0, sp.X, 0, sp.Y - 25)
                            g.Visible = true
                        end
                    end
                end
            end
        end
    end

    if ESP.fruit then
        if tick() - lastFruitScan > 0.5 then
            lastFruitScan = tick()
            table.clear(fruitCache)
            for _, d in ipairs(workspace:GetDescendants()) do
                if d:IsA("BasePart") and string.find(d.Name, "Fruit") then
                    table.insert(fruitCache, d)
                end
            end
        end
        for _, d in ipairs(fruitCache) do
            if d and d.Parent then
                local ok, sp, on = pcall(function() return cam:WorldToViewportPoint(d.Position) end)
                if ok and on then
                    local key = "F_" .. d:GetDebugId()
                    local g = ESP.cache[key]
                    if not g or not g.Parent then
                        g = makeLabel(Color3.fromRGB(255, 220, 100), 12)
                        ESP.cache[key] = g
                    end
                    if g then
                        g.Text = string.format("🍎 %s [%d]", d.Name, math.floor(dist(d.Position, myPos)))
                        g.Position = UDim2.new(0, sp.X, 0, sp.Y - 15)
                        g.Visible = true
                    end
                end
            end
        end
    end
end)
table.insert(Connections, espConn)

-- ═══════════════════════════════════════════════
-- 10. FEATURES REGISTRATION
-- ═══════════════════════════════════════════════
Scheduler.register({
    id = "AutoFruit", priority = 100, enabled = false, target = nil, lastScan = 0,
    shouldRun = function(self)
        if tick() - self.lastScan > 0.5 then
            self.lastScan = tick()
            self.target = QuestEngine.findNearestFruit(500)
        end
        return self.target ~= nil and self.target.Parent ~= nil
    end,
    onStart = function(self) print("[RoseXHub] ▶ AutoFruit") end,
    onStop = function(self) stopTween() end,
    update = function(self)
        local t = self.target
        if not t or not t.Parent then return end
        if dist(t.Position, pos()) < 8 then stopTween()
        else flyTo(t.Position + Vector3.new(0, 3, 0)) end
    end,
})

Scheduler.register({
    id = "AutoChest", priority = 90, enabled = false, target = nil, lastScan = 0,
    shouldRun = function(self)
        if tick() - self.lastScan > 1 then
            self.lastScan = tick()
            self.target = nil
            local p = pos()
            for _, d in ipairs(workspace:GetDescendants()) do
                if d:IsA("Model") and string.find(string.lower(d.Name), "chest") then
                    if dist(d:GetPivot().Position, p) < 300 then
                        self.target = d; break
                    end
                end
            end
        end
        return self.target ~= nil and self.target.Parent ~= nil
    end,
    onStart = function(self) print("[RoseXHub] ▶ AutoChest") end,
    onStop = function(self) stopTween() end,
    update = function(self)
        local t = self.target
        if not t or not t.Parent then return end
        if dist(t:GetPivot().Position, pos()) < 8 then stopTween()
        else flyTo(t:GetPivot().Position + Vector3.new(0, 3, 0)) end
    end,
})

Scheduler.register({
    id = "AutoFarm", priority = 50, enabled = false, target = nil, lastScan = 0,
    shouldRun = function(self)
        if tick() - self.lastScan > 1 then
            self.lastScan = tick()
            self.target = QuestEngine.findNearestEnemy(300)
        end
        return self.target ~= nil and self.target.Parent ~= nil
    end,
    onStart = function(self) print("[RoseXHub] ▶ AutoFarm") end,
    onStop = function(self) stopTween() end,
    update = function(self)
        local t = self.target
        if not t or not t.Parent then return end
        local hrp = t:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        if dist(hrp.Position, pos()) > 15 then
            flyTo(hrp.Position + Vector3.new(0, 5, 0))
        else
            stopTween()
            equipMelee()
            attackTarget(hrp)
        end
    end,
})

Scheduler.register({
    id = "AutoQuest", priority = 45, enabled = false, quest = nil, lastCheck = 0, lastMobCheck = 0, currentMob = nil,
    shouldRun = function(self)
        if not self.quest then
            if tick() - self.lastCheck > 3 then
                self.lastCheck = tick()
                self.quest = QuestEngine.getCurrentQuest()
            end
        end
        return self.quest ~= nil
    end,
    onStart = function(self)
        local q = self.quest
        if q then
            print(string.format("[RoseXHub] ▶ AutoQuest: %s (Lv %d) → mob %s x%d", q.name, q.levelReq, q.mob, q.mobCount))
        end
    end,
    onStop = function(self)
        stopTween()
        self.currentMob = nil
    end,
    update = function(self)
        local q = self.quest
        if not q then return end
        if tick() - self.lastMobCheck > 1 then
            self.lastMobCheck = tick()
            self.currentMob = QuestEngine.findLivingMob(q.mob, 600)
        end
        local mob = self.currentMob
        if mob and mob.Parent then
            local hrp = mob:FindFirstChild("HumanoidRootPart")
            if hrp then
                if dist(hrp.Position, pos()) > 15 then
                    flyTo(hrp.Position + Vector3.new(0, 5, 0))
                else
                    stopTween()
                    equipMelee()
                    attackTarget(hrp)
                end
                return
            end
        end
        local spawnCF = QuestEngine.getMobSpawnCFrame(q.mob)
        if spawnCF then
            if dist(spawnCF.Position, pos()) > 20 then
                flyTo(spawnCF.Position + Vector3.new(0, 5, 0))
            end
        end
    end,
})

Scheduler.register({
    id = "KillAura", priority = 60, enabled = false, lastAttack = 0,
    shouldRun = function() return QuestEngine.findNearestEnemy(30) ~= nil end,
    onStart = function() print("[RoseXHub] ▶ KillAura") end,
    onStop = function() end,
    update = function(self)
        if tick() - self.lastAttack < 0.1 then return end
        self.lastAttack = tick()
        equipMelee()
        local enemies = workspace:FindFirstChild("Enemies")
        if enemies then
            local p = pos()
            for _, mob in ipairs(enemies:GetChildren()) do
                local hrp = mob:FindFirstChild("HumanoidRootPart")
                local hum = mob:FindFirstChildOfClass("Humanoid")
                if hrp and hum and hum.Health > 0 and dist(hrp.Position, p) < 30 then
                    attackTarget(hrp)
                end
            end
        end
    end,
})

Scheduler.register({
    id = "AutoBuso", priority = 30, enabled = false,
    shouldRun = function()
        local c = getChar()
        return c ~= nil and c:FindFirstChild("HasBuso") == nil
    end,
    onStart = function() end,
    onStop = function() end,
    update = function() autoBuso() end,
})

Scheduler.run()

-- ═══════════════════════════════════════════════
-- 11. RAYFIELD GEN2 UI INTERFACE
-- ═══════════════════════════════════════════════
local window = Rayfield:CreateWindow({
    name = "RoseXHub",
    subtitle = "v3.2 | " .. currentSea,
    sidebarLayout = true,
})

local tabScheduler = window:CreateTab({ name = "Scheduler", icon = 93364949241311 })
local tabFarm      = window:CreateTab({ name = "Farm",      icon = 93364949241311 })
local tabTeleport  = window:CreateTab({ name = "Teleport",  icon = 93364949241311 })
local tabPlayer    = window:CreateTab({ name = "Player",    icon = 93364949241311 })
local tabCombat    = window:CreateTab({ name = "Combat",    icon = 93364949241311 })
local tabFruit     = window:CreateTab({ name = "Fruit",     icon = 93364949241311 })
local tabConfig    = window:CreateTab({ name = "Config",    icon = 93364949241311 })

-- Scheduler Tab
tabScheduler:CreateToggle({ name = "Auto Nhặt Trái (100)", callback = function(v) Scheduler.setEnabled("AutoFruit", v) end })
tabScheduler:CreateToggle({ name = "Auto Mở Chest (90)", callback = function(v) Scheduler.setEnabled("AutoChest", v) end })
tabScheduler:CreateToggle({ name = "Kill Aura (60)", callback = function(v) Scheduler.setEnabled("KillAura", v) end })
tabScheduler:CreateToggle({ name = "Auto Farm Level (50)", callback = function(v) Scheduler.setEnabled("AutoFarm", v) end })
tabScheduler:CreateToggle({ name = "Auto Quest (45)", callback = function(v) Scheduler.setEnabled("AutoQuest", v) end })
tabScheduler:CreateToggle({ name = "Auto Buso (30)", callback = function(v) Scheduler.setEnabled("AutoBuso", v) end })

-- Farm Tab
tabFarm:CreateToggle({ name = "Auto Farm Level", callback = function(v) Scheduler.setEnabled("AutoFarm", v) end })
tabFarm:CreateToggle({ name = "Auto Quest (dynamic)", callback = function(v) Scheduler.setEnabled("AutoQuest", v) end })
tabFarm:CreateToggle({ name = "Auto Mở Chest", callback = function(v) Scheduler.setEnabled("AutoChest", v) end })
tabFarm:CreateButton({ name = "In Level Hiện Tại", callback = function() print("[RoseXHub] Level: " .. getLevel()) end })

-- Teleport Tab
local islands = QuestEngine.getAllIslands()
for _, island in ipairs(islands) do
    tabTeleport:CreateButton({ name = "Đảo: " .. island.name, callback = function() flyTo(island.pos + Vector3.new(0, 30, 0)) end })
end

local savedWp = nil
tabTeleport:CreateButton({ name = "Lưu Vị Trí Hiện Tại", callback = function() savedWp = pos() print("[RoseXHub] Đã lưu waypoint!") end })
tabTeleport:CreateButton({ name = "Tele Đến Waypoint", callback = function() if savedWp then flyTo(savedWp + Vector3.new(0, 5, 0)) end end })

-- Player Tab
tabPlayer:CreateSlider({ name = "WalkSpeed", Range = {16, 350}, Increment = 1, CurrentValue = 16, Flag = "WS", Callback = function(v)
    local hum = getHum()
    if hum then hum.WalkSpeed = v end
end })
tabPlayer:CreateSlider({ name = "JumpPower", Range = {50, 400}, Increment = 1, CurrentValue = 50, Flag = "JP", Callback = function(v)
    local hum = getHum()
    if hum then hum.JumpPower = v end
end })

local noclipConn = nil
local noclipLoopId = 0
tabPlayer:CreateToggle({ name = "Noclip (Đi xuyên tường)", callback = function(s)
    noclipLoopId = noclipLoopId + 1
    local myLoopId = noclipLoopId
    if noclipConn then
        noclipConn:Disconnect()
        noclipConn = nil
    end
    if s then
        noclipConn = RunService.Stepped:Connect(function()
            if noclipLoopId ~= myLoopId then
                if noclipConn then noclipConn:Disconnect() noclipConn = nil end
                return
            end
            local c = getChar()
            if c then
                local okNC, errNC = pcall(function()
                    for _, part in ipairs(c:GetDescendants()) do
                        if part:IsA("BasePart") then part.CanCollide = false end
                    end
                end)
                if not okNC and errNC then warn("[RoseXHub Noclip Error]:", errNC) end
            end
        end)
        table.insert(Connections, noclipConn)
    end
end })

-- Combat Tab
tabCombat:CreateToggle({ name = "Kill Aura", callback = function(v) Scheduler.setEnabled("KillAura", v) end })
tabCombat:CreateToggle({ name = "Auto Buso", callback = function(v) Scheduler.setEnabled("AutoBuso", v) end })

-- Fruit Tab
tabFruit:CreateToggle({ name = "Auto Nhặt Trái", callback = function(v) Scheduler.setEnabled("AutoFruit", v) end })
tabFruit:CreateToggle({ name = "ESP Trái Ác Quỷ", callback = function(v) ESP.fruit = v end })

-- Config Tab
tabConfig:CreateButton({ name = "Rejoin Server", callback = function()
    local okR, errR = pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
    if not okR then warn("[RoseXHub Rejoin Error]:", errR) end
end })
tabConfig:CreateButton({ name = "Xóa UI & Thoát Script", callback = function()
    local ok1, err1 = pcall(genv.RoseXHub_Cleanup)
    if not ok1 then warn("[RoseXHub Cleanup Error]:", err1) end
    local ok2, err2 = pcall(function() Rayfield:Destroy() end)
    if not ok2 then warn("[RoseXHub Destroy Error]:", err2) end
    print("[RoseXHub] Đã gỡ bỏ script thành công.")
end })

print("[RoseXHub v3.2] Successfully loaded and fully initialized with Rayfield Gen2!")
