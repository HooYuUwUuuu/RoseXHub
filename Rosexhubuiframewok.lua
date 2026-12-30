--!strict
--[[
     _              _             _ _
    | |  _  _ _ __ (_)_ _  ___ __(_) |_ _  _
    | |_| || | '  \| | ' \/ _ (_-< |  _| || |
    |____\_,_|_|_|_|_|_||_\___/__/_|\__|\_, |
                                        |__/
    Luminosity Library — Modernized for Luau / Roblox 2024+
    Original: OminousVibes (v0.0.1, 19/10/2020)
    Upgraded: Modern Luau features + bug fixes + missing features
]]

-- [ Cleanup previous instances ] --
if (_G :: any).Luminosity_Loaded then
    local destroyFn = (_G :: any).LuminosityDestroy
    if typeof(destroyFn) == "function" then
        pcall(destroyFn)
    end
    local old = (_G :: any).Luminosity
    if typeof(old) == "Instance" then
        pcall(function() old:Destroy() end)
    end
end
(_G :: any).Luminosity_Loaded = true
(_G :: any).Luminosity = nil

-- [ Yield until game loaded ] --
if not game:IsLoaded() then
    game.Loaded:Wait()
end

-- // Services \\ --
local Players: Players = game:GetService("Players")
local RunService: RunService = game:GetService("RunService")
local TweenService: TweenService = game:GetService("TweenService")
local UserInputService: UserInputService = game:GetService("UserInputService")
local ContextActionService: ContextActionService = game:GetService("ContextActionService")
local HttpService: HttpService = game:GetService("HttpService")
local TextService: TextService = game:GetService("TextService")
local ContentProvider: ContentProvider = game:GetService("ContentProvider")
local CoreGui: CoreGui = game:GetService("CoreGui")
local LocalPlayer: Player = Players.LocalPlayer

-- // Maid (cleanup tracker) \\ --
local function createMaid()
    local tasks: {() -> ()} = {}
    local maid = {}
    function maid.Add(task: () -> ())
        table.insert(tasks, task)
    end
    function maid.Clean()
        for i = #tasks, 1, -1 do
            local fn = tasks[i]
            tasks[i] = nil
            pcall(fn)
        end
    end
    return maid
end

local maid = createMaid()

-- // Utility functions \\ --
local Utility = {}

--[[ Creates an Instance with properties and children ]]
function Utility.new(className: string, properties: {[any]: any}?, children: {Instance}?): Instance
    local instance = Instance.new(className)
    if properties then
        for key, value in properties do
            if key ~= "Parent" then
                (instance :: any)[key] = value
            end
        end
    end
    if children then
        for _, child in children do
            if typeof(child) == "Instance" then
                child.Parent = instance
            end
        end
    end
    if properties and properties.Parent then
        instance.Parent = properties.Parent
    end
    return instance
end

--[[ Creates a tween wrapper (compatible API with original) ]]
function Utility.Tween(object: Instance, info: TweenInfo, goal: {[string]: any})
    local tween = TweenService:Create(object, info, goal)
    local wrapper = {}
    function wrapper.Yield()
        tween:Play()
        pcall(function() tween.Completed:Wait(10) end)
    end
    return setmetatable(wrapper, {
        __index = function(_, key)
            local value = (tween :: any)[key]
            if typeof(value) ~= "function" then
                return value
            end
            return function(_, ...)
                return (tween :: any)[key](tween, ...)
            end
        end,
    }) :: any
end

--[[ Simple wait (kept for API compatibility) ]]
function Utility.Wait(seconds: number?)
    if seconds then
        task.wait(seconds)
    else
        task.wait()
    end
end

--[[ Binds a key (ContextActionService — kept for compatibility) ]]
function Utility.BindKey(key: Enum.KeyCode, callback: (...any) -> (), id: string?): string
    local bindId = id or HttpService:GenerateGUID(true)
    ContextActionService:BindAction(bindId, callback, false, key)
    maid.Add(function()
        ContextActionService:UnbindAction(bindId)
    end)
    return bindId
end

--[[ Makes a frame draggable ]]
function Utility.CreateDrag(frame: GuiObject, parent: GuiObject?, settings: {TweenDuration: number?, TweenStyle: Enum.EasingStyle?}?)
    local dragPro = {
        DragEnabled = true,
        Dragging = false,
        Settings = settings or { TweenDuration = 0.1, TweenStyle = Enum.EasingStyle.Quad },
    }
    local info = {
        Parent = parent or frame,
        DragInput = nil :: InputObject?,
        MousePosition = Vector2.zero,
        FramePosition = UDim2.new(),
    }

    local dragging = false
    local dragInput: InputObject? = nil
    local mousePos = Vector2.zero
    local framePos = UDim2.new()

    local conn1 = frame.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragPro.Dragging = true
            mousePos = input.Position
            framePos = info.Parent.Position
            local endConn: RBXScriptConnection
            endConn = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    dragPro.Dragging = false
                    endConn:Disconnect()
                end
            end)
        end
    end)
    maid.Add(function() conn1:Disconnect() end)

    local conn2 = frame.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)
    maid.Add(function() conn2:Disconnect() end)

    local conn3 = UserInputService.InputChanged:Connect(function(input)
        if dragging and input == dragInput then
            local delta = input.Position - mousePos
            local newPos = UDim2.new(
                framePos.X.Scale, framePos.X.Offset + delta.X,
                framePos.Y.Scale, framePos.Y.Offset + delta.Y
            )
            Utility.Tween(info.Parent, TweenInfo.new(
                dragPro.Settings.TweenDuration,
                dragPro.Settings.TweenStyle
            ), { Position = newPos }):Play()
        end
    end)
    maid.Add(function() conn3:Disconnect() end)

    function dragPro.Destroy()
        conn1:Disconnect()
        conn2:Disconnect()
        conn3:Disconnect()
    end
    return dragPro
end

-- // Determine ScreenGui parent \\ --
local parentGui: Instance
do
    local gethuiFn = (getfenv(0) :: any).gethui
    if typeof(gethuiFn) == "function" then
        local ok, result = pcall(gethuiFn)
        if ok and typeof(result) == "Instance" then
            parentGui = result
        end
    end
    if not parentGui then
        parentGui = CoreGui
    end
end

-- // Main module \\ --
local Luminosity = {}
Luminosity.Settings = table.freeze({
    Name = "Template",
    Debug = false,
})
Luminosity.ColorScheme = table.freeze({
    Primary = Color3.fromRGB(66, 134, 245),
    Text = Color3.new(1, 1, 1),
})

local screenGui = Utility.new("ScreenGui", {
    DisplayOrder = 5,
    Name = "Luminosity",
    Parent = if RunService:IsStudio() then LocalPlayer:FindFirstChildOfClass("PlayerGui") else parentGui,
    IgnoreGuiInset = true,
    ResetOnSpawn = false,
}) :: ScreenGui
Luminosity.ScreenGui = screenGui

Luminosity.Destroy = function()
    maid.Clean()
    pcall(function() screenGui:Destroy() end)
end

(_G :: any).Luminosity = screenGui
(_G :: any).LuminosityDestroy = Luminosity.Destroy

-- // Loading Screen \\ --
function Luminosity.LoadingScreen()
    task.spawn(function()
        local loading = Utility.new("Frame", {
            Name = "LoadingScreen",
            Parent = screenGui,
            BackgroundColor3 = Color3.fromRGB(0, 0, 0),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 5,
        }) :: Frame

        local video = Utility.new("VideoFrame", {
            Name = "LoadingVideo",
            Parent = loading,
            Visible = false,
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.new(0, 750, 0, 425),
            Position = UDim2.new(0.5, 0, 0.5, 0),
            ZIndex = 10,
            Looped = true,
            Playing = true,
            TimePosition = 0,
            Video = "rbxassetid://5608337069",
        }) :: VideoFrame

        Utility.Tween(loading, TweenInfo.new(1), { BackgroundTransparency = 0 }):Yield()

        if not video.IsLoaded then
            pcall(function() video.Loaded:Wait(10) end)
        end
        video.Visible = true

        Utility.Wait(2.5)
        pcall(function()
            ContentProvider:PreloadAsync({ screenGui })
        end)
        Utility.Wait(0.25)

        video.Visible = false
        Utility.Tween(loading, TweenInfo.new(1), { BackgroundTransparency = 1 }):Yield()
        loading:Destroy()
    end)
    Utility.Wait(1)
end

-- // Options factory \\ --
local function CreateOptions(parent: Instance)
    local Options = {}

    function Options.TextLabel(title: string?)
        local container = Utility.new("Frame", {
            Name = "Label",
            Parent = parent,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 25),
        }) :: Frame

        Utility.new("TextLabel", {
            Name = "Title",
            Parent = container,
            AnchorPoint = Vector2.new(0, 0.5),
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.new(1, 0, 1, 0),
            Font = Enum.Font.Gotham,
            Text = if title then tostring(title) else "TextLabel",
            RichText = true,
            TextColor3 = Color3.fromRGB(255, 255, 255),
            TextSize = 14,
            TextTransparency = 0.3,
            TextXAlignment = Enum.TextXAlignment.Left,
        })

        local props = { Text = if title then tostring(title) else "TextLabel" }
        return setmetatable({}, {
            __index = function(_, key) return (props :: any)[key] end,
            __newindex = function(_, key, value)
                if key == "Text" then
                    (container:FindFirstChild("Title") :: TextLabel).Text =
                        if value then tostring(value) else "TextLabel"
                end
                (props :: any)[key] = value
            end,
        }) :: any
    end

    function Options.Button(title: string?, buttonText: string?, callback: ((string) -> ())?)
        local props = {
            Title = if title then tostring(title) else "Button",
            ButtonText = if buttonText then tostring(buttonText) else "Button",
            Function = callback or function(_) end,
        }

        local container = Utility.new("Frame", {
            Name = "Button",
            Parent = parent,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 25),
        }) :: Frame

        Utility.new("TextLabel", {
            Name = "Title",
            Parent = container,
            AnchorPoint = Vector2.new(0, 0.5),
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.new(0.5, 0, 1, 0),
            Font = Enum.Font.Gotham,
            Text = props.Title,
            TextColor3 = Color3.fromRGB(255, 255, 255),
            TextSize = 14,
            TextTransparency = 0.3,
            TextXAlignment = Enum.TextXAlignment.Left,
        })

        local btn = Utility.new("TextButton", {
            Name = "Button",
            Parent = container,
            AnchorPoint = Vector2.new(1, 0.5),
            BackgroundColor3 = Color3.fromRGB(50, 55, 60),
            Position = UDim2.new(1, 0, 0.5, 0),
            Size = UDim2.new(0.2, 25, 0, 20),
            Text = props.ButtonText,
            Font = Enum.Font.Gotham,
            TextColor3 = Color3.fromRGB(255, 255, 255),
            TextSize = 12,
            TextTransparency = 0.3,
        }) :: TextButton

        Utility.new("UICorner", { Parent = btn, CornerRadius = UDim.new(0, 4) })

        maid.Add(function()
            local conn = btn.MouseButton1Down:Connect(function()
                local ok, err = pcall(props.Function)
                if not ok and Luminosity.Settings.Debug then
                    warn(`[Luminosity] Button callback error: {err}`)
                end
            end)
            maid.Add(function() conn:Disconnect() end)
        end)

        return setmetatable({}, {
            __index = function(_, key) return (props :: any)[key] end,
            __newindex = function(_, key, value)
                if key == "Title" then
                    (container:FindFirstChild("Title") :: TextLabel).Text =
                        if value then tostring(value) else "Button"
                elseif key == "ButtonText" then
                    btn.Text = if value then tostring(value) else "Button"
                end
                (props :: any)[key] = value
            end,
        }) :: any
    end

    function Options.Switch(title: string?, callback: ((boolean) -> ())?)
        local props = {
            Title = if title then tostring(title) else "Switch",
            Value = false,
            Function = callback or function(_) end,
        }

        local container = Utility.new("ImageButton", {
            Name = "Switch",
            Parent = parent,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 25),
        }) :: ImageButton

        Utility.new("TextLabel", {
            Name = "Title",
            Parent = container,
            AnchorPoint = Vector2.new(0, 0.5),
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.new(1, -30, 1, 0),
            Font = Enum.Font.Gotham,
            Text = props.Title,
            TextColor3 = Color3.fromRGB(255, 255, 255),
            TextSize = 14,
            TextTransparency = 0.3,
            TextXAlignment = Enum.TextXAlignment.Left,
        })

        local switchFrame = Utility.new("Frame", {
            Name = "Switch",
            Parent = container,
            AnchorPoint = Vector2.new(1, 0.5),
            BackgroundColor3 = Color3.fromRGB(100, 100, 100),
            Position = UDim2.new(1, 0, 0.5, 0),
            Size = UDim2.new(0, 25, 0, 15),
        }) :: Frame
        Utility.new("UICorner", { Parent = switchFrame, CornerRadius = UDim.new(1, 0) })
        local circle = Utility.new("Frame", {
            Name = "Circle",
            Parent = switchFrame,
            AnchorPoint = Vector2.new(0, 0.5),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.new(0, 14, 0, 14),
        }) :: Frame
        Utility.new("UICorner", { Parent = circle, CornerRadius = UDim.new(1, 0) })

        local tweens = {
            [true] = {
                Utility.Tween(switchFrame, TweenInfo.new(0.5), { BackgroundColor3 = Luminosity.ColorScheme.Primary }),
                Utility.Tween(circle, TweenInfo.new(0.25), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0) }),
            },
            [false] = {
                Utility.Tween(switchFrame, TweenInfo.new(0.5), { BackgroundColor3 = Color3.fromRGB(100, 100, 100) }),
                Utility.Tween(circle, TweenInfo.new(0.25), { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0) }),
            },
        }

        local conn = container.MouseButton1Down:Connect(function()
            props.Value = not props.Value
            for _, tween in tweens[props.Value] do
                tween:Play()
            end
            local ok, err = pcall(props.Function, props.Value)
            if not ok and Luminosity.Settings.Debug then
                warn(`[Luminosity] Switch callback error: {err}`)
            end
        end)
        maid.Add(function() conn:Disconnect() end)

        return setmetatable({}, {
            __index = function(_, key) return (props :: any)[key] end,
            __newindex = function(_, key, value)
                if key == "Title" then
                    (container:FindFirstChild("Title") :: TextLabel).Text =
                        if value then tostring(value) else "Switch"
                elseif key == "Value" then
                    for _, tween in tweens[value] do
                        tween:Play()
                    end
                    local ok, err = pcall(props.Function, value)
                    if not ok and Luminosity.Settings.Debug then
                        warn(`[Luminosity] Switch callback error: {err}`)
                    end
                end
                (props :: any)[key] = value
            end,
        }) :: any
    end

    function Options.Toggle(title: string?, callback: ((boolean) -> ())?)
        return Options.Switch(title, callback)
    end

    function Options.TextBox(title: string?, placeholder: string?, callback: ((string) -> ())?)
        local props = {
            Title = if title then tostring(title) else "TextBox",
            Value = "",
            Placeholder = if placeholder then tostring(placeholder) else "Input",
            Function = callback or function(_) end,
        }

        local container = Utility.new("ImageButton", {
            Name = "TextBox",
            Parent = parent,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 25),
        }) :: ImageButton

        Utility.new("TextLabel", {
            Name = "Title",
            Parent = container,
            AnchorPoint = Vector2.new(0, 0.5),
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.new(0.5, 0, 1, 0),
            Font = Enum.Font.Gotham,
            Text = props.Title,
            TextColor3 = Color3.fromRGB(255, 255, 255),
            TextSize = 14,
            TextTransparency = 0.3,
            TextXAlignment = Enum.TextXAlignment.Left,
        })

        local box = Utility.new("ImageLabel", {
            Name = "TextBox",
            Parent = container,
            AnchorPoint = Vector2.new(1, 0.5),
            BackgroundTransparency = 1,
            Position = UDim2.new(1, 0, 0.5, 0),
            Size = UDim2.new(0.2, 25, 0, 20),
            Image = "rbxassetid://3570695787",
            ImageColor3 = Color3.fromRGB(50, 55, 60),
            ScaleType = Enum.ScaleType.Slice,
            SliceCenter = Rect.new(100, 100, 100, 100),
            SliceScale = 0.04,
        }) :: ImageLabel

        local input = Utility.new("TextBox", {
            Name = "Input",
            Parent = box,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 1, 0),
            Font = Enum.Font.Gotham,
            PlaceholderColor3 = Color3.fromRGB(150, 150, 150),
            PlaceholderText = props.Placeholder,
            TextColor3 = Color3.fromRGB(255, 255, 255),
            TextSize = 12,
            TextTransparency = 0.3,
            TextXAlignment = Enum.TextXAlignment.Left,
        }) :: TextBox
        Utility.new("UIPadding", {
            Parent = input,
            PaddingLeft = UDim.new(0, 5),
            PaddingRight = UDim.new(0, 5),
        })

        local conn1 = container.MouseButton1Down:Connect(function()
            input:CaptureFocus()
        end)
        maid.Add(function() conn1:Disconnect() end)

        local conn2 = input:GetPropertyChangedSignal("Text"):Connect(function()
            props.Value = input.Text
        end)
        maid.Add(function() conn2:Disconnect() end)

        local conn3 = input.FocusLost:Connect(function(enterPressed)
            if enterPressed then
                task.spawn(function()
                    local ok, err = pcall(props.Function, props.Value)
                    if not ok and Luminosity.Settings.Debug then
                        warn(`[Luminosity] TextBox callback error: {err}`)
                    end
                end)
                input.Text = ""
            end
        end)
        maid.Add(function() conn3:Disconnect() end)

        return setmetatable({}, {
            __index = function(_, key) return (props :: any)[key] end,
            __newindex = function(_, key, value)
                if key == "Title" then
                    (container:FindFirstChild("Title") :: TextLabel).Text =
                        if value then tostring(value) else "TextBox"
                elseif key == "Placeholder" then
                    input.PlaceholderText = if value then tostring(value) else "Input"
                elseif key == "Value" then
                    input.Text = if value then tostring(value) else ""
                end
                (props :: any)[key] = value
            end,
        }) :: any
    end

    function Options.Dropdown(title: string?, list: {string}?, callback: ((string) -> ())?, placeholder: string?)
        local props = {
            Title = if title then tostring(title) else "Dropdown",
            Value = "",
            Options = list or {} :: {string},
            Placeholder = if placeholder then tostring(placeholder) else "Select...",
            Function = callback or function(_) end,
        }

        local container = Utility.new("Frame", {
            Name = "Dropdown",
            Parent = parent,
            BackgroundTransparency = 1,
            ClipsDescendants = false,
            Size = UDim2.new(1, 0, 0, 25),
        }) :: Frame

        Utility.new("TextLabel", {
            Name = "Title",
            Parent = container,
            AnchorPoint = Vector2.new(0, 0.5),
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.new(0.5, 0, 1, 0),
            Font = Enum.Font.Gotham,
            Text = props.Title,
            TextColor3 = Color3.fromRGB(255, 255, 255),
            TextSize = 14,
            TextTransparency = 0.3,
            TextXAlignment = Enum.TextXAlignment.Left,
        })

        local selector = Utility.new("TextButton", {
            Name = "Selector",
            Parent = container,
            AnchorPoint = Vector2.new(1, 0.5),
            BackgroundColor3 = Color3.fromRGB(50, 55, 60),
            Position = UDim2.new(1, 0, 0.5, 0),
            Size = UDim2.new(0.3, 25, 0, 20),
            Text = props.Placeholder,
            Font = Enum.Font.Gotham,
            TextColor3 = Color3.fromRGB(255, 255, 255),
            TextSize = 12,
        }) :: TextButton
        Utility.new("UICorner", { Parent = selector, CornerRadius = UDim.new(0, 4) })

        local listFrame = Utility.new("ScrollingFrame", {
            Name = "List",
            Parent = container,
            BackgroundColor3 = Color3.fromRGB(40, 43, 48),
            BorderSizePixel = 0,
            Position = UDim2.new(1, -190, 0, 26),
            Size = UDim2.new(0, 190, 0, 0),
            Visible = false,
            ZIndex = 20,
            ScrollBarThickness = 4,
            CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
        }) :: ScrollingFrame
        Utility.new("UICorner", { Parent = listFrame, CornerRadius = UDim.new(0, 4) })

        Utility.new("UIListLayout", {
            Parent = listFrame,
            Padding = UDim.new(0, 2),
            SortOrder = Enum.SortOrder.LayoutOrder,
        })

        local open = false
        local function refreshOptions()
            for _, child in listFrame:GetChildren() do
                if child:IsA("TextButton") then
                    child:Destroy()
                end
            end
            for i, optionText in props.Options do
                local optBtn = Utility.new("TextButton", {
                    Name = `Opt_{i}`,
                    Parent = listFrame,
                    BackgroundColor3 = Color3.fromRGB(55, 58, 64),
                    BorderSizePixel = 0,
                    Size = UDim2.new(1, 0, 0, 22),
                    Text = tostring(optionText),
                    Font = Enum.Font.Gotham,
                    TextColor3 = Color3.fromRGB(255, 255, 255),
                    TextSize = 12,
                    LayoutOrder = i,
                    ZIndex = 21,
                }) :: TextButton
                local c = optBtn.MouseButton1Down:Connect(function()
                    props.Value = optionText
                    selector.Text = optionText
                    open = false
                    listFrame.Visible = false
                    local ok, err = pcall(props.Function, optionText)
                    if not ok and Luminosity.Settings.Debug then
                        warn(`[Luminosity] Dropdown callback error: {err}`)
                    end
                end)
                maid.Add(function() c:Disconnect() end)
            end
        end
        refreshOptions()

        local selConn = selector.MouseButton1Down:Connect(function()
            open = not open
            listFrame.Visible = open
        end)
        maid.Add(function() selConn:Disconnect() end)

        return setmetatable({}, {
            __index = function(_, key) return (props :: any)[key] end,
            __newindex = function(_, key, value)
                if key == "Title" then
                    (container:FindFirstChild("Title") :: TextLabel).Text =
                        if value then tostring(value) else "Dropdown"
                elseif key == "Options" then
                    props.Options = value or {}
                    refreshOptions()
                elseif key == "Value" then
                    props.Value = tostring(value)
                    selector.Text = tostring(value)
                    local ok, err = pcall(props.Function, value)
                    if not ok and Luminosity.Settings.Debug then
                        warn(`[Luminosity] Dropdown callback error: {err}`)
                    end
                end
                (props :: any)[key] = value
            end,
        }) :: any
    end

    function Options.Slider(title: string?, settings: {Precise: boolean?, Default: number?, Min: number?, Max: number?}?, callback: ((number) -> ())?)
        local cfg = {
            Precise = if settings and settings.Precise ~= nil then settings.Precise else false,
            Default = if settings and settings.Default ~= nil then settings.Default else 1,
            Min = if settings and settings.Min ~= nil then settings.Min else 1,
            Max = if settings and settings.Max ~= nil then settings.Max else 10,
        }
        local props = {
            Title = if title then tostring(title) else "Slider",
            Value = math.clamp(cfg.Default, cfg.Min, cfg.Max),
            Settings = cfg,
            Function = callback or function(_) end,
        }

        local container = Utility.new("ImageButton", {
            Name = "Slider",
            Parent = parent,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 35),
        }) :: ImageButton

        Utility.new("TextLabel", {
            Name = "Title",
            Parent = container,
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 0, 0, 2),
            Size = UDim2.new(1, -75, 0, 20),
            Font = Enum.Font.Gotham,
            Text = props.Title,
            TextColor3 = Color3.fromRGB(255, 255, 255),
            TextSize = 14,
            TextTransparency = 0.3,
            TextXAlignment = Enum.TextXAlignment.Left,
        })

        local valueBox = Utility.new("TextBox", {
            Name = "Value",
            Parent = container,
            Active = true,
            AnchorPoint = Vector2.new(1, 0),
            BackgroundTransparency = 1,
            Position = UDim2.new(1, 0, 0, 2),
            Size = UDim2.new(0, 75, 0, 20),
            Font = Enum.Font.Gotham,
            Text = tostring(props.Value),
            TextColor3 = Color3.fromRGB(255, 255, 255),
            TextSize = 14,
            TextTransparency = 0.3,
            TextXAlignment = Enum.TextXAlignment.Right,
        }) :: TextBox

        local bar = Utility.new("ImageLabel", {
            Name = "Bar",
            Parent = container,
            AnchorPoint = Vector2.new(0.5, 0),
            BackgroundTransparency = 1,
            Position = UDim2.new(0.5, 0, 0, 25),
            Size = UDim2.new(1, 5, 0, 5),
            Image = "rbxassetid://5028857472",
            ImageColor3 = Color3.fromRGB(20, 20, 20),
            ScaleType = Enum.ScaleType.Slice,
            SliceCenter = Rect.new(2, 2, 298, 298),
        }) :: ImageLabel

        local fill = Utility.new("ImageLabel", {
            Name = "Fill",
            Parent = bar,
            BackgroundTransparency = 1,
            Size = UDim2.new(0, 0, 1, 0),
            Image = "rbxassetid://5028857472",
            ImageColor3 = Luminosity.ColorScheme.Primary,
            ScaleType = Enum.ScaleType.Slice,
            SliceCenter = Rect.new(2, 2, 298, 298),
        }) :: ImageLabel

        local circle = Utility.new("Frame", {
            Name = "Circle",
            Parent = fill,
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BackgroundTransparency = 1,
            ZIndex = 2,
            Position = UDim2.new(1, 0, 0.5, 0),
            Size = UDim2.new(0, 10, 0, 10),
        }) :: Frame
        Utility.new("UICorner", { Parent = circle, CornerRadius = UDim.new(1, 0) })

        local ripple = Utility.new("Frame", {
            Name = "Ripple",
            Parent = circle,
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BackgroundTransparency = 0.75,
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 0, 0, 0),
        }) :: Frame
        Utility.new("UICorner", { Parent = ripple, CornerRadius = UDim.new(1, 0) })

        local info = { Sliding = false, LastSelected = 0, LastUpdated = 0, Idled = false }

        local function updateSlider(value: number)
            if time() - info.LastUpdated < 0.01 then
                return
            end
            info.LastUpdated = time()
            value = math.clamp(value, cfg.Min, cfg.Max)
            if cfg.Precise then
                value = math.round(value)
            end
            valueBox.Text = tostring(value)
            props.Value = value
            local percentage = math.clamp((value - cfg.Min) / (cfg.Max - cfg.Min), 0, 1)
            Utility.Tween(fill, TweenInfo.new(0.1), { Size = UDim2.new(percentage, 0, 1, 0) }):Play()
        end

        local function setFromBar(percentage: number)
            percentage = math.clamp(percentage, 0, 1)
            updateSlider(cfg.Min + percentage * (cfg.Max - cfg.Min))
            info.LastSelected = time()
            local ok, err = pcall(props.Function, props.Value)
            if not ok and Luminosity.Settings.Debug then
                warn(`[Luminosity] Slider callback error: {err}`)
            end
        end

        local mouseConn = UserInputService.InputChanged:Connect(function(input)
            if info.Sliding and input.UserInputType == Enum.UserInputType.MouseMovement then
                local barX = bar.AbsolutePosition.X
                local barW = bar.AbsoluteSize.X
                setFromBar((input.Position.X - barX) / barW)
            end
        end)
        maid.Add(function() mouseConn:Disconnect() end)

        local circleTweens = {
            Visible = Utility.Tween(circle, TweenInfo.new(0.25), { BackgroundTransparency = 0 }),
            Hidden = Utility.Tween(circle, TweenInfo.new(0.5), { BackgroundTransparency = 1 }),
        }
        local rippleTweens = {
            Visible = Utility.Tween(ripple, TweenInfo.new(0.25), { Size = UDim2.new(0, 26, 0, 26) }),
            Hidden = Utility.Tween(ripple, TweenInfo.new(0.25), { Size = UDim2.new(0, 0, 0, 0) }),
        }

        local downConn = container.MouseButton1Down:Connect(function()
            info.Sliding = true
            local barX = bar.AbsolutePosition.X
            local barW = bar.AbsoluteSize.X
            setFromBar((UserInputService:GetMouseLocation().X - barX) / barW)
            circleTweens.Visible:Play()
            rippleTweens.Visible:Play()
        end)
        maid.Add(function() downConn:Disconnect() end)

        local endConn = container.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 then
                info.Sliding = false
                info.LastSelected = time()
                rippleTweens.Hidden:Play()
                info.Idled = true
                task.delay(2.5, function()
                    if info.Idled then
                        circleTweens.Hidden:Play()
                        info.Idled = false
                    end
                end)
            end
        end)
        maid.Add(function() endConn:Disconnect() end)

        local focusConn = valueBox.FocusLost:Connect(function()
            local text = valueBox.Text
            if text == "" or tonumber(text) == nil then
                valueBox.Text = tostring(cfg.Min)
            end
            updateSlider(tonumber(valueBox.Text) or cfg.Min)
            local ok, err = pcall(props.Function, props.Value)
            if not ok and Luminosity.Settings.Debug then
                warn(`[Luminosity] Slider callback error: {err}`)
            end
        end)
        maid.Add(function() focusConn:Disconnect() end)

        local changeConn = valueBox:GetPropertyChangedSignal("Text"):Connect(function()
            local text = valueBox.Text
            if text ~= "" and text ~= "-" and not tonumber(text) then
                valueBox.Text = text:sub(1, #text - 1)
            elseif text ~= "" and text ~= "-" then
                updateSlider(tonumber(text) or cfg.Min)
            end
        end)
        maid.Add(function() changeConn:Disconnect() end)

        updateSlider(props.Value)
        return setmetatable({}, {
            __index = function(_, key) return (props :: any)[key] end,
            __newindex = function(_, key, value)
                if key == "Title" then
                    (container:FindFirstChild("Title") :: TextLabel).Text =
                        if value then tostring(value) else "Slider"
                elseif key == "Value" then
                    updateSlider(tonumber(value) or cfg.Min)
                end
                (props :: any)[key] = value
            end,
        }) :: any
    end

    return Options
end

-- // Window creation \\ --
function Luminosity.new(name: string?, header: string?, icon: string?)
    local main = Utility.new("ImageButton", {
        Name = "Main",
        Parent = screenGui,
        Active = true,
        Modal = true,
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(0, 700, 0, 475),
        ZIndex = 0,
        ClipsDescendants = true,
        Image = "rbxassetid://3570695787",
        ImageColor3 = Color3.fromRGB(50, 53, 59),
        ScaleType = Enum.ScaleType.Slice,
        SliceCenter = Rect.new(100, 100, 100, 100),
        SliceScale = 0.1,
    }) :: ImageButton

    local contents = Utility.new("Frame", {
        Name = "Contents",
        Parent = main,
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        Position = UDim2.new(0, 200, 0, 0),
        Size = UDim2.new(1, -200, 1, 0),
        ZIndex = 0,
    }) :: Frame
    Utility.new("UIPageLayout", {
        Parent = contents,
        EasingStyle = Enum.EasingStyle.Quad,
        TweenTime = 0.25,
        FillDirection = Enum.FillDirection.Vertical,
        HorizontalAlignment = Enum.HorizontalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        GamepadInputEnabled = false,
        ScrollWheelInputEnabled = false,
        TouchInputEnabled = false,
    })

    local sideBar = Utility.new("ImageLabel", {
        Name = "SideBar",
        Parent = main,
        BackgroundTransparency = 1,
        Size = UDim2.new(0, 200, 1, 0),
        Image = "rbxassetid://3570695787",
        ImageColor3 = Color3.fromRGB(47, 49, 54),
        ScaleType = Enum.ScaleType.Slice,
        SliceCenter = Rect.new(100, 100, 100, 100),
        SliceScale = 0.1,
    }) :: ImageLabel

    local info = Utility.new("Frame", {
        Name = "Info",
        Parent = sideBar,
        BackgroundTransparency = 1,
        LayoutOrder = -5,
        Size = UDim2.new(1, 0, 0, 75),
    }) :: Frame

    Utility.new("ImageLabel", {
        Name = "Logo",
        Parent = info,
        BackgroundTransparency = 1,
        Size = UDim2.new(0, 30, 0, 30),
        Image = if icon then `rbxassetid://{icon}` else "rbxassetid://4370345701",
        ScaleType = Enum.ScaleType.Fit,
    })

    Utility.new("TextLabel", {
        Name = "Title",
        Parent = info,
        AnchorPoint = Vector2.new(0, 0.5),
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 35, 0, 15),
        Size = UDim2.new(1, -35, 0, 25),
        Font = Enum.Font.GothamBold,
        Text = if name then tostring(name) else "Luminosity",
        TextColor3 = Color3.fromRGB(255, 255, 255),
        TextScaled = true,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    })

    Utility.new("TextLabel", {
        Name = "Header",
        Parent = info,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 0, 32),
        Size = UDim2.new(0, 125, 0, 15),
        Font = Enum.Font.Gotham,
        Text = if header then tostring(header) else "v1.0.0",
        TextColor3 = Color3.fromRGB(255, 255, 255),
        TextSize = 15,
        TextTransparency = 0.3,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    })

    local divider = Utility.new("Frame", {
        Name = "Divider",
        Parent = info,
        AnchorPoint = Vector2.new(0.5, 1),
        BackgroundColor3 = Color3.fromRGB(200, 200, 200),
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
        Position = UDim2.new(0.5, 0, 1, 0),
        Size = UDim2.new(1, 0, 0, 1),
    }) :: Frame
    Utility.new("UIGradient", {
        Parent = divider,
        Transparency = NumberSequence.new{
            NumberSequenceKeypoint.new(0, 0),
            NumberSequenceKeypoint.new(0.25, 0.1),
            NumberSequenceKeypoint.new(1, 1),
        },
    })

    Utility.new("UIPadding", {
        Parent = info,
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 10),
        PaddingTop = UDim.new(0, 20),
    })

    local ornaments = Utility.new("Folder", { Name = "Ornaments", Parent = sideBar }) :: Folder
    local shadow = Utility.new("Frame", {
        Name = "Shadow",
        Parent = ornaments,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 5, 0, 0),
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = 0,
    }) :: Frame
    for _, spec in {
        { "umbraShadow", 0.86 },
        { "penumbraShadow", 0.76 },
        { "ambientShadow", 0.75 },
    } do
        Utility.new("ImageLabel", {
            Name = spec[1],
            Parent = shadow,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 2, 1, 2),
            ZIndex = 0,
            Image = "rbxassetid://1316045217",
            ImageColor3 = Color3.fromRGB(0, 0, 0),
            ImageTransparency = spec[2],
            ScaleType = Enum.ScaleType.Slice,
            SliceCenter = Rect.new(10, 10, 118, 118),
        })
    end
    Utility.new("Frame", {
        Name = "Hider",
        Parent = ornaments,
        AnchorPoint = Vector2.new(1, 0.5),
        BackgroundColor3 = Color3.fromRGB(47, 49, 54),
        BorderSizePixel = 0,
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.new(0, 5, 1, 0),
    })

    Utility.new("UIListLayout", {
        Parent = sideBar,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
    })

    Utility.new("UISizeConstraint", {
        Parent = main,
        MaxSize = Vector2.new(1400, 950),
        MinSize = Vector2.new(300, 200),
    })

    local dragPro = Utility.CreateDrag(main, main, { TweenDuration = 0.15, TweenStyle = Enum.EasingStyle.Quad })
    local pageLayout = contents:FindFirstChildOfClass("UIPageLayout") :: UIPageLayout

    local wbConn = sideBar.MouseWheelBackward:Connect(function()
        pageLayout:Next()
    end)
    maid.Add(function() wbConn:Disconnect() end)
    local wfConn = sideBar.MouseWheelForward:Connect(function()
        pageLayout:Previous()
    end)
    maid.Add(function() wfConn:Disconnect() end)

    local window: any = {
        Title = if name then tostring(name) else "Luminosity",
        Header = if header then tostring(header) else "v1.0.0",
        Icon = icon or "4370345701",
        Toggled = true,
    }
    local sizeSave = UDim2.new(0, 700, 0, 500)

    function window.Toggle(self: any, value: boolean?)
        local target = if value ~= nil then value else not self.Toggled
        self.Toggled = target
        local absPos = main.AbsolutePosition
        local absSize = main.AbsoluteSize
        if target then
            main.Visible = true
            Utility.Tween(main, TweenInfo.new(0.25), { Size = sizeSave }):Yield()
            (main:FindFirstChildOfClass("UISizeConstraint") :: UISizeConstraint).MinSize = Vector2.new(300, 200)
            main.Position = UDim2.new(0, absPos.X, 0, absPos.Y)
        else
            sizeSave = main.Size
            main.Position = UDim2.new(0, absPos.X + absSize.X * 0.5, 0, absPos.Y + absSize.Y * 0.5)
            main.AnchorPoint = Vector2.new(0.5, 0.5)
            (main:FindFirstChildOfClass("UISizeConstraint") :: UISizeConstraint).MinSize = Vector2.new(0, 0)
            Utility.Tween(main, TweenInfo.new(0.5), { Size = UDim2.new(0, 0, 0, 0) }):Yield()
            main.Visible = false
        end
    end

    function window.Tab(self: any, title: string?, icon: string?)
        local tabFrame = Utility.new("ScrollingFrame", {
            Name = "Tab",
            Parent = contents,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -40, 1, -40),
            ScrollBarThickness = 0,
        }) :: ScrollingFrame
        Utility.new("UIListLayout", {
            Parent = tabFrame,
            HorizontalAlignment = Enum.HorizontalAlignment.Center,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 10),
        })

        local tabButton = Utility.new("Frame", {
            Name = "Button",
            Parent = sideBar,
            BackgroundColor3 = Luminosity.ColorScheme.Primary,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 40),
        }) :: Frame

        local iconLabel = Utility.new("ImageLabel", {
            Name = "Icon",
            Parent = tabButton,
            AnchorPoint = Vector2.new(0, 0.5),
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 15, 0.5, 0),
            Size = UDim2.new(0, 20, 0, 20),
            Image = if icon then `rbxassetid://{icon}` else "rbxassetid://6023426915",
            ImageTransparency = 0.3,
        }) :: ImageLabel

        local titleLabel = Utility.new("TextLabel", {
            Name = "Title",
            Parent = tabButton,
            AnchorPoint = Vector2.new(0, 0.5),
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 40, 0.5, 0),
            Size = UDim2.new(1, -50, 0, 19),
            Font = Enum.Font.Gotham,
            Text = if title then tostring(title) else "Tab",
            TextColor3 = Color3.fromRGB(255, 255, 255),
            TextSize = 15,
            TextTransparency = 0.3,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
        }) :: TextLabel

        local layout = tabFrame:FindFirstChildOfClass("UIListLayout") :: UIListLayout
        local canvasConn = layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
            tabFrame.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y)
        end)
        maid.Add(function() canvasConn:Disconnect() end)

        local tabClickConn = tabButton.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 then
                pageLayout:JumpTo(tabFrame)
                Utility.Wait()
                dragPro.Dragging = false
            end
        end)
        maid.Add(function() tabClickConn:Disconnect() end)

        local buttonTweens = {
            Focused = {
                Utility.Tween(tabButton, TweenInfo.new(0.25), { BackgroundTransparency = 0 }),
                Utility.Tween(titleLabel, TweenInfo.new(0.25), { TextTransparency = 0 }),
                Utility.Tween(iconLabel, TweenInfo.new(0.25), { ImageTransparency = 0 }),
            },
            Idle = {
                Utility.Tween(tabButton, TweenInfo.new(0.25), { BackgroundTransparency = 1 }),
                Utility.Tween(titleLabel, TweenInfo.new(0.25), { TextTransparency = 0.3 }),
                Utility.Tween(iconLabel, TweenInfo.new(0.25), { ImageTransparency = 0.3 }),
            },
            Selected = false,
        }

        local pageConn = pageLayout:GetPropertyChangedSignal("CurrentPage"):Connect(function()
            local focused = pageLayout.CurrentPage == tabFrame
            if focused and not buttonTweens.Selected then
                for _, tween in buttonTweens.Focused do tween:Play() end
            elseif not focused and buttonTweens.Selected then
                for _, tween in buttonTweens.Idle do tween:Play() end
            end
            buttonTweens.Selected = focused
        end)
        maid.Add(function() pageConn:Disconnect() end)

        local tab: any = {}

        function tab.Folder(title: string?, description: string?)
            local props: {[any]: any} = {}

            local base = Utility.new("ImageLabel", {
                Name = "Content",
                Parent = tabFrame,
                BackgroundTransparency = 1,
                ClipsDescendants = true,
                Size = UDim2.new(1, 0, 0, 40),
                Image = "rbxassetid://3570695787",
                ImageColor3 = Color3.fromRGB(64, 68, 75),
                ScaleType = Enum.ScaleType.Slice,
                SliceCenter = Rect.new(100, 100, 100, 100),
                SliceScale = 0.05,
            }) :: ImageLabel

            local fIcon = Utility.new("ImageLabel", {
                Name = "Icon",
                Parent = base,
                AnchorPoint = Vector2.new(0, 0.5),
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 0, 0, 10),
                Size = UDim2.new(0, 10, 0, 10),
                Image = "rbxassetid://6031625146",
                ImageTransparency = 0.3,
            }) :: ImageLabel

            local fTitle = Utility.new("TextLabel", {
                Name = "Title",
                Parent = base,
                AnchorPoint = Vector2.new(0, 0.5),
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 20, 0, 10),
                Size = UDim2.new(1, -50, 0, 20),
                Font = Enum.Font.Gotham,
                Text = if title then tostring(title) else "Folder",
                RichText = true,
                TextColor3 = Color3.fromRGB(255, 255, 255),
                TextSize = 15,
                TextTransparency = 0.3,
                TextXAlignment = Enum.TextXAlignment.Left,
            }) :: TextLabel

            local arrow = Utility.new("ImageLabel", {
                Name = "Arrow",
                Parent = base,
                AnchorPoint = Vector2.new(1, 0.5),
                BackgroundTransparency = 1,
                Position = UDim2.new(1, 0, 0, 10),
                Size = UDim2.new(0, 25, 0, 25),
                Image = "rbxassetid://6034818372",
                ImageTransparency = 0.3,
                ScaleType = Enum.ScaleType.Fit,
                SliceCenter = Rect.new(30, 30, 30, 30),
                SliceScale = 7,
            }) :: ImageLabel

            Utility.new("UIPadding", {
                Parent = base,
                PaddingBottom = UDim.new(0, 10),
                PaddingLeft = UDim.new(0, 10),
                PaddingRight = UDim.new(0, 10),
                PaddingTop = UDim.new(0, 10),
            })

            local fInfo = Utility.new("Frame", {
                Name = "Info",
                Parent = base,
                Active = true,
                AnchorPoint = Vector2.new(0.5, 0),
                BackgroundTransparency = 1,
                Position = UDim2.new(0.5, 0, 0, 30),
                Size = UDim2.new(1, 0, 0, 0),
            }) :: Frame

            local descText = description
                or "Lorem ipsum dolor sit amet, consectetur adipiscing elit. Cras justo urna, mattis et neque non."
            local desc = Utility.new("TextLabel", {
                Name = "Description",
                Parent = fInfo,
                BackgroundTransparency = 1,
                LayoutOrder = -5,
                Size = UDim2.new(1, 0, 0, 30),
                Font = Enum.Font.Gotham,
                Text = descText,
                RichText = true,
                TextColor3 = Color3.fromRGB(255, 255, 255),
                TextSize = 14,
                TextTransparency = 0.3,
                TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Top,
            }) :: TextLabel

            local fLayout = Utility.new("UIListLayout", {
                Parent = fInfo,
                Padding = UDim.new(0, 1),
                HorizontalAlignment = Enum.HorizontalAlignment.Center,
                SortOrder = Enum.SortOrder.LayoutOrder,
            }) :: UIListLayout

            desc.Size = UDim2.new(1, 0, 0, TextService:GetTextSize(desc.Text, 14, Enum.Font.Gotham, Vector2.new(desc.AbsoluteSize.X, math.huge)).Y + 5)

            local collapsed = true

            local tweens = {
                [true] = {
                    function()
                        Utility.Tween(base, TweenInfo.new(0.5), {
                            Size = UDim2.new(1, 0, 0, 45 + fLayout.AbsoluteContentSize.Y),
                        }):Play()
                        Utility.Wait(0.1)
                        fIcon.Image = "rbxassetid://6026681577"
                    end,
                    Utility.Tween(arrow, TweenInfo.new(0.5), { ImageTransparency = 0, Rotation = 180 }),
                    Utility.Tween(fTitle, TweenInfo.new(0.5), { TextTransparency = 0, TextColor3 = Luminosity.ColorScheme.Primary }),
                    Utility.Tween(fIcon, TweenInfo.new(0.5), { ImageTransparency = 0, ImageColor3 = Luminosity.ColorScheme.Primary }),
                },
                [false] = {
                    function()
                        Utility.Wait(0.1)
                        fIcon.Image = "rbxassetid://6031625146"
                    end,
                    Utility.Tween(base, TweenInfo.new(0.5), { Size = UDim2.new(1, 0, 0, 40) }),
                    Utility.Tween(arrow, TweenInfo.new(0.5), { ImageTransparency = 0.3, Rotation = 0 }),
                    Utility.Tween(fTitle, TweenInfo.new(0.5), { TextTransparency = 0.3, TextColor3 = Color3.fromRGB(255, 255, 255) }),
                    Utility.Tween(fIcon, TweenInfo.new(0.5), { ImageTransparency = 0.3, ImageColor3 = Color3.fromRGB(255, 255, 255) }),
                },
            }

            local fConn = base.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 then
                    for _, tween in tweens[collapsed] do
                        if typeof(tween) == "function" then
                            task.spawn(tween)
                        else
                            tween:Play()
                        end
                    end
                    collapsed = not collapsed
                    Utility.Wait()
                    dragPro.Dragging = false
                end
            end)
            maid.Add(function() fConn:Disconnect() end)

            local infoConn = fLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
                fInfo.Size = UDim2.new(1, 0, 0, fLayout.AbsoluteContentSize.Y + 5)
            end)
            maid.Add(function() infoConn:Disconnect() end)

            for k, v in CreateOptions(fInfo) do
                props[k] = v
            end

            return setmetatable({}, {
                __index = function(_, key) return props[key] end,
                __newindex = function(_, key, value)
                    if key == "Title" then
                        fTitle.Text = if value then tostring(value) else "Folder"
                    elseif key == "Description" then
                        desc.Text = if value then tostring(value)
                            else "Lorem ipsum dolor sit amet, consectetur adipiscing elit. Cras justo urna, mattis et neque non."
                        desc.Size = UDim2.new(1, 0, 0,
                            TextService:GetTextSize(desc.Text, 14, Enum.Font.Gotham,
                                Vector2.new(desc.AbsoluteSize.X, math.huge)).Y + 5)
                    end
                    props[key] = value
                end,
            }) :: any
        end

        function tab.Cheat(title: string?, description: string?, callback: ((boolean) -> ())?)
            local props: {[any]: any} = {
                Function = callback or function(_) end,
            }

            local base = Utility.new("ImageLabel", {
                Name = "Content",
                Parent = tabFrame,
                BackgroundTransparency = 1,
                ClipsDescendants = true,
                Size = UDim2.new(1, 0, 0, 40),
                Image = "rbxassetid://3570695787",
                ImageColor3 = Color3.fromRGB(64, 68, 75),
                ScaleType = Enum.ScaleType.Slice,
                SliceCenter = Rect.new(100, 100, 100, 100),
                SliceScale = 0.05,
            }) :: ImageLabel

            local cIcon = Utility.new("ImageLabel", {
                Name = "Icon",
                Parent = base,
                AnchorPoint = Vector2.new(0, 0.5),
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 0, 0, 10),
                Size = UDim2.new(0, 10, 0, 10),
                Image = "rbxassetid://6031625146",
                ImageTransparency = 0.3,
            }) :: ImageLabel

            local cTitle = Utility.new("TextLabel", {
                Name = "Title",
                Parent = base,
                AnchorPoint = Vector2.new(0, 0.5),
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 20, 0, 10),
                Size = UDim2.new(1, -50, 0, 20),
                Font = Enum.Font.Gotham,
                Text = if title then tostring(title) else "Cheat",
                RichText = true,
                TextColor3 = Color3.fromRGB(255, 255, 255),
                TextSize = 15,
                TextTransparency = 0.3,
                TextXAlignment = Enum.TextXAlignment.Left,
            }) :: TextLabel

            local switchBtn = Utility.new("ImageButton", {
                Name = "Switch",
                Parent = base,
                AutoButtonColor = false,
                AnchorPoint = Vector2.new(1, 0.5),
                BackgroundColor3 = Color3.fromRGB(100, 100, 100),
                Position = UDim2.new(1, -30, 0, 10),
                Size = UDim2.new(0, 30, 0, 15),
            }) :: ImageButton
            Utility.new("UICorner", { Parent = switchBtn, CornerRadius = UDim.new(1, 0) })
            local circle = Utility.new("Frame", {
                Name = "Circle",
                Parent = switchBtn,
                AnchorPoint = Vector2.new(0, 0.5),
                BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                Position = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.new(0, 14, 0, 14),
            }) :: Frame
            Utility.new("UICorner", { Parent = circle, CornerRadius = UDim.new(1, 0) })

            local cArrow = Utility.new("ImageLabel", {
                Name = "Arrow",
                Parent = base,
                AnchorPoint = Vector2.new(1, 0.5),
                BackgroundTransparency = 1,
                Position = UDim2.new(1, 0, 0, 10),
                Size = UDim2.new(0, 25, 0, 25),
                Image = "rbxassetid://6034818372",
                ImageTransparency = 0.3,
                ScaleType = Enum.ScaleType.Fit,
                SliceCenter = Rect.new(30, 30, 30, 30),
                SliceScale = 7,
            }) :: ImageLabel

            Utility.new("UIPadding", {
                Parent = base,
                PaddingBottom = UDim.new(0, 10),
                PaddingLeft = UDim.new(0, 10),
                PaddingRight = UDim.new(0, 10),
                PaddingTop = UDim.new(0, 10),
            })

            local cInfo = Utility.new("Frame", {
                Name = "Info",
                Parent = base,
                Active = true,
                AnchorPoint = Vector2.new(0.5, 0),
                BackgroundTransparency = 1,
                Position = UDim2.new(0.5, 0, 0, 30),
                Size = UDim2.new(1, 0, 0, 0),
            }) :: Frame

            local descText = description
                or "Lorem ipsum dolor sit amet, consectetur adipiscing elit. Cras justo urna, mattis et neque non."
            local cDesc = Utility.new("TextLabel", {
                Name = "Description",
                Parent = cInfo,
                BackgroundTransparency = 1,
                LayoutOrder = -5,
                Size = UDim2.new(1, 0, 0, 30),
                Font = Enum.Font.Gotham,
                Text = descText,
                RichText = true,
                TextColor3 = Color3.fromRGB(255, 255, 255),
                TextSize = 14,
                TextTransparency = 0.3,
                TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Top,
            }) :: TextLabel

            local cLayout = Utility.new("UIListLayout", {
                Parent = cInfo,
                Padding = UDim.new(0, 1),
                HorizontalAlignment = Enum.HorizontalAlignment.Center,
                SortOrder = Enum.SortOrder.LayoutOrder,
            }) :: UIListLayout

            cDesc.Size = UDim2.new(1, 0, 0, TextService:GetTextSize(cDesc.Text, 14, Enum.Font.Gotham, Vector2.new(cDesc.AbsoluteSize.X, math.huge)).Y + 5)

            local toggled = false
            local collapsed = true

            local folderTweens = {
                [true] = {
                    function()
                        Utility.Tween(base, TweenInfo.new(0.5), {
                            Size = UDim2.new(1, 0, 0, 45 + cLayout.AbsoluteContentSize.Y),
                        }):Play()
                        Utility.Wait(0.1)
                        cIcon.Image = "rbxassetid://6026681577"
                    end,
                    Utility.Tween(cArrow, TweenInfo.new(0.5), { ImageTransparency = 0, Rotation = 180 }),
                    Utility.Tween(cTitle, TweenInfo.new(0.5), { TextTransparency = 0, TextColor3 = Luminosity.ColorScheme.Primary }),
                    Utility.Tween(cIcon, TweenInfo.new(0.5), { ImageTransparency = 0, ImageColor3 = Luminosity.ColorScheme.Primary }),
                },
                [false] = {
                    function()
                        Utility.Wait(0.1)
                        cIcon.Image = "rbxassetid://6031625146"
                    end,
                    Utility.Tween(base, TweenInfo.new(0.5), { Size = UDim2.new(1, 0, 0, 40) }),
                    Utility.Tween(cArrow, TweenInfo.new(0.5), { ImageTransparency = 0.3, Rotation = 0 }),
                    Utility.Tween(cTitle, TweenInfo.new(0.5), { TextTransparency = 0.3, TextColor3 = Color3.fromRGB(255, 255, 255) }),
                    Utility.Tween(cIcon, TweenInfo.new(0.5), { ImageTransparency = 0.3, ImageColor3 = Color3.fromRGB(255, 255, 255) }),
                },
            }

            local switchTweens = {
                [true] = {
                    Utility.Tween(switchBtn, TweenInfo.new(0.5), { BackgroundColor3 = Luminosity.ColorScheme.Primary }),
                    Utility.Tween(circle, TweenInfo.new(0.25), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0) }),
                },
                [false] = {
                    Utility.Tween(switchBtn, TweenInfo.new(0.5), { BackgroundColor3 = Color3.fromRGB(100, 100, 100) }),
                    Utility.Tween(circle, TweenInfo.new(0.25), { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0) }),
                },
            }

            local expandConn = base.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 then
                    for _, tween in folderTweens[collapsed] do
                        if typeof(tween) == "function" then
                            task.spawn(tween)
                        else
                            tween:Play()
                        end
                    end
                    collapsed = not collapsed
                    Utility.Wait()
                    dragPro.Dragging = false
                end
            end)
            maid.Add(function() expandConn:Disconnect() end)

            local switchConn = switchBtn.MouseButton1Down:Connect(function()
                toggled = not toggled
                for _, tween in switchTweens[toggled] do tween:Play() end
                local ok, err = pcall(props.Function, toggled)
                if not ok and Luminosity.Settings.Debug then
                    warn(`[Luminosity] Cheat callback error: {err}`)
                end
            end)
            maid.Add(function() switchConn:Disconnect() end)

            local infoConn = cLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
                cInfo.Size = UDim2.new(1, 0, 0, cLayout.AbsoluteContentSize.Y + 5)
            end)
            maid.Add(function() infoConn:Disconnect() end)

            for k, v in CreateOptions(cInfo) do
                props[k] = v
            end

            return setmetatable({}, {
                __index = function(_, key)
                    if key == "Value" then return toggled end
                    return props[key]
                end,
                __newindex = function(_, key, value)
                    if key == "Title" then
                        cTitle.Text = if value then tostring(value) else "Cheat"
                    elseif key == "Description" then
                        cDesc.Text = if value then tostring(value)
                            else "Lorem ipsum dolor sit amet, consectetur adipiscing elit. Cras justo urna, mattis et neque non."
                        cDesc.Size = UDim2.new(1, 0, 0,
                            TextService:GetTextSize(cDesc.Text, 14, Enum.Font.Gotham,
                                Vector2.new(cDesc.AbsoluteSize.X, math.huge)).Y + 5)
                    elseif key == "Value" then
                        toggled = value
                        for _, tween in switchTweens[toggled] do tween:Play() end
                        local ok, err = pcall(props.Function, toggled)
                        if not ok and Luminosity.Settings.Debug then
                            warn(`[Luminosity] Cheat callback error: {err}`)
                        end
                    end
                    props[key] = value
                end,
            }) :: any
        end

        return setmetatable(tab, {
            __newindex = function(_, key, value)
                if key == "Title" then
                    titleLabel.Text = if value then tostring(value) else "Tab"
                elseif key == "Icon" then
                    iconLabel.Image = if value then `rbxassetid://{value}` else "rbxassetid://4370345701"
                end
            end,
        }) :: any
    end

    function window.Alert(self: any, title: string, message: string)
        local alert = Utility.new("Frame", {
            Name = "Alert",
            Parent = main,
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = Color3.fromRGB(40, 43, 48),
            BorderSizePixel = 0,
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 400, 0, 200),
            ZIndex = 100,
        }) :: Frame
        Utility.new("UICorner", { Parent = alert, CornerRadius = UDim.new(0, 8) })

        Utility.new("TextLabel", {
            Name = "Title",
            Parent = alert,
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 0, 0, 10),
            Size = UDim2.new(1, 0, 0, 30),
            Font = Enum.Font.GothamBold,
            Text = title,
            TextColor3 = Color3.fromRGB(255, 255, 255),
            TextSize = 18,
        })

        Utility.new("TextLabel", {
            Name = "Message",
            Parent = alert,
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 15, 0, 50),
            Size = UDim2.new(1, -30, 0, 100),
            Font = Enum.Font.Gotham,
            Text = message,
            TextColor3 = Color3.fromRGB(220, 220, 220),
            TextSize = 14,
            TextWrapped = true,
            TextYAlignment = Enum.TextYAlignment.Top,
        })

        local okBtn = Utility.new("TextButton", {
            Name = "OK",
            Parent = alert,
            AnchorPoint = Vector2.new(0.5, 1),
            BackgroundColor3 = Luminosity.ColorScheme.Primary,
            BorderSizePixel = 0,
            Position = UDim2.new(0.5, 0, 1, -15),
            Size = UDim2.new(0, 100, 0, 30),
            Font = Enum.Font.GothamBold,
            Text = "OK",
            TextColor3 = Color3.fromRGB(255, 255, 255),
            TextSize = 14,
        }) :: TextButton
        Utility.new("UICorner", { Parent = okBtn, CornerRadius = UDim.new(0, 4) })

        local c = okBtn.MouseButton1Down:Connect(function()
            alert:Destroy()
        end)
        maid.Add(function()
            if alert.Parent then alert:Destroy() end
            c:Disconnect()
        end)
    end

    return setmetatable(window, {
        __newindex = function(self, key, value)
            if key == "Title" then
                ((sideBar:FindFirstChild("Info") :: Frame):FindFirstChild("Title") :: TextLabel).Text =
                    if value then tostring(value) else "Luminosity"
            elseif key == "Header" then
                ((sideBar:FindFirstChild("Info") :: Frame):FindFirstChild("Header") :: TextLabel).Text =
                    if value then tostring(value) else "v1.0.0"
            elseif key == "Icon" then
                ((sideBar:FindFirstChild("Info") :: Frame):FindFirstChild("Logo") :: ImageLabel).Image =
                    if value then `rbxassetid://{value}` else "rbxassetid://4370345701"
            end
            rawset(self, key, value)
        end,
    }) :: any
end

return Luminosity