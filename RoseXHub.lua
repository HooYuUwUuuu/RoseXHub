-- ============================================================================
-- RoseXHub v3.4.2 — Blox Fruits (Space Hub UI + Custom Icon 79782934897116)
-- UI: Space Hub UI Library (MobileButton + Auto Save Config)
-- Icon: rbxassetid://79782934897116
-- ============================================================================

local ICON_ASSET_ID = "rbxassetid://79782934897116"

-- [1] SHIM MÔI TRƯỜNG & DỌN DẸP
local genv = (typeof(getgenv) == "function" and getgenv()) or _G
if genv.RoseXHub_Cleanup then
    local okC, errC = pcall(genv.RoseXHub_Cleanup)
    if not okC then warn("[RoseXHub Cleanup Warning]:", errC) end
end

local Connections = {}
local LoopIds = { SchedulerLoop = 0 }

genv.RoseXHub_Cleanup = function()
    LoopIds.SchedulerLoop = LoopIds.SchedulerLoop + 1
    local sched = genv.RoseXHub_Scheduler
    if sched then sched.running = false end
    for _, conn in pairs(Connections) do
        if typeof(conn) == "RBXScriptConnection" then
            local ok, err = pcall(function() conn:Disconnect() end)
            if not ok then warn("[RoseXHub Disconnect]:", err) end
        elseif typeof(conn) == "table" and typeof(conn.Disconnect) == "function" then
            local ok, err = pcall(conn.Disconnect)
            if not ok then warn("[RoseXHub Table Disconnect]:", err) end
        end
    end
    table.clear(Connections)
    for _, name in ipairs({"RoseXHub_ESP"}) do
        local sg = genv[name]
        if sg and sg.Parent then pcall(function() sg:Destroy() end) end
    end
end

-- [2] TẢI SPACE HUB UI LIBRARY
local okSH, SpaceHub = pcall(function()
    assert(typeof(loadstring) == "function", "Executor thiếu loadstring")
    return loadstring(game:HttpGet("https://raw.githubusercontent.com/hernapepellote2011-star/Official-space-hub/refs/heads/main/Space%20hub%20library.lua"))()
end)
if not okSH or not SpaceHub then
    warn("[RoseXHub] Không tải được Space Hub UI Library:", SpaceHub)
    pcall(genv.RoseXHub_Cleanup)
    return
end

-- ═══════════════════════════════════════════════
-- 3. SERVICES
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

if CommF_ and not CommF_:IsA("RemoteFunction") then
    warn("[RoseXHub] CommF_ không phải RemoteFunction")
    CommF_ = nil
end
if CommA_ and not CommA_:IsA("RemoteEvent") then
    warn("[RoseXHub] CommA_ không phải RemoteEvent")
    CommA_ = nil
end
if not CommF_ then warn("[RoseXHub] ⚠ CommF_ nil — combat/quest sẽ không hoạt động") end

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
    local f = workspace:FindFirstChild("Enemies")
    if f then return f end
    for _, child in ipairs(workspace:GetChildren()) do
        if child:IsA("Folder") and string.find(child.Name, "Enem") then
            return child
        end
    end
    return nil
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
            local mob, count = nil, 0
            for mobName, needed in pairs(best.data.Task) do
                if typeof(mobName) == "string" and typeof(needed) == "number" then
                    mob = mobName; count = needed; break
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
                    local ok, px = pcall(function()
                        return loc.Position or loc:GetPivot().Position
                    end)
                    if ok and px then
                        table.insert(list, { name = loc.Name, pos = px })
                    end
                end
            end
        end
    end
    return list
end

-- ═══════════════════════════════════════════════
-- 7. CACHE FRUIT & CHEST
-- ═══════════════════════════════════════════════
local fruitCache = {}
local lastFruitRefresh = 0

local function refreshFruitCache()
    table.clear(fruitCache)
    local fruitsFolder = workspace:FindFirstChild("Fruits") or workspace:FindFirstChild("Fruit")
    if fruitsFolder then
        for _, child in ipairs(fruitsFolder:GetChildren()) do
            if child:IsA("BasePart") and string.find(child.Name, "Fruit") then
                table.insert(fruitCache, child)
            end
        end
        return
    end
    for _, child in ipairs(workspace:GetChildren()) do
        if child:IsA("BasePart") and string.find(child.Name, "Fruit") then
            table.insert(fruitCache, child)
        end
    end
end

function QuestEngine.findNearestFruit(maxDist)
    maxDist = maxDist or 500
    if tick() - lastFruitRefresh > 2 then
        lastFruitRefresh = tick()
        refreshFruitCache()
    end
    local p = pos()
    local best, bestD = nil, maxDist
    for _, f in ipairs(fruitCache) do
        if f and f.Parent then
            local d = dist(f.Position, p)
            if d < bestD then bestD = d; best = f end
        end
    end
    return best
end

local chestCache = {}
local lastChestRefresh = 0

local function refreshChestCache()
    table.clear(chestCache)
    local chestFolder = workspace:FindFirstChild("Chests") or workspace:FindFirstChild("Chest")
    if chestFolder then
        for _, child in ipairs(chestFolder:GetChildren()) do
            if child:IsA("Model") then
                table.insert(chestCache, child)
            end
        end
        return
    end
    for _, child in ipairs(workspace:GetChildren()) do
        if child:IsA("Model") and string.find(string.lower(child.Name), "chest") then
            table.insert(chestCache, child)
        end
    end
end

local function findNearestChest(maxDist)
    maxDist = maxDist or 300
    if tick() - lastChestRefresh > 3 then
        lastChestRefresh = tick()
        refreshChestCache()
    end
    local p = pos()
    local best, bestD = nil, maxDist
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
        local c = getChar()
        if c then
            for _, p in ipairs(c:GetChildren()) do
                if p:IsA("BasePart") then p.CanCollide = false end
            end
        end
        stateCooldown = stateCooldown - dt
        if stateCooldown <= 0 then
            stateCooldown = 0.5
            local curState = hum:GetState()
            if curState ~= Enum.HumanoidStateType.Running then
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
-- 9. SCHEDULER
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
    local busy = false
    local schedConn
    schedConn = RunService.Heartbeat:Connect(function(dt)
        if busy then return end
        if not Scheduler.running or LoopIds.SchedulerLoop ~= currentLoopId then
            if schedConn then schedConn:Disconnect() end
            return
        end
        accum = accum + (dt or 0.016)
        if accum < 0.1 then return end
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
                    if old and old.onStop then
                        local ok, err = pcall(old.onStop, old)
                        if not ok then warn("[onStop Error]:", err) end
                    end
                end
                Scheduler.active = best.id
                if best.feature.onStart then
                    local ok, err = pcall(best.feature.onStart, best.feature)
                    if not ok then warn("[onStart Error]:", err) end
                end
            end
            if best.feature.update then
                local ok, err = pcall(best.feature.update, best.feature, 0.1)
                if not ok then warn("[update Error]:", err) end
            end
        else
            if Scheduler.active then
                local old = Scheduler.features[Scheduler.active]
                if old and old.onStop then
                    local ok, err = pcall(old.onStop, old)
                    if not ok then warn("[onStop Error]:", err) end
                end
                Scheduler.active = nil
            end
        end

        busy = false
    end)
    table.insert(Connections, schedConn)
end

-- ═══════════════════════════════════════════════
-- 10. COMBAT
-- ═══════════════════════════════════════════════
local function equipMelee()
    local c = getChar()
    if not c then return false end
    local eq = c:FindFirstChildOfClass("Tool")
    if eq and eq.ToolTip == "Melee" then return true end
    local bp = LocalPlayer:FindFirstChild("Backpack")
    if not bp then return false end
    for _, tool in ipairs(bp:GetChildren()) do
        if tool:IsA("Tool") and tool.ToolTip == "Melee" then
            local hum = c:FindFirstChildOfClass("Humanoid")
            if hum then
                local ok = pcall(function() hum:EquipTool(tool) end)
                if ok then return true end
            end
        end
    end
    return false
end

local function attackTarget(targetPart)
    if not targetPart or not targetPart.Parent then return end
    local c = getChar()
    if not c then return end
    local hum = c:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return end

    if CommF_ and CommF_:IsA("RemoteFunction") then
        local ok = pcall(function() CommF_:InvokeServer("RegisterHit", targetPart, {}) end)
        if ok then return end
    end
    if CommA_ and CommA_:IsA("RemoteEvent") then
        pcall(function() CommA_:FireServer() end)
        return
    end
    local tool = c:FindFirstChildOfClass("Tool")
    if tool then pcall(function() tool:Activate() end) end
end

local function autoBuso()
    local c = getChar()
    if c and not c:FindFirstChild("HasBuso") then
        if CommF_ and CommF_:IsA("RemoteFunction") then
            local ok, err = pcall(function() CommF_:InvokeServer("Buso") end)
            if not ok then warn("[Buso Error]:", err) end
        end
    end
end

-- ═══════════════════════════════════════════════
-- 11. ESP
-- ═══════════════════════════════════════════════
local espScreen = Instance.new("ScreenGui")
espScreen.Name = "RoseXHub_ESP"
espScreen.ResetOnSpawn = false
espScreen.IgnoreGuiInset = true
espScreen.DisplayOrder = 999
espScreen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
genv.RoseXHub_ESP = espScreen

do
    local parent = (SpaceHub.CoreGui or SpaceHub.Gui) or LocalPlayer:FindFirstChild("PlayerGui")
    if parent then
        espScreen.Parent = parent
    else
        LocalPlayer:WaitForChild("PlayerGui", 5)
        espScreen.Parent = LocalPlayer:FindFirstChild("PlayerGui")
    end
end

local ESP = { player = false, enemy = false, fruit = false, cache = {} }

local function clearESP()
    for _, g in pairs(ESP.cache) do
        if g and g.Parent then g:Destroy() end
    end
    table.clear(ESP.cache)
end

local function makeLabel(color, size)
    local g = Instance.new("TextLabel")
    g.Parent = espScreen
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
                    local ok, sp, on = pcall(function()
                        return cam:WorldToViewportPoint(hrp.Position)
                    end)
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
        local enemies = getEnemiesFolder()
        if enemies then
            for _, mob in ipairs(enemies:GetChildren()) do
                local hrp = mob:FindFirstChild("HumanoidRootPart")
                local hum = mob:FindFirstChildOfClass("Humanoid")
                if hrp and hum and hum.Health > 0 then
                    local ok, sp, on = pcall(function()
                        return cam:WorldToViewportPoint(hrp.Position)
                    end)
                    if ok and on then
                        local id
                        pcall(function() id = mob:GetDebugId() end)
                        local key = "E_" .. mob.Name .. "_" .. tostring(id or mob:GetFullName())
                        local g = ESP.cache[key]
                        if not g or not g.Parent then
                            g = makeLabel(Color3.fromRGB(255, 200, 50), 12)
                            ESP.cache[key] = g
                        end
                        if g then
                            g.Text = string.format("%s [%d] HP:%d",
                                mob.Name, math.floor(dist(hrp.Position, myPos)), hum.Health)
                            g.Position = UDim2.new(0, sp.X, 0, sp.Y - 25)
                            g.Visible = true
                        end
                    end
                end
            end
        end
    end

    if ESP.fruit then
        if tick() - lastFruitRefresh > 2 then
            lastFruitRefresh = tick()
            refreshFruitCache()
        end
        for _, d in ipairs(fruitCache) do
            if d and d.Parent then
                local ok, sp, on = pcall(function()
                    return cam:WorldToViewportPoint(d.Position)
                end)
                if ok and on then
                    local id
                    pcall(function() id = d:GetDebugId() end)
                    local key = "F_" .. d.Name .. "_" .. tostring(id or d:GetFullName())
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
-- 12. FEATURES REGISTRATION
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
            self.target = findNearestChest(300)
        end
        return self.target ~= nil and self.target.Parent ~= nil
    end,
    onStart = function(self) print("[RoseXHub] ▶ AutoChest") end,
    onStop = function(self) stopTween() end,
    update = function(self)
        local t = self.target
        if not t or not t.Parent then return end
        local ok, px = pcall(function() return t:GetPivot().Position end)
        if ok and px then
            if dist(px, pos()) < 8 then stopTween()
            else flyTo(px + Vector3.new(0, 3, 0)) end
        end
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
        if not self.quest or tick() - self.lastCheck > 30 then
            if tick() - self.lastCheck > 3 then
                self.lastCheck = tick()
                local newQuest = QuestEngine.getCurrentQuest()
                if newQuest and (not self.quest or newQuest.name ~= self.quest.name) then
                    self.quest = newQuest
                end
            end
        end
        return self.quest ~= nil
    end,
    onStart = function(self)
        local q = self.quest
        if q then
            print(string.format("[RoseXHub] ▶ AutoQuest: %s (Lv %d) → mob %s x%d",
                q.name, q.levelReq, q.mob, q.mobCount))
        end
    end,
    onStop = function(self)
        stopTween()
        self.currentMob = nil
        self.quest = nil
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
        local enemies = getEnemiesFolder()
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
-- 13. ICON INJECTION (DÙNG ID 79782934897116)
-- ═══════════════════════════════════════════════
local function injectRoseXIcon()
    local spaceGui
    local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
    local coreGui = (pcall(function() return game:GetService("CoreGui") end)) and game:GetService("CoreGui") or nil

    local function isSpaceGui(sg)
        if not sg:IsA("ScreenGui") then return false end
        if string.find(string.lower(sg.Name), "space") then return true end
        for _, d in ipairs(sg:GetDescendants()) do
            if d:IsA("TextLabel") and (d.Text == "RoseXHub" or string.find(d.Text, "Space Hub")) then
                return true
            end
        end
        return false
    end

    for _ = 1, 20 do
        task.wait(0.25)
        if playerGui then
            for _, sg in ipairs(playerGui:GetChildren()) do
                if isSpaceGui(sg) and sg.Name ~= "RoseXHub_ESP" then
                    spaceGui = sg
                    break
                end
            end
        end
        if not spaceGui and coreGui then
            local ok, list = pcall(function() return coreGui:GetChildren() end)
            if ok then
                for _, sg in ipairs(list) do
                    if isSpaceGui(sg) and sg.Name ~= "RoseXHub_ESP" then
                        spaceGui = sg
                        break
                    end
                end
            end
        end
        if spaceGui then break end
    end

    if not spaceGui then return end

    -- Gắn icon vào các ImageLabel/ImageButton header/logo
    for _, d in ipairs(spaceGui:GetDescendants()) do
        if d:IsA("ImageLabel") or d:IsA("ImageButton") then
            local n = string.lower(d.Name)
            if string.find(n, "logo") or string.find(n, "icon") or string.find(n, "image") then
                d.Image = ICON_ASSET_ID
                d.ImageTransparency = 0
            end
        end
    end

    -- Gắn icon vào nút nổi Mobile
    for _, d in ipairs(spaceGui:GetDescendants()) do
        if d:IsA("ImageButton") or d:IsA("TextButton") then
            local n = string.lower(d.Name)
            local isMobile = string.find(n, "mobile") or string.find(n, "float")
                or string.find(n, "toggle") or string.find(n, "open")
            if isMobile then
                if d:IsA("ImageButton") then
                    d.Image = ICON_ASSET_ID
                    d.ImageTransparency = 0
                elseif d:IsA("TextButton") then
                    d.Text = ""
                    d.BackgroundTransparency = 1
                    local img = d:FindFirstChildOfClass("ImageLabel")
                    if not img then
                        img = Instance.new("ImageLabel")
                        img.Name = "RoseX_FloatingIcon"
                        img.Size = UDim2.fromScale(1, 1)
                        img.BackgroundTransparency = 1
                        img.Image = ICON_ASSET_ID
                        img.ScaleType = Enum.ScaleType.Fit
                        img.Parent = d
                    else
                        img.Image = ICON_ASSET_ID
                    end
                end
            end
        end
    end
end

-- ═══════════════════════════════════════════════
-- 14. SPACE HUB UI
-- ═══════════════════════════════════════════════
local Window = SpaceHub:CreateWindow({
    Name = "RoseXHub",
    Icon = ICON_ASSET_ID,
    Theme = "Space",
    Width = 600,
    Height = 420,
    ToggleKey = Enum.KeyCode.RightShift,
    MobileButton = true,
    LoadingScreen = true,
    LoadingDuration = 2,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "RoseXHub",
        FileName = "config",
    },
    Discord = { Enabled = false },
    KeySystem = false,
})

task.spawn(injectRoseXIcon)

local tabScheduler = Window:CreateTab("Scheduler", 93364949241311)
local tabFarm      = Window:CreateTab("Farm",     93364949241311)
local tabTeleport  = Window:CreateTab("Teleport", 93364949241311)
local tabPlayer    = Window:CreateTab("Player",   93364949241311)
local tabCombat    = Window:CreateTab("Combat",   93364949241311)
local tabFruit     = Window:CreateTab("Fruit",    93364949241311)
local tabDebug     = Window:CreateTab("Debug",    93364949241311)
local tabConfig    = Window:CreateTab("Config",   93364949241311)

-- Scheduler Tab
tabScheduler:CreateToggle({
    Name = "Auto Nhặt Trái (100)", Flag = "AutoFruit",
    CurrentValue = false,
    Callback = function(v) Scheduler.setEnabled("AutoFruit", v) end,
})
tabScheduler:CreateToggle({
    Name = "Auto Mở Chest (90)", Flag = "AutoChest",
    CurrentValue = false,
    Callback = function(v) Scheduler.setEnabled("AutoChest", v) end,
})
tabScheduler:CreateToggle({
    Name = "Kill Aura (60)", Flag = "KillAura",
    CurrentValue = false,
    Callback = function(v) Scheduler.setEnabled("KillAura", v) end,
})
tabScheduler:CreateToggle({
    Name = "Auto Farm Level (50)", Flag = "AutoFarm",
    CurrentValue = false,
    Callback = function(v) Scheduler.setEnabled("AutoFarm", v) end,
})
tabScheduler:CreateToggle({
    Name = "Auto Quest (45)", Flag = "AutoQuest",
    CurrentValue = false,
    Callback = function(v) Scheduler.setEnabled("AutoQuest", v) end,
})
tabScheduler:CreateToggle({
    Name = "Auto Buso (30)", Flag = "AutoBuso",
    CurrentValue = false,
    Callback = function(v) Scheduler.setEnabled("AutoBuso", v) end,
})

-- Farm Tab
tabFarm:CreateToggle({
    Name = "Auto Farm Level", Flag = "Farm_AutoFarm",
    CurrentValue = false,
    Callback = function(v) Scheduler.setEnabled("AutoFarm", v) end,
})
tabFarm:CreateToggle({
    Name = "Auto Quest (dynamic)", Flag = "Farm_AutoQuest",
    CurrentValue = false,
    Callback = function(v) Scheduler.setEnabled("AutoQuest", v) end,
})
tabFarm:CreateToggle({
    Name = "Auto Mở Chest", Flag = "Farm_AutoChest",
    CurrentValue = false,
    Callback = function(v) Scheduler.setEnabled("AutoChest", v) end,
})
tabFarm:CreateButton({
    Name = "In Level Hiện Tại",
    Callback = function() print("[RoseXHub] Level: " .. getLevel()) end,
})

-- Teleport Tab
local islands = QuestEngine.getAllIslands()
for _, island in ipairs(islands) do
    tabTeleport:CreateButton({
        Name = "Đảo: " .. island.name,
        Callback = function() flyTo(island.pos + Vector3.new(0, 30, 0)) end,
    })
end

local savedWp = nil
tabTeleport:CreateButton({
    Name = "Lưu Vị Trí Hiện Tại",
    Callback = function()
        savedWp = pos()
        print("[RoseXHub] Đã lưu waypoint!")
    end,
})
tabTeleport:CreateButton({
    Name = "Tele Đến Waypoint",
    Callback = function()
        if savedWp then flyTo(savedWp + Vector3.new(0, 5, 0)) end
    end,
})

-- Player Tab
tabPlayer:CreateSlider({
    Name = "WalkSpeed", Range = {16, 350}, Increment = 1, CurrentValue = 16,
    Flag = "WS", Suffix = "studs/s",
    Callback = function(v)
        local hum = getHum()
        if hum then hum.WalkSpeed = v end
    end,
})
tabPlayer:CreateSlider({
    Name = "JumpPower", Range = {50, 400}, Increment = 1, CurrentValue = 50,
    Flag = "JP", Suffix = "power",
    Callback = function(v)
        local hum = getHum()
        if hum then hum.JumpPower = v end
    end,
})

local noclipConn = nil
local noclipLoopId = 0
tabPlayer:CreateToggle({
    Name = "Noclip (Đi xuyên tường)", Flag = "Noclip",
    CurrentValue = false,
    Callback = function(s)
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
                    local ok, err = pcall(function()
                        for _, part in ipairs(c:GetDescendants()) do
                            if part:IsA("BasePart") then part.CanCollide = false end
                        end
                    end)
                    if not ok then warn("[Noclip Error]:", err) end
                end
            end)
            table.insert(Connections, noclipConn)
        end
    end,
})

-- Combat Tab
tabCombat:CreateToggle({
    Name = "Kill Aura", Flag = "Combat_KillAura",
    CurrentValue = false,
    Callback = function(v) Scheduler.setEnabled("KillAura", v) end,
})
tabCombat:CreateToggle({
    Name = "Auto Buso", Flag = "Combat_AutoBuso",
    CurrentValue = false,
    Callback = function(v) Scheduler.setEnabled("AutoBuso", v) end,
})
tabCombat:CreateButton({
    Name = "Test Equip Melee",
    Callback = function()
        local ok = equipMelee()
        print("[RoseXHub] equipMelee:", ok)
    end,
})
tabCombat:CreateButton({
    Name = "Test Attack Mob Gần Nhất",
    Callback = function()
        local e = QuestEngine.findNearestEnemy(50)
        if e then
            local hrp = e:FindFirstChild("HumanoidRootPart")
            if hrp then
                equipMelee()
                attackTarget(hrp)
                print("[RoseXHub] Đã attack:", e.Name)
                return
            end
        end
        print("[RoseXHub] Không có mob gần")
    end,
})

-- Fruit Tab
tabFruit:CreateToggle({
    Name = "Auto Nhặt Trái", Flag = "Fruit_AutoFruit",
    CurrentValue = false,
    Callback = function(v) Scheduler.setEnabled("AutoFruit", v) end,
})
tabFruit:CreateToggle({
    Name = "ESP Trái Ác Quỷ", Flag = "Fruit_ESP",
    CurrentValue = false,
    Callback = function(v) ESP.fruit = v end,
})

-- Debug Tab
tabDebug:CreateToggle({
    Name = "ESP Player", Flag = "Debug_ESPPlayer",
    CurrentValue = false,
    Callback = function(v) ESP.player = v end,
})
tabDebug:CreateToggle({
    Name = "ESP Enemy", Flag = "Debug_ESPEnemy",
    CurrentValue = false,
    Callback = function(v) ESP.enemy = v end,
})
tabDebug:CreateButton({
    Name = "Print thông tin",
    Callback = function()
        print("[RoseXHub] === DEBUG INFO ===")
        print("Sea:", currentSea, "| Level:", getLevel())
        print("CommF_:", CommF_ ~= nil, "| CommA_:", CommA_ ~= nil)
        print("Quests module:", Quests ~= nil, "| GuideModule:", GuideModule ~= nil)
        print("Enemies folder:", getEnemiesFolder() ~= nil)
        print("Fruit cache:", #fruitCache, "| Chest cache:", #chestCache)
        print("Character:", getChar() ~= nil, "| Humanoid:", getHum() ~= nil)
        print("Scheduler active:", Scheduler.getActive())
        print("Position:", pos())
    end,
})
tabDebug:CreateButton({
    Name = "Force refresh cache",
    Callback = function()
        lastFruitRefresh = 0
        lastChestRefresh = 0
        refreshFruitCache()
        refreshChestCache()
        print("[RoseXHub] Đã refresh cache | Fruit:", #fruitCache, "| Chest:", #chestCache)
    end,
})
tabDebug:CreateButton({
    Name = "Test Buso",
    Callback = function()
        autoBuso()
        print("[RoseXHub] Đã gọi Buso")
    end,
})

-- Config Tab
tabConfig:CreateButton({
    Name = "Rejoin Server",
    Callback = function()
        local ok, err = pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
        if not ok then warn("[Rejoin Error]:", err) end
    end,
})
tabConfig:CreateButton({
    Name = "Xóa UI & Thoát",
    Callback = function()
        local ok1, err1 = pcall(genv.RoseXHub_Cleanup)
        if not ok1 then warn("[Cleanup Error]:", err1) end
        local ok2, err2 = pcall(function() SpaceHub:Destroy() end)
        if not ok2 then warn("[Destroy Error]:", err2) end
        print("[RoseXHub] Đã thoát.")
    end,
})

print("[RoseXHub v3.4.2] Loaded | Icon: " .. ICON_ASSET_ID .. " | Sea:", currentSea, "| Lv:", getLevel())
print("[RoseXHub] CommF_:", CommF_ ~= nil, "| Quests:", Quests ~= nil, "| Enemies:", getEnemiesFolder() ~= nil)
