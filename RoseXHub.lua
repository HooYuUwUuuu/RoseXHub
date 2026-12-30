--[[ RoseXHub v3.2 — Blox Fruits
    Full Dynamic: QuestEngine (GuideModule + Quests + workspace scan)
    Teleport đảo động từ _WorldOrigin.Locations
    Base: Luminosity Library (Luau modernized)
    
    CHỈ CẦN ĐỔI URL LUMINOSITY BÊN DƯỚI → CHẠY
    Chỉ dùng học tập / private server.
]]

local LUMINOSITY_URL = "https://raw.githubusercontent.com/HooYuUwUuuu/RoseXHub/refs/heads/main/Rosexhubuiframewok.lua"
local Luminosity = loadstring(game:HttpGet(LUMINOSITY_URL))()
Luminosity.Settings.Debug = true
Luminosity.LoadingScreen()

-- ═══════════════════════════════════════════════
-- 1. SERVICES
-- ═══════════════════════════════════════════════
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
local CommF_ = remotes and remotes:FindFirstChild("CommF_")
local CommA_ = remotes and remotes:FindFirstChild("CommA_")

-- ═══════════════════════════════════════════════
-- 2. SEA DETECTION
-- ═══════════════════════════════════════════════
local SEA_MAP = {
    [2753915549] = "Sea1", [85211729168715] = "Sea1",
    [4442272183] = "Sea2", [79091703265657] = "Sea2",
    [7449423635] = "Sea3", [100117331123089] = "Sea3",
}
local currentSea = SEA_MAP[game.PlaceId] or "Sea1"

-- ═══════════════════════════════════════════════
-- 3. HELPERS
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
-- 4. QUEST ENGINE (DYNAMIC — trái tim hệ thống)
-- ═══════════════════════════════════════════════
local QuestEngine = {}

local Quests = nil
local GuideModule = nil

pcall(function()
    local q = ReplicatedStorage:FindFirstChild("Quests")
    if q and q:IsA("ModuleScript") then Quests = require(q) end
end)
pcall(function()
    local g = ReplicatedStorage:FindFirstChild("GuideModule")
    if g and g:IsA("ModuleScript") then GuideModule = require(g) end
end)

-- Lấy quest hiện tại (level-based, dynamic)
function QuestEngine.getCurrentQuest()
    local lvl = getLevel()

    -- Ưu tiên Quests module
    if Quests and typeof(Quests) == "table" then
        local best, bestLv = nil, -1
        for questName, q in Quests do
            if typeof(q) == "table" and q.LevelReq and q.Task then
                if lvl >= q.LevelReq and q.LevelReq > bestLv then
                    bestLv = q.LevelReq
                    best = { name = questName, data = q }
                end
            end
        end
        if best then
            local mob, count = nil, 0
            for mobName, needed in best.data.Task do
                if typeof(mobName) == "string" and typeof(needed) == "number" then
                    mob = mobName
                    count = needed
                    break
                end
            end
            if mob then
                return {
                    name = best.name,
                    mob = mob,
                    mobCount = count,
                    levelReq = best.data.LevelReq,
                }
            end
        end
    end

    return nil
end

-- Tìm CFrame NPC theo tên (từ workspace.NPCs)
function QuestEngine.getNPCCFrame(npcName)
    if not npcName then return nil end
    local npcs = workspace:FindFirstChild("NPCs")
    if npcs then
        local npc = npcs:FindFirstChild(npcName)
        if npc and npc:FindFirstChild("HumanoidRootPart") then
            return npc.HumanoidRootPart.CFrame
        end
    end
    return nil
end

-- Tìm CFrame spawn của mob theo tên
function QuestEngine.getMobSpawnCFrame(mobName)
    if not mobName then return nil end
    local cleanName = mobName:gsub("%s*%[Lv%.%s*%d+%]", ""):gsub("%s+", "")
    local spawns = workspace:FindFirstChild("EnemySpawns")
    if spawns then
        for _, spawn in spawns:GetChildren() do
            if spawn.Name == cleanName or string.find(spawn.Name, cleanName, 1, true) then
                return spawn.CFrame
            end
        end
    end
    return nil
end

-- Tìm mob đang sống theo tên (ưu tiên cao nhất)
function QuestEngine.findLivingMob(mobName, maxDist)
    maxDist = maxDist or 600
    local p = pos()
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return nil end

    local best, bestD = nil, maxDist
    for _, mob in enemies:GetChildren() do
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

-- Tìm enemy gần nhất (bất kỳ loại nào)
function QuestEngine.findNearestEnemy(maxDist)
    maxDist = maxDist or 300
    local p = pos()
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return nil end
    local best, bestD = nil, maxDist
    for _, mob in enemies:GetChildren() do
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

-- Lấy danh sách đảo động từ _WorldOrigin.Locations
function QuestEngine.getAllIslands()
    local list = {}
    local worldOrigin = workspace:FindFirstChild("_WorldOrigin")
    if worldOrigin then
        local locs = worldOrigin:FindFirstChild("Locations")
        if locs then
            for _, loc in locs:GetChildren() do
                if loc.Name ~= "Sea" then
                    table.insert(list, { name = loc.Name, pos = loc.Position })
                end
            end
        end
    end
    return list
end

-- Tìm fruit gần nhất
function QuestEngine.findNearestFruit(maxDist)
    maxDist = maxDist or 500
    local p = pos()
    local best, bestD = nil, maxDist
    for _, d in workspace:GetDescendants() do
        if d:IsA("BasePart") and string.find(d.Name, "Fruit") and not d:FindFirstAncestorOfClass("Tool") then
            local dd = dist(d.Position, p)
            if dd < bestD then bestD = dd; best = d end
        end
    end
    return best
end

-- ═══════════════════════════════════════════════
-- 5. TWEEN MOVEMENT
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
            for _, p in c:GetChildren() do
                if p:IsA("BasePart") then p.CanCollide = false end
            end
        end
        local delta = tweenTarget - hrp.Position
        if delta.Magnitude <= TWEEN_SPEED * dt then
            hrp.CFrame = CFrame.new(tweenTarget)
        else
            hrp.CFrame = hrp.CFrame + delta.Unit * TWEEN_SPEED * dt
        end
        hrp.AssemblyLinearVelocity = Vector3.zero
    end)
end

-- ═══════════════════════════════════════════════
-- 6. SCHEDULER (Priority + Preemption)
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
    for id, f in Scheduler.features do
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
    task.spawn(function()
        while Scheduler.running do
            task.wait(0.1)
            local best = nil
            for id, f in Scheduler.features do
                if f.enabled and f.shouldRun then
                    local ok, want = pcall(f.shouldRun)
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
                        if old and old.onStop then pcall(old.onStop) end
                    end
                    Scheduler.active = best.id
                    if best.feature.onStart then pcall(best.feature.onStart) end
                end
                if best.feature.update then pcall(best.feature.update, 0.1) end
            else
                if Scheduler.active then
                    local old = Scheduler.features[Scheduler.active]
                    if old and old.onStop then pcall(old.onStop) end
                    Scheduler.active = nil
                end
            end
        end
    end)
end

-- ═══════════════════════════════════════════════
-- 7. COMBAT HELPERS
-- ═══════════════════════════════════════════════
local function equipMelee()
    local c, bp = getChar(), LocalPlayer:FindFirstChild("Backpack")
    if not c or not bp then return false end
    local eq = c:FindFirstChildOfClass("Tool")
    if eq and (eq.ToolTip == "Melee" or string.find(eq.Name, "Melee")) then return true end
    local melee = bp:FindFirstChild("Melee")
    if melee then
        local hum = c:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum:EquipTool(melee) end) end
        return true
    end
    return false
end

local function attackTarget(targetPart)
    if not targetPart then return end
    pcall(function() if CommA_ then CommA_:FireServer() end end)
    task.wait(0.03)
    pcall(function()
        if CommF_ then CommF_:InvokeServer("RegisterHit", targetPart, {}) end
    end)
end

local function autoBuso()
    local c = getChar()
    if c and not c:FindFirstChild("HasBuso") then
        pcall(function() if CommF_ then CommF_:InvokeServer("Buso") end end)
    end
end

-- ═══════════════════════════════════════════════
-- 8. ESP
-- ═══════════════════════════════════════════════
local ESP = { player = false, enemy = false, fruit = false, cache = {} }

local function clearESP()
    for _, g in ESP.cache do
        if g and g.Parent then g:Destroy() end
    end
    table.clear(ESP.cache)
end

local function makeLabel(color, size)
    local g = Instance.new("TextLabel")
    g.Parent = Luminosity.ScreenGui
    g.BackgroundTransparency = 1
    g.TextColor3 = color
    g.TextSize = size or 14
    g.Font = Enum.Font.GothamBold
    g.Size = UDim2.new(0, 240, 0, 18)
    g.AnchorPoint = Vector2.new(0.5, 0.5)
    g.ZIndex = 3
    return g
end

RunService.RenderStepped:Connect(function()
    if not (ESP.player or ESP.enemy or ESP.fruit) then return end
    local cam = workspace.CurrentCamera
    local myPos = pos()

    if ESP.player then
        for _, plr in Players:GetPlayers() do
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
                        g.Text = string.format("%s [%d]", plr.Name, math.floor(dist(hrp.Position, myPos)))
                        g.Position = UDim2.new(0, sp.X, 0, sp.Y - 30)
                        g.Visible = true
                    end
                end
            end
        end
    end

    if ESP.enemy then
        local enemies = workspace:FindFirstChild("Enemies")
        if enemies then
            for _, mob in enemies:GetChildren() do
                local hrp = mob:FindFirstChild("HumanoidRootPart")
                local hum = mob:FindFirstChildOfClass("Humanoid")
                if hrp and hum and hum.Health > 0 then
                    local ok, sp, on = pcall(function()
                        return cam:WorldToViewportPoint(hrp.Position)
                    end)
                    if ok and on then
                        local key = "E_" .. mob:GetDebugId()
                        local g = ESP.cache[key]
                        if not g or not g.Parent then
                            g = makeLabel(Color3.fromRGB(255, 200, 50), 12)
                            ESP.cache[key] = g
                        end
                        g.Text = string.format("%s [%d] HP:%d", mob.Name, math.floor(dist(hrp.Position, myPos)), hum.Health)
                        g.Position = UDim2.new(0, sp.X, 0, sp.Y - 25)
                        g.Visible = true
                    end
                end
            end
        end
    end

    if ESP.fruit then
        for _, d in workspace:GetDescendants() do
            if d:IsA("BasePart") and string.find(d.Name, "Fruit") then
                local ok, sp, on = pcall(function()
                    return cam:WorldToViewportPoint(d.Position)
                end)
                if ok and on then
                    local key = "F_" .. d:GetDebugId()
                    local g = ESP.cache[key]
                    if not g or not g.Parent then
                        g = makeLabel(Color3.fromRGB(255, 220, 100), 12)
                        ESP.cache[key] = g
                    end
                    g.Text = string.format("🍎 %s [%d]", d.Name, math.floor(dist(d.Position, myPos)))
                    g.Position = UDim2.new(0, sp.X, 0, sp.Y - 15)
                    g.Visible = true
                end
            end
        end
    end
end)

-- ═══════════════════════════════════════════════
-- 9. FEATURES
-- ═══════════════════════════════════════════════

-- AutoFruit (prio 100)
local AutoFruit = {
    id = "AutoFruit", priority = 100, enabled = false,
    target = nil, lastScan = 0,
    shouldRun = function()
        if tick() - AutoFruit.lastScan > 0.5 then
            AutoFruit.lastScan = tick()
            AutoFruit.target = QuestEngine.findNearestFruit(500)
        end
        return AutoFruit.target ~= nil and AutoFruit.target.Parent ~= nil
    end,
    onStart = function() print("[RoseXHub] ▶ AutoFruit") end,
    onStop = function() stopTween() end,
    update = function()
        local t = AutoFruit.target
        if not t or not t.Parent then return end
        if dist(t.Position, pos()) < 8 then stopTween()
        else flyTo(t.Position + Vector3.new(0, 3, 0)) end
    end,
}
Scheduler.register(AutoFruit)

-- AutoChest (prio 90)
local AutoChest = {
    id = "AutoChest", priority = 90, enabled = false,
    target = nil, lastScan = 0,
    shouldRun = function()
        if tick() - AutoChest.lastScan > 1 then
            AutoChest.lastScan = tick()
            AutoChest.target = nil
            local p = pos()
            for _, d in workspace:GetDescendants() do
                if d:IsA("Model") and string.find(string.lower(d.Name), "chest") then
                    if dist(d:GetPivot().Position, p) < 300 then
                        AutoChest.target = d; break
                    end
                end
            end
        end
        return AutoChest.target ~= nil and AutoChest.target.Parent ~= nil
    end,
    onStart = function() print("[RoseXHub] ▶ AutoChest") end,
    onStop = function() stopTween() end,
    update = function()
        local t = AutoChest.target
        if not t or not t.Parent then return end
        if dist(t:GetPivot().Position, pos()) < 8 then stopTween()
        else flyTo(t:GetPivot().Position + Vector3.new(0, 3, 0)) end
    end,
}
Scheduler.register(AutoChest)

-- AutoFarm (prio 50) — mob gần nhất
local AutoFarm = {
    id = "AutoFarm", priority = 50, enabled = false,
    target = nil, lastScan = 0,
    shouldRun = function()
        if tick() - AutoFarm.lastScan > 1 then
            AutoFarm.lastScan = tick()
            AutoFarm.target = QuestEngine.findNearestEnemy(300)
        end
        return AutoFarm.target ~= nil and AutoFarm.target.Parent ~= nil
    end,
    onStart = function() print("[RoseXHub] ▶ AutoFarm") end,
    onStop = function() stopTween() end,
    update = function()
        local t = AutoFarm.target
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
}
Scheduler.register(AutoFarm)

-- AutoQuest (prio 45) — DYNAMIC: tìm quest theo level, tìm mob theo tên
local AutoQuest = {
    id = "AutoQuest", priority = 45, enabled = false,
    quest = nil, lastCheck = 0, lastMobCheck = 0,
    currentMob = nil,
    shouldRun = function()
        if not AutoQuest.quest then
            if tick() - AutoQuest.lastCheck > 3 then
                AutoQuest.lastCheck = tick()
                AutoQuest.quest = QuestEngine.getCurrentQuest()
            end
        end
        return AutoQuest.quest ~= nil
    end,
    onStart = function()
        local q = AutoQuest.quest
        if q then
            print(string.format("[RoseXHub] ▶ AutoQuest: %s (Lv %d) → mob %s x%d",
                q.name, q.levelReq, q.mob, q.mobCount))
        end
    end,
    onStop = function()
        stopTween()
        AutoQuest.currentMob = nil
    end,
    update = function()
        local q = AutoQuest.quest
        if not q then return end

        -- Tìm mob đang sống theo tên (ưu tiên cao nhất)
        if tick() - AutoQuest.lastMobCheck > 1 then
            AutoQuest.lastMobCheck = tick()
            AutoQuest.currentMob = QuestEngine.findLivingMob(q.mob, 600)
        end

        local mob = AutoQuest.currentMob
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

        -- Không có mob sống → dùng spawn CFrame
        local spawnCF = QuestEngine.getMobSpawnCFrame(q.mob)
        if spawnCF then
            if dist(spawnCF.Position, pos()) > 20 then
                flyTo(spawnCF.Position + Vector3.new(0, 5, 0))
            end
        end
    end,
}
Scheduler.register(AutoQuest)

-- KillAura (prio 60)
local KillAura = {
    id = "KillAura", priority = 60, enabled = false,
    lastAttack = 0,
    shouldRun = function() return QuestEngine.findNearestEnemy(30) ~= nil end,
    onStart = function() print("[RoseXHub] ▶ KillAura") end,
    onStop = function() end,
    update = function()
        if tick() - KillAura.lastAttack < 0.1 then return end
        KillAura.lastAttack = tick()
        equipMelee()
        local enemies = workspace:FindFirstChild("Enemies")
        if enemies then
            local p = pos()
            for _, mob in enemies:GetChildren() do
                local hrp = mob:FindFirstChild("HumanoidRootPart")
                local hum = mob:FindFirstChildOfClass("Humanoid")
                if hrp and hum and hum.Health > 0 and dist(hrp.Position, p) < 30 then
                    attackTarget(hrp)
                end
            end
        end
    end,
}
Scheduler.register(KillAura)

-- AutoBuso (prio 30)
local AutoBuso = {
    id = "AutoBuso", priority = 30, enabled = false,
    shouldRun = function()
        local c = getChar()
        return c ~= nil and c:FindFirstChild("HasBuso") == nil
    end,
    onStart = function() end,
    onStop = function() end,
    update = function() autoBuso() end,
}
Scheduler.register(AutoBuso)

Scheduler.run()

-- ═══════════════════════════════════════════════
-- 10. UI
-- ═══════════════════════════════════════════════
local Window = Luminosity.new("RoseXHub", "v3.2 | " .. currentSea, "4370345701")

local SchedTab = Window:Tab("Scheduler", "6023426920")
local FarmTab = Window:Tab("Farm", "6031625146")
local TeleportTab = Window:Tab("Teleport", "6023426920")
local PlayerTab = Window:Tab("Player", "6023426915")
local CombatTab = Window:Tab("Combat", "6034818372")
local FruitTab = Window:Tab("Fruit", "6031625146")
local ConfigTab = Window:Tab("Config", "6023426920")

-- ═══════════════════════════════════════════════
-- TAB SCHEDULER
-- ═══════════════════════════════════════════════
local StatusFolder = SchedTab.Folder("Trạng thái", "Đang chạy gì")
local ActiveLabel = StatusFolder.TextLabel("Active: Idle")
local QueueLabel = StatusFolder.TextLabel("Queue: (trống)")

local ToggleFolder = SchedTab.Folder("Bật / Tắt", "Tick để bật")
ToggleFolder.Switch("Auto Nhặt Trái (100)", function(s) Scheduler.setEnabled("AutoFruit", s) end)
ToggleFolder.Switch("Auto Mở Chest (90)", function(s) Scheduler.setEnabled("AutoChest", s) end)
ToggleFolder.Switch("Kill Aura (60)", function(s) Scheduler.setEnabled("KillAura", s) end)
ToggleFolder.Switch("Auto Farm Level (50)", function(s) Scheduler.setEnabled("AutoFarm", s) end)
ToggleFolder.Switch("Auto Quest (45)", function(s) Scheduler.setEnabled("AutoQuest", s) end)
ToggleFolder.Switch("Auto Buso (30)", function(s) Scheduler.setEnabled("AutoBuso", s) end)

local PrioFolder = SchedTab.Folder("Độ ưu tiên", "Càng cao chạy trước")
for _, info in {
    {"AutoFruit", 100}, {"AutoChest", 90}, {"KillAura", 60},
    {"AutoFarm", 50}, {"AutoQuest", 45}, {"AutoBuso", 30},
} do
    PrioFolder.Slider(info[1], {Min=1, Max=200, Default=info[2], Precise=true}, function(v)
        Scheduler.setPriority(info[1], v)
    end)
end

task.spawn(function()
    while true do
        task.wait(0.3)
        ActiveLabel.Text = "Active: " .. (Scheduler.getActive() or "Idle")
        local q = Scheduler.getQueue()
        if #q == 0 then
            QueueLabel.Text = "Queue: (trống)"
        else
            local parts = {}
            for _, item in q do
                table.insert(parts, string.format("%s(%d)", item.id, item.priority))
            end
            QueueLabel.Text = "Queue: " .. table.concat(parts, ", ")
        end
    end
end)

-- ═══════════════════════════════════════════════
-- TAB FARM
-- ═══════════════════════════════════════════════
local FarmFolder = FarmTab.Folder("Auto Farm", "Farm tự động")
FarmFolder.Switch("Auto Farm Level", function(s) Scheduler.setEnabled("AutoFarm", s) end)
FarmFolder.Switch("Auto Quest (dynamic)", function(s) Scheduler.setEnabled("AutoQuest", s) end)
FarmFolder.Switch("Auto Mở Chest", function(s) Scheduler.setEnabled("AutoChest", s) end)

local QInfoFolder = FarmTab.Folder("Quest hiện tại", "Thông tin dynamic")
local QuestLabel = QInfoFolder.TextLabel("Quest: (chưa có)")

QInfoFolder.Button("Refresh quest info", "Refresh", function()
    local q = QuestEngine.getCurrentQuest()
    if q then
        QuestLabel.Text = string.format("Quest: %s | Lv %d | Mob: %s x%d",
            q.name, q.levelReq, q.mob, q.mobCount)
    else
        QuestLabel.Text = "Quest: (không tìm thấy cho Lv " .. getLevel() .. ")"
    end
end)

QInfoFolder.Button("In level hiện tại", "Level", function()
    Window:Alert("Level", "Level: " .. getLevel())
end)

QInfoFolder.Button("Test tìm mob của quest", "Test", function()
    local q = QuestEngine.getCurrentQuest()
    if q then
        local m = QuestEngine.findLivingMob(q.mob, 1000)
        if m then
            Window:Alert("Mob", string.format("Tìm thấy: %s (HP %d)", m.Name, m:FindFirstChildOfClass("Humanoid").Health))
        else
            local sp = QuestEngine.getMobSpawnCFrame(q.mob)
            Window:Alert("Mob", sp and "Chỉ có spawn CFrame, chưa có mob sống" or "Không có mob + không có spawn")
        end
    else
        Window:Alert("Mob", "Không có quest")
    end
end)

-- ═══════════════════════════════════════════════
-- TAB TELEPORT (Dynamic từ _WorldOrigin)
-- ═══════════════════════════════════════════════
local TpFolder = TeleportTab.Folder("Người chơi", "Teleport đến player")

local function playerList()
    local t = {}
    for _, p in Players:GetPlayers() do
        if p ~= LocalPlayer then table.insert(t, p.Name) end
    end
    return t
end

local playerDD = TpFolder.Dropdown("Chọn player", playerList(), function(name)
    local target = Players:FindFirstChild(name)
    if target and target.Character then
        local tr = target.Character:FindFirstChild("HumanoidRootPart")
        if tr then flyTo(tr.Position + Vector3.new(0, 3, 0)) end
    end
end)
Players.PlayerAdded:Connect(function() playerDD.Options = playerList() end)
Players.PlayerRemoving:Connect(function() playerDD.Options = playerList() end)

local IslandFolder = TeleportTab.Folder("Đảo (Dynamic)", "Tự lấy từ _WorldOrigin.Locations")

local function addIslandButtons()
    local islands = QuestEngine.getAllIslands()
    if #islands == 0 then
        IslandFolder.TextLabel("Không có đảo (workspace._WorldOrigin.Locations trống)")
        return
    end
    for _, island in islands do
        IslandFolder.Button(island.name, "Go", function()
            flyTo(island.pos + Vector3.new(0, 30, 0))
            print("[RoseXHub] Teleport tới: " .. island.name)
        end)
    end
    IslandFolder.TextLabel("Đã nạp " .. #islands .. " đảo từ game")
end

addIslandButtons()

local WpFolder = TeleportTab.Folder("Waypoint", "Lưu vị trí")
local savedWp = nil
WpFolder.Button("Lưu vị trí", "Save", function()
    savedWp = pos()
    Window:Alert("Waypoint", string.format("Đã lưu: %.1f, %.1f, %.1f", savedWp.X, savedWp.Y, savedWp.Z))
end)
WpFolder.Button("Quay lại", "Go", function()
    if savedWp then flyTo(savedWp) end
end)

-- ═══════════════════════════════════════════════
-- TAB PLAYER
-- ═══════════════════════════════════════════════
local StatFolder = PlayerTab.Folder("Chỉ số", "Speed / Jump")
StatFolder.Slider("Tốc độ", {Min=16, Max=200, Default=16, Precise=true}, function(v)
    local h = getHum()
    if h then h.WalkSpeed = v end
end)
StatFolder.Slider("Sức nhảy", {Min=50, Max=300, Default=50, Precise=true}, function(v)
    local h = getHum()
    if h then h.JumpPower = v end
end)

local EspFolder = PlayerTab.Folder("ESP", "Hiển thị thông tin")
EspFolder.Switch("Player ESP", function(s)
    ESP.player = s
    if not s then clearESP() end
end)
EspFolder.Switch("Enemy ESP", function(s)
    ESP.enemy = s
    if not s then clearESP() end
end)
EspFolder.Switch("Fruit ESP", function(s)
    ESP.fruit = s
    if not s then clearESP() end
end)

local QoLFolder = PlayerTab.Folder("QoL", "Tiện ích")
QoLFolder.Switch("Anti-AFK", function(s)
    if s then
        task.spawn(function()
            while true do
                task.wait(60)
                pcall(function() VirtualUser:ClickButton1(Vector2.new()) end)
            end
        end)
    end
end)

local noclipEnabled = false
QoLFolder.Switch("NoClip", function(s)
    noclipEnabled = s
    if s then
        task.spawn(function()
            while noclipEnabled do
                task.wait(0.1)
                local c = getChar()
                if c then
                    for _, p in c:GetChildren() do
                        if p:IsA("BasePart") then p.CanCollide = false end
                    end
                end
            end
        end)
    end
end)

QoLFolder.Button("Reduce Lag", "Apply", function()
    local Lighting = game:GetService("Lighting")
    Lighting.GlobalShadows = false
    Lighting.FogEnd = 9e9
    pcall(function()
        workspace.Terrain.WaterWaveSize = 0
        workspace.Terrain.WaterReflectance = 0
    end)
    for _, d in workspace:GetDescendants() do
        if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam")
            or d:IsA("Smoke") or d:IsA("Fire") or d:IsA("Sparkles") then
            pcall(function() d.Enabled = false end)
        end
    end
    Window:Alert("Reduce Lag", "Đã áp dụng")
end)

-- ═══════════════════════════════════════════════
-- TAB COMBAT
-- ═══════════════════════════════════════════════
local CombatFolder = CombatTab.Folder("Combat", "Chiến đấu")
CombatFolder.Switch("Kill Aura", function(s) Scheduler.setEnabled("KillAura", s) end)
CombatFolder.Switch("Auto Buso", function(s) Scheduler.setEnabled("AutoBuso", s) end)
CombatFolder.Button("Bật Buso ngay", "Buso", function() autoBuso() end)
CombatFolder.Button("Test attack", "Attack", function()
    local e = QuestEngine.findNearestEnemy(30)
    if e then
        local hrp = e:FindFirstChild("HumanoidRootPart")
        if hrp then
            equipMelee()
            attackTarget(hrp)
            print("[RoseXHub] Attacked " .. e.Name)
        end
    else
        Window:Alert("Attack", "Không có mob trong 30 studs")
    end
end)

-- ═══════════════════════════════════════════════
-- TAB FRUIT
-- ═══════════════════════════════════════════════
local FruitFolder = FruitTab.Folder("Fruit", "Trái cây")
FruitFolder.Switch("Fruit ESP", function(s)
    ESP.fruit = s
    if not s then clearESP() end
end)
FruitFolder.Switch("Auto Nhặt Trái", function(s) Scheduler.setEnabled("AutoFruit", s) end)
FruitFolder.Button("Tìm trái gần nhất", "Find", function()
    local f = QuestEngine.findNearestFruit(500)
    if f then
        Window:Alert("Fruit", string.format("%s @ %.0f, %.0f, %.0f", f.Name, f.Position.X, f.Position.Y, f.Position.Z))
    else
        Window:Alert("Fruit", "Không có trái trong 500 studs")
    end
end)

-- ═══════════════════════════════════════════════
-- TAB CONFIG
-- ═══════════════════════════════════════════════
local ConfigFolder = ConfigTab.Folder("Config", "Lưu / tải")
ConfigFolder.Button("Lưu config", "Save", function()
    local data = { Sea = currentSea, SavedAt = os.time(), Priorities = Scheduler.priorityOverrides }
    local ok = pcall(function() writefile("RoseXHub_config.json", HttpService:JSONEncode(data)) end)
    Window:Alert("Config", ok and "Đã lưu!" or "Lưu thất bại")
end)
ConfigFolder.Button("Tải config", "Load", function()
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile("RoseXHub_config.json")) end)
    if ok and data and data.Priorities then
        for id, p in data.Priorities do Scheduler.setPriority(id, p) end
        Window:Alert("Config", "Đã tải!")
    else
        Window:Alert("Config", "Không có file config")
    end
end)

local InfoFolder = ConfigTab.Folder("Thông tin", "Về script và game")
InfoFolder.TextLabel("RoseXHub v3.2 | Sea: " .. currentSea)
InfoFolder.TextLabel("Player: " .. LocalPlayer.Name)
InfoFolder.TextLabel("Level: " .. getLevel())
InfoFolder.TextLabel("Quests module: " .. (Quests and "✅" or "❌"))
InfoFolder.TextLabel("GuideModule: " .. (GuideModule and "✅" or "❌"))
InfoFolder.Button("In JobId", "Print", function()
    print("[RoseXHub] JobId = " .. game.JobId)
    Window:Alert("JobId", game.JobId)
end)

-- ═══════════════════════════════════════════════
-- READY
-- ═══════════════════════════════════════════════
print(string.format("[RoseXHub] ✅ v3.2 loaded | Sea: %s | Lv: %d", currentSea, getLevel()))
print("[RoseXHub] Quests module: " .. (Quests and "yes" or "no") .. " | GuideModule: " .. (GuideModule and "yes" or "no"))
print("[RoseXHub] Tab Farm → 'Refresh quest info' để xem quest sẽ làm")
print("[RoseXHub] Tab Teleport → 'Đảo (Dynamic)' để xem đảo đã nạp từ game")
