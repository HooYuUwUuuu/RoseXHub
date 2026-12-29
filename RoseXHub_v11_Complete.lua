--!strict
-- =====================================================================
-- ROSEXHUB v11 - ALL-IN-ONE BLOX FRUIT HUB (COMPLETE EDITION)
-- Hợp nhất: Boot Splash Screen + UI Adapter (ASIAEDITION) + Live HUD +
--           Priority System (Fruit > Farm) + Performance Engine +
--           Anti-Cheat Engine + Island Teleport (Tween/TP) +
--           Auto Mastery + Auto Stats + Auto Random/Store Fruit
-- =====================================================================

-- [1] DỌN DẸP BẢN CŨ & SHIM MÔI TRƯỜNG
local genv: {[string]: any} = (typeof(getgenv) == "function" and getgenv()) or (_G :: any)
for _, legacyKey in ipairs({ "RoseXHub_Cleanup", "AsiaEpex_Cleanup" }) do
	local cleanupFn = genv[legacyKey]
	if typeof(cleanupFn) == "function" then
		local ok, err = pcall(cleanupFn)
		if not ok then
			warn(string.format("[RoseXHub Legacy Cleanup (%s)]: %s", legacyKey, tostring(err)))
		end
	end
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")
local GuiService = game:GetService("GuiService")

local LocalPlayer = Players.LocalPlayer

-- [2] CẤU HÌNH TRUNG TÂM, PRESET, MÀU SẮC & TỌA ĐỘ ĐẢO
local DefaultConfig = {
	-- Farm & Priority
	AutoFarm = false,
	AutoFruitPickup = true,
	FruitPriorityOverFarm = true,
	FruitMaxDistance = 2500,
	FruitPickupTimeout = 12,
	FruitBringBeforeTouch = false,
	TargetMode = "Nearest", -- "Nearest" | "LowHP"
	TargetMobName = "",
	PositionMode = "Above", -- "Above" | "Behind"
	FaceTarget = true,
	BringMobs = false,
	BringRadius = 85,
	BringSpacing = 4,
	HeightOffset = 15,
	DistanceOffset = 6,
	SmoothFactor = 0.35,
	AutoStopLowHP = false,
	StopHealthPct = 25,

	-- Combat
	FastAttack = true,
	AttackInterval = 0.12,
	AutoEquip = true,
	WeaponFilter = "All", -- "All" | "Melee" | "Sword"
	AutoBuso = false,
	AutoKen = false,
	AutoSkills = false,
	SkillCooldown = 3.5,
	SkillZ = true,
	SkillX = true,
	SkillC = true,
	SkillV = false,

	-- Island Teleport & World
	SelectedIsland = "Starter Island",
	TweenSpeed = 280,
	UseTweenTravel = true,

	-- Auto Mastery & Stats
	AutoMastery = false,
	MasteryType = "Blox Fruit", -- "Blox Fruit" | "Sword" | "Gun" | "Melee"
	MasterySwitchHealthPct = 25,
	AutoStats = false,
	SelectedStat = "Melee", -- "Melee" | "Defense" | "Sword" | "Gun" | "Demon Fruit"

	-- Fruit / Shop
	AutoRandomFruit = false,
	AutoStoreFruit = false,

	-- Movement & Performance
	CustomMovement = false,
	WalkSpeed = 16,
	JumpPower = 50,
	NoClip = true,
	AntiAFK = true,
	AutoRejoinError = false,
	LowPerfMode = true,
	FarmTickInterval = 0.1,
	HUDInterval = 0.35,

	-- Anti-Cheat Engine
	ACEnabled = true,
	ACAutoMitigate = true,
	ACWatchHookIntegrity = false,

	-- UI / HUD
	ShowHUD = true,
	CompactHUD = true,
	AccentPreset = "Rose", -- "Rose" | "Crimson" | "Cobalt"
	PanicKey = Enum.KeyCode.RightShift,
	ToggleUIKey = Enum.KeyCode.Insert,
}

local Config = table.clone(DefaultConfig)

local Presets: {[string]: {[string]: any}} = {
	Safe = {
		HeightOffset = 22,
		DistanceOffset = 9,
		SmoothFactor = 0.2,
		AttackInterval = 0.22,
		SkillCooldown = 5.0,
		BringMobs = false,
		AutoStopLowHP = true,
		StopHealthPct = 40,
		PositionMode = "Above",
	},
	Balanced = {
		HeightOffset = 15,
		DistanceOffset = 6,
		SmoothFactor = 0.35,
		AttackInterval = 0.12,
		SkillCooldown = 3.5,
		BringMobs = true,
		BringRadius = 85,
		AutoStopLowHP = true,
		StopHealthPct = 25,
		PositionMode = "Above",
	},
	Aggressive = {
		HeightOffset = 10,
		DistanceOffset = 4,
		SmoothFactor = 0.65,
		AttackInterval = 0.08,
		SkillCooldown = 2.0,
		BringMobs = true,
		BringRadius = 120,
		AutoStopLowHP = false,
		StopHealthPct = 15,
		PositionMode = "Behind",
	},
}

local AccentPalette: {[string]: Color3} = {
	Rose = Color3.fromRGB(244, 63, 94),
	Crimson = Color3.fromRGB(220, 38, 38),
	Cobalt = Color3.fromRGB(59, 130, 246),
}

local Islands: {[string]: Vector3} = {
	-- Sea 1
	["Starter Island"] = Vector3.new(1059, 16, 1545),
	["Jungle"] = Vector3.new(-1612, 37, 149),
	["Pirate Village"] = Vector3.new(-1181, 5, 3803),
	["Desert"] = Vector3.new(944, 21, 4373),
	["Frozen Village"] = Vector3.new(1347, 105, -1319),
	["Marine Fortress"] = Vector3.new(-4914, 51, 4281),
	["Skylands"] = Vector3.new(-4869, 734, -2667),
	["Prison"] = Vector3.new(4875, 6, 734),
	["Colosseum"] = Vector3.new(-1427, 7, -2792),
	["Magma Village"] = Vector3.new(-5247, 13, 8504),
	["Fountain City"] = Vector3.new(5127, 60, 4105),
	-- Sea 2
	["Kingdom of Rose"] = Vector3.new(-427, 73, 1835),
	["Green Zone"] = Vector3.new(-2448, 73, -3210),
	["Graveyard"] = Vector3.new(-5411, 49, -721),
	["Snow Mountain"] = Vector3.new(753, 408, -5274),
	["Ice Castle"] = Vector3.new(5505, 40, -6178),
	-- Sea 3
	["Port Town"] = Vector3.new(-290, 7, 5343),
	["Hydra Island"] = Vector3.new(5749, 612, -276),
	["Floating Turtle"] = Vector3.new(-13274, 532, -7579),
	["Castle on the Sea"] = Vector3.new(-5074, 315, -3153),
	["Haunted Castle"] = Vector3.new(-9515, 165, 5786),
}

local IslandNames: {string} = {}
for name in pairs(Islands) do
	table.insert(IslandNames, name)
end
table.sort(IslandNames)

-- [3] BOOT SPLASH / STARTUP DIAGNOSTICS OVERLAY
type BootStepState = "PENDING" | "RUNNING" | "DONE" | "WARN"
type BootStepItem = {
	id: string,
	label: string,
	state: BootStepState,
	detail: string,
	row: TextLabel?,
}

local function ResolveGuiParent(player: Player): Instance
	local ok, core = pcall(function() return game:GetService("CoreGui") end)
	if ok and core then
		local canAttach = pcall(function()
			local probe = Instance.new("Folder")
			probe.Parent = core
			probe:Destroy()
		end)
		if canAttach then return core end
	end
	return player:WaitForChild("PlayerGui")
end

local function StateBadge(state: BootStepState): (string, Color3)
	if state == "DONE" then
		return "[OK]", Color3.fromRGB(52, 211, 153)
	elseif state == "RUNNING" then
		return "[..]", Color3.fromRGB(251, 191, 36)
	elseif state == "WARN" then
		return "[!]", Color3.fromRGB(248, 113, 113)
	end
	return "[  ]", Color3.fromRGB(148, 163, 184)
end

local BootScreen = {}
BootScreen.__index = BootScreen

function BootScreen.new(player: Player, accentColor: Color3, stepDefs: {{id: string, label: string}})
	local gui = Instance.new("ScreenGui")
	gui.Name = "RoseXHub_BootScreen"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 999
	gui.IgnoreGuiInset = true
	gui.Parent = ResolveGuiParent(player)

	local backdrop = Instance.new("Frame")
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(7, 10, 16)
	backdrop.BackgroundTransparency = 0.25
	backdrop.BorderSizePixel = 0
	backdrop.Parent = gui

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(440, 290)
	panel.BackgroundColor3 = Color3.fromRGB(15, 20, 28)
	panel.BorderSizePixel = 0
	panel.Parent = backdrop

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = panel

	local stroke = Instance.new("UIStroke")
	stroke.Color = accentColor
	stroke.Thickness = 1.5
	stroke.Transparency = 0.2
	stroke.Parent = panel

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -24, 0, 26)
	title.Position = UDim2.fromOffset(12, 12)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 16
	title.TextColor3 = accentColor
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "ROSEXHUB v11  •  ĐANG CHUẨN BỊ KHỞI ĐỘNG"
	title.Parent = panel

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, -24, 0, 20)
	statusLabel.Position = UDim2.fromOffset(12, 38)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.GothamMedium
	statusLabel.TextSize = 12
	statusLabel.TextColor3 = Color3.fromRGB(203, 213, 225)
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Text = "0% • Đang kiểm tra môi trường..."
	statusLabel.Parent = panel

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.new(1, -24, 0, 8)
	barBg.Position = UDim2.fromOffset(12, 64)
	barBg.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	barBg.BorderSizePixel = 0
	barBg.Parent = panel

	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(1, 0)
	barCorner.Parent = barBg

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.BackgroundColor3 = accentColor
	barFill.BorderSizePixel = 0
	barFill.Parent = barBg

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = barFill

	local listFrame = Instance.new("Frame")
	listFrame.Size = UDim2.new(1, -24, 1, -92)
	listFrame.Position = UDim2.fromOffset(12, 82)
	listFrame.BackgroundTransparency = 1
	listFrame.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = listFrame

	local steps: {[string]: BootStepItem} = {}
	local order: {BootStepItem} = {}

	for _, def in ipairs(stepDefs) do
		local row = Instance.new("TextLabel")
		row.Size = UDim2.new(1, 0, 0, 22)
		row.BackgroundTransparency = 1
		row.Font = Enum.Font.Code
		row.TextSize = 11
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextTruncate = Enum.TextTruncate.AtEnd
		row.TextColor3 = Color3.fromRGB(148, 163, 184)
		row.Text = string.format("[  ] %-30s chờ...", def.label)
		row.Parent = listFrame

		local item: BootStepItem = {
			id = def.id,
			label = def.label,
			state = "PENDING",
			detail = "chờ...",
			row = row,
		}
		steps[def.id] = item
		table.insert(order, item)
	end

	return setmetatable({
		Gui = gui,
		Backdrop = backdrop,
		StatusLabel = statusLabel,
		BarFill = barFill,
		Steps = steps,
		Order = order,
	}, BootScreen)
end

function BootScreen:RefreshProgress()
	local total = math.max(#self.Order, 1)
	local completed = 0
	for _, item in ipairs(self.Order) do
		if item.state == "DONE" or item.state == "WARN" then
			completed += 1
		elseif item.state == "RUNNING" then
			completed += 0.4
		end
	end
	local pct = math.clamp(completed / total, 0, 1)
	self.BarFill.Size = UDim2.fromScale(pct, 1)
	self.StatusLabel.Text = string.format("%d%% • Đang đồng bộ các thành phần", math.round(pct * 100))
end

function BootScreen:SetStep(id: string, state: BootStepState, detail: string)
	local item = self.Steps[id]
	if not item then return end
	item.state = state
	item.detail = detail
	local badge, color = StateBadge(state)
	if item.row then
		item.row.TextColor3 = color
		item.row.Text = string.format("%s %s: %s", badge, item.label, detail)
	end
	self:RefreshProgress()
end

function BootScreen:FinishAndClose(delaySec: number?)
	local waitTime = delaySec or 0.65
	self.StatusLabel.Text = "100% • Sẵn sàng, đang mở RoseXHub v11..."
	self.BarFill.Size = UDim2.fromScale(1, 1)
	task.delay(waitTime, function()
		if not self.Gui or not self.Gui.Parent then return end
		local ok = pcall(function()
			local t = TweenService:Create(
				self.Backdrop,
				TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ BackgroundTransparency = 1 }
			)
			t:Play()
			t.Completed:Wait()
		end)
		if not ok then task.wait(0.35) end
		pcall(function() self.Gui:Destroy() end)
	end)
end

function BootScreen:Destroy()
	if self.Gui then
		pcall(function() self.Gui:Destroy() end)
	end
end

local Boot = BootScreen.new(LocalPlayer, AccentPalette[Config.AccentPreset] or AccentPalette.Rose, {
	{ id = "cleanup", label = "Dọn phiên cũ" },
	{ id = "ac",      label = "Anti-Cheat Engine" },
	{ id = "tracker", label = "Tracker trái & nhân vật" },
	{ id = "hud",     label = "Live HUD Overlay" },
	{ id = "ui",      label = "Tải UI ASIAEDITION" },
	{ id = "loops",   label = "Vòng lặp & Tính năng" },
})
Boot:SetStep("cleanup", "DONE", "Đã gỡ bản cũ")

-- [4] TRẠNG THÁI, BIẾN TOÀN CỤC & LOOP MANAGER
local Stats = {
	StartedAt = os.clock(),
	DefeatedCount = 0,
	FruitsCollected = 0,
	CurrentTargetName = "None",
	ActiveTask = "IDLE", -- "FRUIT_PICKUP" | "FARM_LEVEL" | "IDLE"
	LastAction = "Idle",
	FPS = 60,
}

local Connections: {RBXScriptConnection} = {}
local CharacterParts: {BasePart} = {}
local RemoteCache: {[string]: RemoteEvent?} = {}
local TrackedEnemies: {[Model]: number} = {}
local SpawnedFruits: {[Instance]: boolean} = {}
local IgnoredFruits: {[Instance]: number} = {}
local CurrentFruitTarget: Instance? = nil
local FruitAttemptStart = 0

local LastAttackTime = 0
local LastBusoTime = 0
local LastKenTime = 0
local LastSkillTime = 0
local SkillIndex = 1
local RejoinTriggered = false
local CachedAnchor: BodyVelocity? = nil
local ActiveTween: Tween? = nil

local LoopIds: {[string]: number} = {
	AutoFarm = 0,
	FruitPriority = 0,
	Progression = 0,
	HUD = 0,
}

local UIState: {
	Window: any,
	HUDGui: ScreenGui?,
	HUDStroke: UIStroke?,
	HUDTitle: TextLabel?,
	HUDMetrics: TextLabel?,
	HUDVisible: boolean,
} = {
	Window = nil,
	HUDGui = nil,
	HUDStroke = nil,
	HUDTitle = nil,
	HUDMetrics = nil,
	HUDVisible = true,
}

local function Track(conn: RBXScriptConnection?): RBXScriptConnection?
	if conn then table.insert(Connections, conn) end
	return conn
end

local function StopLoop(key: string)
	LoopIds[key] = (LoopIds[key] or 0) + 1
end

local function StartLoop(key: string, interval: number, callback: () -> ())
	StopLoop(key)
	local id = LoopIds[key]
	task.spawn(function()
		while LoopIds[key] == id do
			local ok, err = pcall(callback)
			if not ok then
				warn("[RoseXHub Loop Error (" .. key .. ")]: " .. tostring(err))
			end
			task.wait(interval)
		end
	end)
end

-- [5] ANTI-CHEAT ENGINE MODULE
export type EngineState = "ARMED" | "THROTTLED" | "TRIPPED" | "DISABLED"

local AntiCheatEngine = {}
AntiCheatEngine.__index = AntiCheatEngine

local DefaultBlacklist: {[string]: boolean} = {
	TeleportDetect = true,
	CHECKER_1 = true,
	CHECKER = true,
	GUI_CHECK = true,
	KICKREMOTE = true,
	BANREMOTE = true,
	AC_REPORT = true,
	AntiCheat = true,
}

function AntiCheatEngine.new(onMitigate: ((reason: string, severity: "THROTTLE" | "PAUSE" | "UNLOAD") -> ())?)
	return setmetatable({
		Enabled = Config.ACEnabled,
		StrictRemoteBlock = true,
		WatchMovementTamper = true,
		WatchTeleportSpike = true,
		WatchHookIntegrity = Config.ACWatchHookIntegrity,
		AutoMitigate = Config.ACAutoMitigate,
		RiskDecayPerSec = 4.0,
		TripThreshold = 80,
		MaxTeleportJump = 350,
		MaxBlockRatePerSec = 15,
		Blacklist = table.clone(DefaultBlacklist),
		State = "ARMED" :: EngineState,
		RiskScore = 0,
		BlockedCalls = 0,
		RubberbandCount = 0,
		TamperFlags = 0,
		LastReason = "None",
		LastUpdate = os.clock(),
		LastBlockWindow = os.clock(),
		BlocksInWindow = 0,
		LastRootPos = nil :: Vector3?,
		HookedMetatable = nil :: {[any]: any}?,
		OriginalNamecall = nil :: ((...any) -> ...any)?,
		WrappedNamecall = nil :: ((...any) -> ...any)?,
		Connections = {} :: {RBXScriptConnection},
		OnMitigate = onMitigate,
	}, AntiCheatEngine)
end

function AntiCheatEngine:_IsBlacklistedName(name: any): boolean
	if typeof(name) ~= "string" then return false end
	if self.Blacklist[name] then return true end
	local lower = string.lower(name)
	return string.find(lower, "anticheat", 1, true) ~= nil
		or string.find(lower, "teleportdetect", 1, true) ~= nil
		or string.find(lower, "banremote", 1, true) ~= nil
		or string.find(lower, "kickremote", 1, true) ~= nil
end

function AntiCheatEngine:AddRisk(points: number, reason: string)
	if not self.Enabled or self.State == "DISABLED" then return end
	self.RiskScore = math.clamp(self.RiskScore + points, 0, 100)
	self.LastReason = reason
	if self.RiskScore >= self.TripThreshold then
		self.State = "TRIPPED"
		if self.AutoMitigate and self.OnMitigate then self.OnMitigate(reason, "PAUSE") end
	elseif self.RiskScore >= self.TripThreshold * 0.6 then
		self.State = "THROTTLED"
		if self.AutoMitigate and self.OnMitigate then self.OnMitigate(reason, "THROTTLE") end
	end
end

function AntiCheatEngine:RecordBlockedRemote(remoteName: string)
	self.BlockedCalls += 1
	local now = os.clock()
	if now - self.LastBlockWindow >= 1 then
		self.LastBlockWindow = now
		self.BlocksInWindow = 1
	else
		self.BlocksInWindow += 1
	end
	if self.BlocksInWindow > self.MaxBlockRatePerSec then
		self:AddRisk(12, "Spam remote bị chặn: " .. remoteName)
	else
		self:AddRisk(4, "Chặn remote: " .. remoteName)
	end
end

function AntiCheatEngine:InstallNamecallGuard(): boolean
	if not self.Enabled or not self.StrictRemoteBlock then return false end
	local ok, err = pcall(function()
		assert(typeof(getrawmetatable) == "function", "getrawmetatable không khả dụng")
		local grm = getrawmetatable(game)
		local old = grm.__namecall
		assert(typeof(old) == "function", "__namecall không hợp lệ")
		if typeof(setreadonly) == "function" then setreadonly(grm, false) end
		local engine = self
		local wrapper = function(selfObj: Instance, ...: any): any
			if engine.Enabled and engine.State ~= "DISABLED" then
				local method = (typeof(getnamecallmethod) == "function" and getnamecallmethod()) or ""
				if method == "FireServer" or method == "InvokeServer" then
					local firstArg = select(1, ...)
					if engine:_IsBlacklistedName(firstArg) then
						engine:RecordBlockedRemote(tostring(firstArg))
						return nil
					end
					if engine:_IsBlacklistedName(selfObj.Name) then
						engine:RecordBlockedRemote(selfObj.Name)
						return nil
					end
				end
			end
			return old(selfObj, ...)
		end
		local closure = (typeof(newcclosure) == "function" and newcclosure(wrapper)) or wrapper
		grm.__namecall = closure
		self.HookedMetatable = grm
		self.OriginalNamecall = old
		self.WrappedNamecall = closure
		if typeof(setreadonly) == "function" then setreadonly(grm, true) end
	end)
	if not ok then
		warn("[RoseXHub AntiCheatEngine Warning]: " .. tostring(err))
		return false
	end
	return true
end

function AntiCheatEngine:VerifyHookIntegrity()
	if not self.Enabled or not self.WatchHookIntegrity then return end
	if not self.HookedMetatable or not self.WrappedNamecall then return end
	pcall(function()
		if self.HookedMetatable.__namecall ~= self.WrappedNamecall then
			self.TamperFlags += 1
			self:AddRisk(25, "__namecall bị ghi đè ngoài engine")
			self:InstallNamecallGuard()
		end
	end)
end

function AntiCheatEngine:Start(isAutomationActive: () -> boolean)
	self.State = "ARMED"
	self:InstallNamecallGuard()
	table.insert(self.Connections, RunService.Heartbeat:Connect(function(dt: number)
		if not self.Enabled or self.State == "DISABLED" then return end
		if self.RiskScore > 0 then
			self.RiskScore = math.max(0, self.RiskScore - self.RiskDecayPerSec * dt)
			if self.RiskScore < self.TripThreshold * 0.6 and self.State ~= "ARMED" then
				self.State = "ARMED"
			end
		end
		local now = os.clock()
		if now - self.LastUpdate >= 1.5 then
			self.LastUpdate = now
			self:VerifyHookIntegrity()
		end
		local char = LocalPlayer.Character
		local root = char and (char:FindFirstChild("HumanoidRootPart") :: BasePart?)
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 then
			local pos = root.Position
			if self.LastRootPos and self.WatchTeleportSpike then
				local jump = (pos - self.LastRootPos).Magnitude
				if jump > self.MaxTeleportJump and not isAutomationActive() then
					self.RubberbandCount += 1
					self:AddRisk(18, string.format("Nhảy vị trí bất thường (%.0f studs)", jump))
				end
			end
			self.LastRootPos = pos
			if self.WatchMovementTamper and not Config.CustomMovement then
				if hum.WalkSpeed > 250 or hum.JumpPower > 350 then
					self.TamperFlags += 1
					self:AddRisk(15, "Chỉ số di chuyển vượt ngưỡng")
				end
			end
		else
			self.LastRootPos = nil
		end
	end))
end

function AntiCheatEngine:GetReport(): string
	return string.format(
		"AC:%s | Risk:%.0f/100 | Blocked:%d | RB:%d | Tamper:%d | Last:%s",
		self.State, self.RiskScore, self.BlockedCalls, self.RubberbandCount, self.TamperFlags, self.LastReason
	)
end

function AntiCheatEngine:Destroy()
	self.State = "DISABLED"
	for _, conn in ipairs(self.Connections) do
		pcall(function() conn:Disconnect() end)
	end
	table.clear(self.Connections)
	if self.HookedMetatable and self.OriginalNamecall then
		pcall(function()
			if typeof(setreadonly) == "function" then setreadonly(self.HookedMetatable, false) end
			self.HookedMetatable.__namecall = self.OriginalNamecall
			if typeof(setreadonly) == "function" then setreadonly(self.HookedMetatable, true) end
		end)
	end
	self.HookedMetatable = nil
	self.OriginalNamecall = nil
	self.WrappedNamecall = nil
end

-- [6] CACHE ANCHOR, TRAVEL TWEEN, NHÂN VẬT & CLEANUP
local function StopTravelTween()
	if ActiveTween then
		pcall(function() ActiveTween:Cancel() end)
		ActiveTween = nil
	end
end

local function SetAnchorEnabled(root: BasePart?, enabled: boolean)
	if not root or not enabled then
		if CachedAnchor then CachedAnchor.Parent = nil end
		return
	end
	local anchor = CachedAnchor
	if not anchor or not anchor.Parent then
		anchor = Instance.new("BodyVelocity")
		anchor.Name = "RoseXHub_Anchor"
		anchor.MaxForce = Vector3.new(1e5, 1e5, 1e5)
		anchor.Velocity = Vector3.zero
		CachedAnchor = anchor
	end
	anchor.Velocity = Vector3.zero
	if anchor.Parent ~= root then
		anchor.Parent = root
	end
end

local function RebuildCharacterParts(char: Model?)
	table.clear(CharacterParts)
	if not char then return end
	for _, desc in ipairs(char:GetDescendants()) do
		if desc:IsA("BasePart") then table.insert(CharacterParts, desc) end
	end
end

local AC: any = nil

local function DestroyHUD()
	if UIState.HUDGui then pcall(function() UIState.HUDGui:Destroy() end) end
	UIState.HUDGui = nil
	UIState.HUDStroke = nil
	UIState.HUDTitle = nil
	UIState.HUDMetrics = nil
end

local function DestroyWindow()
	local win = UIState.Window
	if win then
		for _, methodName in ipairs({ "Destroy", "Unload", "Close" }) do
			local fn = win[methodName]
			if typeof(fn) == "function" then
				pcall(fn, win)
				break
			end
		end
	end
	UIState.Window = nil
end

local function Cleanup()
	Config.AutoFarm = false
	Config.AutoFruitPickup = false
	Config.AutoMastery = false
	Config.AutoStats = false
	Config.AutoRandomFruit = false
	Config.AutoStoreFruit = false
	Config.NoClip = false
	Config.ShowHUD = false
	Config.CustomMovement = false
	Stats.ActiveTask = "IDLE"
	Stats.CurrentTargetName = "None"
	Stats.LastAction = "Unloaded"

	StopTravelTween()
	for key in pairs(LoopIds) do StopLoop(key) end
	for _, conn in ipairs(Connections) do pcall(function() conn:Disconnect() end) end
	table.clear(Connections)
	table.clear(CharacterParts)
	table.clear(RemoteCache)
	table.clear(TrackedEnemies)
	table.clear(SpawnedFruits)
	table.clear(IgnoredFruits)

	if CachedAnchor then
		pcall(function() CachedAnchor:Destroy() end)
		CachedAnchor = nil
	end
	Boot:Destroy()
	DestroyHUD()
	DestroyWindow()
	if AC then AC:Destroy(); AC = nil end
	if genv.RoseXHub_Cleanup then genv.RoseXHub_Cleanup = nil end
end
genv.RoseXHub_Cleanup = Cleanup

-- [7] LIVE HUD OVERLAY
local function ApplyAccentToHUD()
	local color = AccentPalette[Config.AccentPreset] or AccentPalette.Rose
	if UIState.HUDStroke then UIState.HUDStroke.Color = color end
	if UIState.HUDTitle then UIState.HUDTitle.TextColor3 = color end
end

local function CreateLiveHUD()
	DestroyHUD()
	local gui = Instance.new("ScreenGui")
	gui.Name = "RoseXHub_LiveHUD"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = ResolveGuiParent(LocalPlayer)

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.fromOffset(360, 42)
	card.Position = UDim2.new(0, 16, 0.78, 0)
	card.BackgroundColor3 = Color3.fromRGB(15, 20, 28)
	card.BackgroundTransparency = 0.16
	card.BorderSizePixel = 0
	card.Active = true
	card.Draggable = true
	card.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.4
	stroke.Transparency = 0.25
	stroke.Parent = card

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -14, 0, 18)
	title.Position = UDim2.fromOffset(7, 3)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 12
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "ROSEXHUB v11  •  READY"
	title.Parent = card

	local metrics = Instance.new("TextLabel")
	metrics.Size = UDim2.new(1, -14, 0, 32)
	metrics.Position = UDim2.fromOffset(7, 20)
	metrics.BackgroundTransparency = 1
	metrics.Font = Enum.Font.GothamMedium
	metrics.TextSize = 10
	metrics.TextWrapped = true
	metrics.TextColor3 = Color3.fromRGB(226, 232, 240)
	metrics.TextXAlignment = Enum.TextXAlignment.Left
	metrics.TextYAlignment = Enum.TextYAlignment.Top
	metrics.Text = "Initializing..."
	metrics.Parent = card

	UIState.HUDGui = gui
	UIState.HUDStroke = stroke
	UIState.HUDTitle = title
	UIState.HUDMetrics = metrics
	ApplyAccentToHUD()
end

Boot:SetStep("hud", "RUNNING", "Đang dựng Live HUD...")
CreateLiveHUD()
Boot:SetStep("hud", "DONE", "Đã gắn HUD")

local function FormatSessionStats(): string
	local elapsed = math.floor(os.clock() - Stats.StartedAt)
	local mins = math.floor(elapsed / 60)
	local secs = elapsed % 60
	local acState = AC and AC.State or "OFF"
	if Config.CompactHUD then
		return string.format(
			"%02d:%02d | %s | K:%d F:%d | AC:%s | FPS:%d",
			mins, secs, Stats.ActiveTask, Stats.DefeatedCount, Stats.FruitsCollected, acState, Stats.FPS
		)
	end
	return string.format(
		"Time: %02dm%02ds | Kills: %d | Fruits: %d | FPS: %d\nTask: %s -> %s | AC: %s",
		mins, secs, Stats.DefeatedCount, Stats.FruitsCollected, Stats.FPS,
		Stats.ActiveTask, Stats.CurrentTargetName, acState
	)
end

StartLoop("HUD", Config.HUDInterval, function()
	local gui = UIState.HUDGui
	if not gui then return end
	gui.Enabled = Config.ShowHUD
	if not Config.ShowHUD then return end
	local card = gui:FindFirstChild("Card") :: Frame?
	if card then
		card.Size = Config.CompactHUD and UDim2.fromOffset(365, 40) or UDim2.fromOffset(350, 58)
	end
	if UIState.HUDMetrics then UIState.HUDMetrics.Text = FormatSessionStats() end
end)

-- [8] UI ADAPTER (ASIAEDITION COMPATIBLE)
Boot:SetStep("ui", "RUNNING", "Đang tải ASIAEDITION...")
local okLib, Library = pcall(function()
	local src = game:HttpGet("https://hidex-script-gaurd.ai.studio/raw/WBUfu66KdBOQPdAv-aBY")
	local loader = loadstring(src)
	assert(typeof(loader) == "function", "Chunk UI không hợp lệ")
	return loader()
end)

local window: any = nil
if okLib and Library and typeof(Library.CreateWindow) == "function" then
	local okWin, win = pcall(function()
		return Library:CreateWindow({
			name = "RoseXHub",
			subtitle = "Blox Fruit Hub • v11 Complete",
			logo = nil,
			sidebarLayout = true,
		})
	end)
	if okWin then
		window = win
		UIState.Window = win
	end
end
Boot:SetStep("ui", window and "DONE" or "WARN", window and "Đã tải" or "Dùng HUD dự phòng")

local function Notify(title: string, content: string)
	if window and typeof(window.Notify) == "function" then
		pcall(window.Notify, window, { title = title, content = content })
	end
	if UIState.HUDTitle then
		UIState.HUDTitle.Text = "ROSEXHUB v11  •  " .. title
	end
end

-- Khởi động Anti-Cheat Engine
Boot:SetStep("ac", "RUNNING", "Đang gắn __namecall guard...")
AC = AntiCheatEngine.new(function(reason: string, severity: "THROTTLE" | "PAUSE" | "UNLOAD")
	if severity == "THROTTLE" then
		Config.AttackInterval = math.max(Config.AttackInterval, 0.25)
		Config.BringMobs = false
		Notify("AC THROTTLE", reason)
	elseif severity == "PAUSE" then
		Config.AutoFarm = false
		StopTravelTween()
		SetAnchorEnabled(nil, false)
		Stats.LastAction = "AC Paused"
		Notify("AC PAUSE", reason)
	elseif severity == "UNLOAD" then
		Cleanup()
	end
end)
AC:Start(function()
	return Stats.ActiveTask ~= "IDLE" or ActiveTween ~= nil
end)
Boot:SetStep("ac", "DONE", AC and AC.State or "OFF")

local function SetWindowVisible(visible: boolean)
	UIState.HUDVisible = visible
	local win = UIState.Window
	if not win then return end
	for _, fnName in ipairs({ "SetVisible", "Toggle", "SetOpen" }) do
		if typeof(win[fnName]) == "function" then
			pcall(win[fnName], win, visible)
			return
		end
	end
end

local function CreateTabCompat(name: string): any
	if not window or typeof(window.CreateTab) ~= "function" then return nil end
	local ok, t = pcall(function() return window:CreateTab({ name = name }) end)
	if ok and t then return t end
	local ok2, t2 = pcall(function() return window:CreateTab(name) end)
	return ok2 and t2 or nil
end

local function CallFirstMethod(obj: any, names: {string}, ...: any): boolean
	if not obj then return false end
	for _, fnName in ipairs(names) do
		local fn = obj[fnName]
		if typeof(fn) == "function" then
			if pcall(fn, obj, ...) then return true end
		end
	end
	return false
end

local function SafeAddToggle(t: any, title: string, defaultVal: boolean, cb: (boolean) -> ())
	CallFirstMethod(t, { "CreateToggle", "AddToggle" }, {
		name = title, default = defaultVal, value = defaultVal, callback = cb,
	})
end

local function SafeAddButton(t: any, title: string, cb: () -> ())
	CallFirstMethod(t, { "CreateButton", "AddButton" }, {
		name = title, callback = cb,
	})
end

local function SafeAddDropdown(t: any, title: string, options: {string}, cb: (string) -> ())
	CallFirstMethod(t, { "CreateDropdown", "AddDropdown" }, {
		name = title, options = options, default = options[1], callback = cb,
	})
end

local function SafeAddInput(t: any, title: string, placeholder: string, cb: (string) -> ())
	CallFirstMethod(t, { "CreateInput", "AddInput", "CreateTextbox" }, {
		name = title, placeholder = placeholder, callback = cb,
	})
end

local function SafeAddSlider(t: any, title: string, minVal: number, maxVal: number, defaultVal: number, cb: (number) -> ())
	local ok = CallFirstMethod(t, { "CreateSlider", "AddSlider" }, {
		name = title, min = minVal, max = maxVal, default = defaultVal, value = defaultVal, callback = cb,
	})
	if not ok then
		SafeAddInput(t, title .. string.format(" (%g-%g)", minVal, maxVal), tostring(defaultVal), function(raw: string)
			local num = tonumber(raw)
			if num then cb(math.clamp(num, minVal, maxVal)) end
		end)
	end
end

-- [9] LIFECYCLE, FRUIT TRACKER, MOVEMENT, FPS & HOTKEYS
Boot:SetStep("tracker", "RUNNING", "Đang gắn tracker trái & nhân vật...")

local function IsFruitCandidate(inst: Instance): boolean
	if not (inst:IsA("Tool") or inst:IsA("Model")) then return false end
	return string.find(string.lower(inst.Name), "fruit", 1, true) ~= nil
end

local function IsOwnedByCharacter(inst: Instance): boolean
	local cur: Instance? = inst.Parent
	while cur and cur ~= workspace do
		if cur:IsA("Model") and cur:FindFirstChildOfClass("Humanoid") then return true end
		cur = cur.Parent
	end
	return false
end

for _, child in ipairs(workspace:GetChildren()) do
	if IsFruitCandidate(child) and not IsOwnedByCharacter(child) then
		SpawnedFruits[child] = true
	end
end

Track(workspace.ChildAdded:Connect(function(child)
	if IsFruitCandidate(child) and not IsOwnedByCharacter(child) then
		SpawnedFruits[child] = true
	end
end))

Track(workspace.ChildRemoved:Connect(function(child)
	SpawnedFruits[child] = nil
	if CurrentFruitTarget == child then CurrentFruitTarget = nil end
end))

local function ApplyMovementOverrides(hum: Humanoid?)
	if not hum or not Config.CustomMovement then return end
	pcall(function()
		hum.WalkSpeed = Config.WalkSpeed
		if hum.UseJumpPower then
			hum.JumpPower = Config.JumpPower
		else
			hum.JumpHeight = math.clamp(Config.JumpPower * 0.14, 7, 60)
		end
	end)
end

local function TriggerRejoin()
	if RejoinTriggered then return end
	RejoinTriggered = true
	pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
	end)
end

Track(GuiService.ErrorMessageChanged:Connect(function()
	if Config.AutoRejoinError then task.delay(2, TriggerRejoin) end
end))

if LocalPlayer.Character then RebuildCharacterParts(LocalPlayer.Character) end

Track(LocalPlayer.CharacterAdded:Connect(function(char)
	StopTravelTween()
	SetAnchorEnabled(nil, false)
	RebuildCharacterParts(char)
	Track(char.DescendantAdded:Connect(function(desc)
		if desc:IsA("BasePart") then table.insert(CharacterParts, desc) end
	end))
	local hum = char:WaitForChild("Humanoid", 5) :: Humanoid?
	ApplyMovementOverrides(hum)
end))

Track(LocalPlayer.Idled:Connect(function()
	if not Config.AntiAFK then return end
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.zero)
	end)
end))

Track(UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == Config.PanicKey then
		Config.AutoFarm = false
		StopTravelTween()
		Stats.ActiveTask = "IDLE"
		Stats.CurrentTargetName = "Paused"
		Stats.LastAction = "Panic Stop"
		SetAnchorEnabled(nil, false)
		Notify("PANIC", "Đã tạm dừng Auto Farm (RightShift)")
	elseif input.KeyCode == Config.ToggleUIKey then
		SetWindowVisible(not UIState.HUDVisible)
	end
end))

local FpsAcc, FpsCnt = 0, 0
Track(RunService.RenderStepped:Connect(function(dt: number)
	FpsAcc += dt
	FpsCnt += 1
	if FpsAcc >= 0.75 then
		Stats.FPS = math.clamp(math.round(FpsCnt / FpsAcc), 1, 999)
		FpsAcc, FpsCnt = 0, 0
	end
end))

Track(RunService.Stepped:Connect(function()
	if Config.NoClip and (Stats.ActiveTask ~= "IDLE" or ActiveTween ~= nil) then
		for i = #CharacterParts, 1, -1 do
			local part = CharacterParts[i]
			if not part.Parent then
				table.remove(CharacterParts, i)
			elseif part.CanCollide then
				part.CanCollide = false
			end
		end
	end
	if Config.CustomMovement then
		local char = LocalPlayer.Character
		ApplyMovementOverrides(char and char:FindFirstChildOfClass("Humanoid"))
	end
end))

Boot:SetStep("tracker", "DONE", "Sẵn sàng")

-- [10] CORE GAMEPLAY HELPERS
local function GetCharacter(): (Model?, Humanoid?, BasePart?)
	local char = LocalPlayer.Character
	if not char then return nil, nil, nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum and root and hum.Health > 0 then return char, hum, root end
	return nil, nil, nil
end

local function GetEnemyRoot(enemy: Model): BasePart?
	local hrp = enemy:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then return hrp end
	return enemy.PrimaryPart
end

local function MatchesMobFilter(enemyName: string): boolean
	local filter = string.lower(string.match(Config.TargetMobName, "^%s*(.-)%s*$") or "")
	if filter == "" then return true end
	return string.find(string.lower(enemyName), filter, 1, true) ~= nil
end

local function MatchesWeaponFilter(tool: Tool): boolean
	if Config.WeaponFilter == "All" then
		return tool.ToolTip == "Melee" or tool.ToolTip == "Sword"
	end
	return tool.ToolTip == Config.WeaponFilter
end

local function GetRemote(remoteName: string): RemoteEvent?
	local cached = RemoteCache[remoteName]
	if cached and cached.Parent then return cached end
	local found = ReplicatedStorage:FindFirstChild(remoteName, true)
	if found and found:IsA("RemoteEvent") then
		RemoteCache[remoteName] = found
		return found
	end
	RemoteCache[remoteName] = nil
	return nil
end

local function FireRemote(name: string, a: any?, b: any?)
	local r = GetRemote(name)
	if not r then return end
	local ok = pcall(function()
		if b ~= nil then r:FireServer(a, b)
		elseif a ~= nil then r:FireServer(a)
		else r:FireServer() end
	end)
	if not ok then RemoteCache[name] = nil end
end

local function TravelToPosition(targetPos: Vector3)
	local _, _, root = GetCharacter()
	if not root then return end
	StopTravelTween()
	local targetCFrame = CFrame.new(targetPos + Vector3.new(0, 5, 0))
	local dist = (root.Position - targetPos).Magnitude
	if not Config.UseTweenTravel or dist <= 40 then
		root.CFrame = targetCFrame
		Notify("TRAVEL", "Đã dịch chuyển tới vị trí đích.")
		return
	end
	SetAnchorEnabled(root, true)
	local duration = math.clamp(dist / math.max(Config.TweenSpeed, 50), 0.2, 60)
	local tween = TweenService:Create(
		root,
		TweenInfo.new(duration, Enum.EasingStyle.Linear),
		{ CFrame = targetCFrame }
	)
	ActiveTween = tween
	tween.Completed:Connect(function()
		if ActiveTween == tween then
			ActiveTween = nil
			SetAnchorEnabled(root, false)
		end
	end)
	tween:Play()
	Notify("TRAVEL", string.format("Đang bay %.0f studs (%.1fs)...", dist, duration))
end

local function EquipByToolTip(char: Model, hum: Humanoid, toolTip: string): Tool?
	local current = char:FindFirstChildOfClass("Tool")
	if current and current.ToolTip == toolTip then return current end
	local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
	if not bp then return nil end
	for _, item in ipairs(bp:GetChildren()) do
		if item:IsA("Tool") and item.ToolTip == toolTip then
			hum:EquipTool(item)
			return item
		end
	end
	return nil
end

local function StoreHeldFruits()
	local char = LocalPlayer.Character
	local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
	local containers: {Instance} = {}
	if char then table.insert(containers, char) end
	if bp then table.insert(containers, bp) end
	for _, container in ipairs(containers) do
		for _, item in ipairs(container:GetChildren()) do
			if item:IsA("Tool") and string.find(string.lower(item.Name), "fruit", 1, true) then
				FireRemote("CommF_", "StoreFruit", item.Name)
			end
		end
	end
end

local function GetFruitPart(inst: Instance): BasePart?
	if inst:IsA("Tool") then
		local h = inst:FindFirstChild("Handle")
		return (h and h:IsA("BasePart")) and h or inst:FindFirstChildWhichIsA("BasePart", true)
	elseif inst:IsA("Model") then
		local h = inst:FindFirstChild("Handle", true)
		return (h and h:IsA("BasePart")) and h or inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function FindNearestFruit(root: BasePart): (Instance?, BasePart?)
	local now = os.clock()
	local best: Instance? = nil
	local bestPart: BasePart? = nil
	local bestDist = Config.FruitMaxDistance
	for fruit in pairs(SpawnedFruits) do
		if not fruit.Parent or IsOwnedByCharacter(fruit) then
			SpawnedFruits[fruit] = nil
		else
			local ignoreUntil = IgnoredFruits[fruit]
			if not ignoreUntil or now >= ignoreUntil then
				IgnoredFruits[fruit] = nil
				local part = GetFruitPart(fruit)
				if part then
					local d = (root.Position - part.Position).Magnitude
					if d < bestDist then
						bestDist = d
						best = fruit
						bestPart = part
					end
				end
			end
		end
	end
	return best, bestPart
end

local function UpdateKillTracker(enemiesFolder: Instance)
	for enemy, prevHealth in pairs(TrackedEnemies) do
		if enemy.Parent ~= enemiesFolder then
			if prevHealth > 0 then Stats.DefeatedCount += 1 end
			TrackedEnemies[enemy] = nil
		end
	end
end

local function GetNearestEnemy(root: BasePart): (Model?, BasePart?)
	local folder = workspace:FindFirstChild("Enemies")
	if not folder then return nil, nil end
	UpdateKillTracker(folder)
	local best: Model? = nil
	local bestRoot: BasePart? = nil
	local bestScore = math.huge
	for _, obj in ipairs(folder:GetChildren()) do
		if obj:IsA("Model") and MatchesMobFilter(obj.Name) then
			local hum = obj:FindFirstChildOfClass("Humanoid")
			local hrp = GetEnemyRoot(obj)
			if hum and hrp and hum.Health > 0 then
				TrackedEnemies[obj] = hum.Health
				local dist = (root.Position - hrp.Position).Magnitude
				local score = if Config.TargetMode == "LowHP" then (hum.Health + dist * 4) else dist
				if score < bestScore then
					bestScore = score
					best = obj
					bestRoot = hrp
				end
			end
		end
	end
	return best, bestRoot
end

local function GetEnabledSkillKeys(): {Enum.KeyCode}
	local keys: {Enum.KeyCode} = {}
	if Config.SkillZ then table.insert(keys, Enum.KeyCode.Z) end
	if Config.SkillX then table.insert(keys, Enum.KeyCode.X) end
	if Config.SkillC then table.insert(keys, Enum.KeyCode.C) end
	if Config.SkillV then table.insert(keys, Enum.KeyCode.V) end
	return keys
end

local function HandleAutoMastery(target: Model, targetRoot: BasePart)
	if not Config.AutoMastery then return end
	local char, hum = GetCharacter()
	local mHum = target:FindFirstChildOfClass("Humanoid")
	if not char or not hum or not mHum or mHum.MaxHealth <= 0 then return end
	local hpPct = (mHum.Health / mHum.MaxHealth) * 100
	if hpPct <= Config.MasterySwitchHealthPct then
		local masteryTool = EquipByToolTip(char, hum, Config.MasteryType)
		if masteryTool then
			Stats.LastAction = "Mastery: " .. Config.MasteryType
			local keys = GetEnabledSkillKeys()
			for _, key in ipairs(keys) do
				pcall(function()
					VirtualInputManager:SendKeyEvent(true, key, false, game)
					task.delay(0.05, function()
						pcall(VirtualInputManager.SendKeyEvent, VirtualInputManager, false, key, false, game)
					end)
				end)
			end
			FireRemote("RegisterAttack")
			FireRemote("RegisterHit", targetRoot, { { target, targetRoot } })
		end
	end
end

local function AttackEnemy(target: Model, targetRoot: BasePart)
	local now = os.clock()
	local interval = Config.FastAttack and Config.AttackInterval or 0.35
	if now - LastAttackTime < interval then return end
	local char, hum = GetCharacter()
	if not char or not hum then return end

	if Config.AutoEquip then
		local tool = char:FindFirstChildOfClass("Tool")
		if not (tool and MatchesWeaponFilter(tool)) then
			local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
			if bp then
				for _, item in ipairs(bp:GetChildren()) do
					if item:IsA("Tool") and MatchesWeaponFilter(item) then
						hum:EquipTool(item)
						break
					end
				end
			end
		end
	end

	if Config.AutoBuso and now - LastBusoTime >= 8 then
		LastBusoTime = now
		FireRemote("CommF_", "Buso")
	end
	if Config.AutoKen and now - LastKenTime >= 10 then
		LastKenTime = now
		FireRemote("CommF_", "Ken")
	end

	local tool = char:FindFirstChildOfClass("Tool")
	if tool and MatchesWeaponFilter(tool) then
		LastAttackTime = now
		Stats.LastAction = "Attacking"
		FireRemote("RegisterAttack")
		FireRemote("RegisterHit", targetRoot, { { target, targetRoot } })

		if Config.AutoSkills and now - LastSkillTime >= Config.SkillCooldown then
			local keys = GetEnabledSkillKeys()
			if #keys > 0 then
				LastSkillTime = now
				SkillIndex = ((SkillIndex - 1) % #keys) + 1
				local key = keys[SkillIndex]
				SkillIndex += 1
				pcall(function()
					VirtualInputManager:SendKeyEvent(true, key, false, game)
					task.delay(0.05, function()
						pcall(VirtualInputManager.SendKeyEvent, VirtualInputManager, false, key, false, game)
					end)
				end)
			end
		end
	end
end

local function ApplyPreset(presetName: string)
	local p = Presets[presetName]
	if not p then return end
	for k, v in pairs(p) do (Config :: any)[k] = v end
	Notify("PRESET", "Đã áp dụng: " .. presetName)
end

-- [11] VÒNG LẶP ƯU TIÊN, AUTO FARM & PROGRESSION
Boot:SetStep("loops", "RUNNING", "Đang kích hoạt vòng lặp...")

StartLoop("FruitPriority", 0.35, function()
	if not Config.AutoFruitPickup then
		if Stats.ActiveTask == "FRUIT_PICKUP" then
			Stats.ActiveTask = Config.AutoFarm and "FARM_LEVEL" or "IDLE"
		end
		return
	end
	local _, _, root = GetCharacter()
	if not root then return end
	local fruit, part = FindNearestFruit(root)
	if not fruit or not part then
		CurrentFruitTarget = nil
		if Stats.ActiveTask == "FRUIT_PICKUP" then
			Stats.ActiveTask = Config.AutoFarm and "FARM_LEVEL" or "IDLE"
		end
		return
	end
	if not Config.FruitPriorityOverFarm and Config.AutoFarm then return end
	if CurrentFruitTarget ~= fruit then
		CurrentFruitTarget = fruit
		FruitAttemptStart = os.clock()
	elseif os.clock() - FruitAttemptStart >= Config.FruitPickupTimeout then
		IgnoredFruits[fruit] = os.clock() + 45
		CurrentFruitTarget = nil
		return
	end
	Stats.ActiveTask = "FRUIT_PICKUP"
	Stats.CurrentTargetName = "[FRUIT] " .. fruit.Name
	Stats.LastAction = "Picking Fruit"
	SetAnchorEnabled(root, true)
	local desired = CFrame.lookAt(part.Position + Vector3.new(0, 2, 0), part.Position)
	root.CFrame = root.CFrame:Lerp(desired, math.clamp(Config.SmoothFactor + 0.25, 0.25, 1))
	pcall(function()
		if typeof(firetouchinterest) == "function" then
			firetouchinterest(root, part, 0)
			task.delay(0.05, function() pcall(firetouchinterest, root, part, 1) end)
		end
		if Config.FruitBringBeforeTouch and not part.Anchored then
			part.CanCollide = false
			part.CFrame = root.CFrame
		end
	end)
	local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
	if fruit.Parent == bp or fruit.Parent == LocalPlayer.Character then
		Stats.FruitsCollected += 1
		CurrentFruitTarget = nil
		Notify("FRUIT", "Đã nhặt: " .. fruit.Name)
	end
end)

StartLoop("AutoFarm", Config.FarmTickInterval, function()
	if not Config.AutoFarm then
		if Stats.ActiveTask == "FARM_LEVEL" then
			Stats.ActiveTask = "IDLE"
			SetAnchorEnabled(nil, false)
		end
		return
	end
	if Stats.ActiveTask == "FRUIT_PICKUP" then return end
	local _, hum, root = GetCharacter()
	if not hum or not root then
		Stats.CurrentTargetName = "Respawn"
		return
	end
	if Config.AutoStopLowHP and hum.MaxHealth > 0 then
		local hpPct = (hum.Health / hum.MaxHealth) * 100
		if hpPct <= Config.StopHealthPct then
			Config.AutoFarm = false
			Stats.ActiveTask = "IDLE"
			SetAnchorEnabled(root, false)
			Stats.LastAction = "Low HP Stop"
			Notify("SAFETY", string.format("Dừng farm do máu <= %.0f%%", Config.StopHealthPct))
			return
		end
	end
	local target, targetRoot = GetNearestEnemy(root)
	if not target or not targetRoot then
		Stats.ActiveTask = "IDLE"
		Stats.CurrentTargetName = "None"
		SetAnchorEnabled(root, false)
		return
	end
	Stats.ActiveTask = "FARM_LEVEL"
	Stats.CurrentTargetName = target.Name
	Stats.LastAction = "Farming"
	SetAnchorEnabled(root, true)
	if Config.BringMobs and not Config.LowPerfMode then
		local folder = workspace:FindFirstChild("Enemies")
		if folder then
			for _, obj in ipairs(folder:GetChildren()) do
				if obj ~= target and obj:IsA("Model") and MatchesMobFilter(obj.Name) then
					local hrp = GetEnemyRoot(obj)
					local mHum = obj:FindFirstChildOfClass("Humanoid")
					if hrp and mHum and mHum.Health > 0 and (hrp.Position - targetRoot.Position).Magnitude <= Config.BringRadius then
						pcall(function()
							hrp.CanCollide = false
							hrp.CFrame = targetRoot.CFrame * CFrame.new(0, 0, -Config.BringSpacing)
						end)
					end
				end
			end
		end
	end
	local offset = if Config.PositionMode == "Behind"
		then CFrame.new(0, 1.5, Config.DistanceOffset + 4)
		else CFrame.new(0, Config.HeightOffset, Config.DistanceOffset)
	local desiredPos = (targetRoot.CFrame * offset).Position
	local desired = if Config.FaceTarget
		then CFrame.lookAt(desiredPos, targetRoot.Position)
		else CFrame.new(desiredPos) * root.CFrame.Rotation
	root.CFrame = root.CFrame:Lerp(desired, math.clamp(Config.SmoothFactor, 0.05, 1))

	AttackEnemy(target, targetRoot)
	HandleAutoMastery(target, targetRoot)
end)

StartLoop("Progression", 1.2, function()
	if Config.AutoStats then FireRemote("CommF_", "AddPoint", Config.SelectedStat) end
	if Config.AutoRandomFruit then FireRemote("CommF_", "Cousin", "Buy") end
	if Config.AutoStoreFruit then StoreHeldFruits() end
end)

Boot:SetStep("loops", "DONE", "Fruit > Farm + Mastery + Stats")

-- [12] GẮN KẾT GIAO DIỆN (TABS)
local farmTab = CreateTabCompat("Auto Farm")
local combatTab = CreateTabCompat("Combat")
local masteryTab = CreateTabCompat("Mastery / Stats")
local teleportTab = CreateTabCompat("Teleport")
local shopTab = CreateTabCompat("Fruit / Shop")
local moveTab = CreateTabCompat("Movement")
local visualTab = CreateTabCompat("Visuals / HUD")
local utilityTab = CreateTabCompat("Utility")
local acTab = CreateTabCompat("Anti-Cheat")
local settingTab = CreateTabCompat("Settings")

-- Auto Farm & Priority
SafeAddToggle(farmTab, "Auto Farm Level / Mobs", false, function(v) Config.AutoFarm = v end)
SafeAddToggle(farmTab, "Auto Pickup Fruit (Ưu tiên cao)", true, function(v) Config.AutoFruitPickup = v end)
SafeAddToggle(farmTab, "Fruit > Auto Farm Level", true, function(v) Config.FruitPriorityOverFarm = v end)
SafeAddSlider(farmTab, "Fruit Scan Distance", 200, 6000, Config.FruitMaxDistance, function(v) Config.FruitMaxDistance = v end)
SafeAddSlider(farmTab, "Fruit Timeout (s)", 4, 30, Config.FruitPickupTimeout, function(v) Config.FruitPickupTimeout = v end)
SafeAddDropdown(farmTab, "Farm Preset", { "Balanced", "Safe", "Aggressive" }, ApplyPreset)
SafeAddDropdown(farmTab, "Target Mode", { "Nearest", "LowHP" }, function(v) Config.TargetMode = v end)
SafeAddInput(farmTab, "Filter Mob Name (Trống = Tất cả)", "VD: Bandit", function(v) Config.TargetMobName = v end)
SafeAddDropdown(farmTab, "Position Mode", { "Above", "Behind" }, function(v) Config.PositionMode = v end)
SafeAddToggle(farmTab, "Face Target", true, function(v) Config.FaceTarget = v end)
SafeAddToggle(farmTab, "Bring Mobs (Tắt khi LowPerf)", false, function(v) Config.BringMobs = v end)
SafeAddSlider(farmTab, "Bring Radius", 20, 200, Config.BringRadius, function(v) Config.BringRadius = v end)
SafeAddSlider(farmTab, "Bring Spacing", 2, 12, Config.BringSpacing, function(v) Config.BringSpacing = v end)
SafeAddToggle(farmTab, "Auto Stop Low HP", false, function(v) Config.AutoStopLowHP = v end)
SafeAddSlider(farmTab, "Stop Health %", 5, 80, Config.StopHealthPct, function(v) Config.StopHealthPct = v end)

-- Combat
SafeAddToggle(combatTab, "Fast Attack", true, function(v) Config.FastAttack = v end)
SafeAddSlider(combatTab, "Attack Interval (s)", 0.05, 0.8, Config.AttackInterval, function(v) Config.AttackInterval = v end)
SafeAddToggle(combatTab, "Auto Equip", true, function(v) Config.AutoEquip = v end)
SafeAddDropdown(combatTab, "Weapon Filter", { "All", "Melee", "Sword" }, function(v) Config.WeaponFilter = v end)
SafeAddToggle(combatTab, "Auto Buso / Aura", false, function(v) Config.AutoBuso = v end)
SafeAddToggle(combatTab, "Auto Ken / Observation", false, function(v) Config.AutoKen = v end)
SafeAddToggle(combatTab, "Auto Skills", false, function(v) Config.AutoSkills = v end)
SafeAddSlider(combatTab, "Skill Cooldown (s)", 0.5, 15, Config.SkillCooldown, function(v) Config.SkillCooldown = v end)
SafeAddToggle(combatTab, "Skill Z", true, function(v) Config.SkillZ = v end)
SafeAddToggle(combatTab, "Skill X", true, function(v) Config.SkillX = v end)
SafeAddToggle(combatTab, "Skill C", true, function(v) Config.SkillC = v end)
SafeAddToggle(combatTab, "Skill V", false, function(v) Config.SkillV = v end)

-- Mastery / Stats
SafeAddToggle(masteryTab, "Auto Mastery (Cày thông thạo)", false, function(v) Config.AutoMastery = v end)
SafeAddDropdown(masteryTab, "Loại Mastery", { "Blox Fruit", "Sword", "Gun", "Melee" }, function(v) Config.MasteryType = v end)
SafeAddSlider(masteryTab, "Ngưỡng máu quái tung Skill (%)", 5, 80, Config.MasterySwitchHealthPct, function(v) Config.MasterySwitchHealthPct = v end)
SafeAddToggle(masteryTab, "Auto Stats (Tự cộng điểm)", false, function(v) Config.AutoStats = v end)
SafeAddDropdown(masteryTab, "Chỉ số cần cộng", { "Melee", "Defense", "Sword", "Gun", "Demon Fruit" }, function(v) Config.SelectedStat = v end)

-- Teleport giữa các đảo
SafeAddDropdown(teleportTab, "Chọn Đảo", IslandNames, function(v) Config.SelectedIsland = v end)
SafeAddToggle(teleportTab, "Dùng Tween (Bay mượt)", true, function(v) Config.UseTweenTravel = v end)
SafeAddSlider(teleportTab, "Tốc độ bay (TweenSpeed)", 100, 500, Config.TweenSpeed, function(v) Config.TweenSpeed = v end)
SafeAddButton(teleportTab, "Đi tới đảo đã chọn", function()
	local pos = Islands[Config.SelectedIsland]
	if pos then TravelToPosition(pos) end
end)
SafeAddButton(teleportTab, "Dừng bay (Stop Tween)", StopTravelTween)

-- Fruit / Shop
SafeAddToggle(shopTab, "Auto Random Fruit", false, function(v) Config.AutoRandomFruit = v end)
SafeAddToggle(shopTab, "Auto Store Fruit (Cất trái)", false, function(v) Config.AutoStoreFruit = v end)
SafeAddButton(shopTab, "Random Fruit (1 lần)", function() FireRemote("CommF_", "Cousin", "Buy") end)
SafeAddButton(shopTab, "Cất toàn bộ trái đang giữ", StoreHeldFruits)

-- Movement
SafeAddToggle(moveTab, "Custom WalkSpeed / JumpPower", false, function(v)
	Config.CustomMovement = v
	local _, hum = GetCharacter()
	if v then ApplyMovementOverrides(hum) end
end)
SafeAddSlider(moveTab, "WalkSpeed", 8, 120, Config.WalkSpeed, function(v) Config.WalkSpeed = v end)
SafeAddSlider(moveTab, "JumpPower", 20, 200, Config.JumpPower, function(v) Config.JumpPower = v end)
SafeAddSlider(moveTab, "Height Offset", 4, 40, Config.HeightOffset, function(v) Config.HeightOffset = v end)
SafeAddSlider(moveTab, "Distance Offset", 2, 25, Config.DistanceOffset, function(v) Config.DistanceOffset = v end)
SafeAddSlider(moveTab, "Smooth Factor", 0.05, 1, Config.SmoothFactor, function(v) Config.SmoothFactor = v end)

-- Visuals / HUD
SafeAddToggle(visualTab, "Live Status HUD", true, function(v) Config.ShowHUD = v end)
SafeAddToggle(visualTab, "Compact HUD Mode", true, function(v) Config.CompactHUD = v end)
SafeAddDropdown(visualTab, "Accent Color", { "Rose", "Crimson", "Cobalt" }, function(v)
	if AccentPalette[v] then
		Config.AccentPreset = v
		ApplyAccentToHUD()
	end
end)

-- Utility
SafeAddButton(utilityTab, "Toggle Window Visibility (Insert)", function() SetWindowVisible(not UIState.HUDVisible) end)
SafeAddButton(utilityTab, "Xem Thống Kê Phiên", function() Notify("STATS", FormatSessionStats()) end)
SafeAddButton(utilityTab, "Reset Counters", function()
	Stats.DefeatedCount = 0
	Stats.FruitsCollected = 0
	table.clear(TrackedEnemies)
	Notify("STATS", "Đã đặt lại bộ đếm hạ gục & trái.")
end)
SafeAddButton(utilityTab, "Copy JobId", function()
	local jobId = tostring(game.JobId)
	if typeof(setclipboard) == "function" then
		setclipboard(jobId)
		Notify("CLIPBOARD", "Đã copy JobId: " .. jobId)
	else
		Notify("JOBID", jobId)
	end
end)
SafeAddButton(utilityTab, "Rejoin Server", TriggerRejoin)
SafeAddButton(utilityTab, "Server Hop (Quick)", function()
	pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
end)

-- Anti-Cheat
SafeAddToggle(acTab, "Enable Anti-Cheat Engine", true, function(v)
	Config.ACEnabled = v
	if AC then AC.Enabled = v; AC.State = v and "ARMED" or "DISABLED" end
end)
SafeAddToggle(acTab, "Auto-Mitigate (Throttle / Pause)", true, function(v)
	Config.ACAutoMitigate = v
	if AC then AC.AutoMitigate = v end
end)
SafeAddToggle(acTab, "Watch Hook Integrity", false, function(v)
	Config.ACWatchHookIntegrity = v
	if AC then AC.WatchHookIntegrity = v end
end)
SafeAddButton(acTab, "Xem Báo Cáo Anti-Cheat", function()
	if AC then Notify("AC REPORT", AC:GetReport()) end
end)

-- Settings
SafeAddToggle(settingTab, "Low Perf Mode", true, function(v) Config.LowPerfMode = v end)
SafeAddToggle(settingTab, "NoClip (Khi hoạt động)", true, function(v) Config.NoClip = v end)
SafeAddToggle(settingTab, "Anti-AFK", true, function(v) Config.AntiAFK = v end)
SafeAddToggle(settingTab, "Auto Rejoin On Error", false, function(v) Config.AutoRejoinError = v end)
SafeAddButton(settingTab, "Reset Default Config", function()
	Config = table.clone(DefaultConfig)
	ApplyAccentToHUD()
	Notify("CONFIG", "Đã khôi phục cấu hình mặc định.")
end)
SafeAddButton(settingTab, "Dọn dẹp & Tắt Hub (Unload)", Cleanup)

if not window then
	warn("[RoseXHub] UI thư viện ngoài không khả dụng, đang chạy với Live HUD dự phòng.")
end
Boot:FinishAndClose(0.7)
Notify("READY", "RoseXHub v11 Complete (RightShift = Stop, Insert = UI)")
