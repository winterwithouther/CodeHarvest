-- Grow a Bot | React Luau HUD (Phase 6 incremental migration)
-- Only the dock / bot selector are rendered with React for now.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(packages:WaitForChild("React"))
local ReactRoblox = require(packages:WaitForChild("ReactRoblox"))
local Actions = require(script.Parent:WaitForChild("UI"):WaitForChild("DockActions"))
Actions.Start()

local E = React.createElement
local COLORS = {
    dark = Color3.fromRGB(18, 27, 39),
    cell = Color3.fromRGB(32, 46, 62),
    hover = Color3.fromRGB(50, 70, 84),
    accent = Color3.fromRGB(61, 168, 119),
    ink = Color3.fromRGB(236, 245, 252),
    muted = Color3.fromRGB(160, 183, 199),
    stroke = Color3.fromRGB(77, 103, 120),
}

local function rounded(radius)
    return E("UICorner", { CornerRadius = UDim.new(0, radius) })
end

-- Vector icons drawn entirely with UI Frames: no uploaded image assets or button text.
local function stroke(x, y, w, h, radius, color)
    return E("Frame", {
        BackgroundColor3 = color or COLORS.ink,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(w, h),
    }, { Corner = rounded(radius or 2) })
end

local function symbol(kind)
    local strokes = {}
    if kind == "editor" then
        strokes = {stroke(6,5,19,3), stroke(6,11,13,3), stroke(6,17,19,3), stroke(6,23,11,3)}
    elseif kind == "bots" then
        strokes = {stroke(6,8,20,17,5), stroke(15,3,2,7), stroke(10,14,4,4,2,COLORS.accent), stroke(19,14,4,4,2,COLORS.accent),stroke(12,22,9,2)}
    elseif kind == "grid" then
        for x=0,1 do for y=0,1 do
            table.insert(strokes, stroke(6+x*11,6+y*11,9,9,2))
        end end
    elseif kind == "docs" then
        strokes = {stroke(5,6,10,20,2),stroke(17,6,10,20,2),stroke(15,5,2,23,1,COLORS.accent)}
    elseif kind == "farm" then
        strokes = {stroke(14,4,4,24,2,COLORS.accent),stroke(6,14,20,4,2),stroke(8,9,8,3,2),stroke(18,9,8,3,2)}
    elseif kind == "upgrades" then
        strokes = {stroke(7,6,8,12,2),stroke(17,14,8,12,2),stroke(12,14,9,4,2,COLORS.accent)}
    elseif kind == "tutorial" then
        strokes = {stroke(10,5,12,4,2),stroke(19,8,5,8,2),stroke(14,14,8,4,2),stroke(14,21,4,4,2,COLORS.accent)}
    end
    local children = {}
    for i, item in ipairs(strokes) do children["Mark"..i] = item end
    return E("Frame", {
        Size = UDim2.fromOffset(32, 32),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
    }, children)
end

local BUTTONS = {
    { id="bots", name="My Bots" },
    { id="editor", name="Code Editor" },
    { id="grid", name="Show Grid" },
    { id="docs", name="Help / Documentation" },
    { id="farm", name="Expand Farm" },
    { id="upgrades", name="Robot Upgrades" },
    { id="tutorial", name="Tutorial" },
}

-- Reusable small UI treatments; the dock still owns all button behavior.
local function buttonChrome(radius)
    return {
        Corner = rounded(radius),
        Stroke = E("UIStroke", {Color = COLORS.stroke, Transparency = 0.68, Thickness = 1}),
    }
end

local function App()
    local botMenuOpen, setBotMenuOpen = React.useState(false)
    local hover, setHover = React.useState(nil)
    local feedback, setFeedback = React.useState(nil)
    local botCount, setBotCount = React.useState(1)
    local buying, setBuying = React.useState(false)
    local compact, setCompact = React.useState(false)
    local menuRef = React.useRef(nil)
    local menuScaleRef = React.useRef(nil)

    React.useEffect(function()
        local frame = menuRef.current
        local scale = menuScaleRef.current
        if not frame or not scale then return end
        frame.GroupTransparency = 1
        scale.Scale = 0.94
        local fade = TweenService:Create(frame, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {GroupTransparency=0})
        local pop = TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale=1})
        fade:Play()
        pop:Play()
        return function() fade:Cancel(); pop:Cancel() end
    end, {botMenuOpen})
    React.useEffect(function()
        local alive=true
        local connection
        task.spawn(function()
            local data=Players.LocalPlayer:WaitForChild("FarmData",30)
            local count=data and data:WaitForChild("BotCount",30)
            if count and alive then
                setBotCount(count.Value)
                connection=count:GetPropertyChangedSignal("Value"):Connect(function()
                    setBotCount(count.Value)
                end)
            end
        end)
        return function()
            alive=false
            if connection then connection:Disconnect() end
        end
    end,{})
    local buttons = {}

    for i, b in ipairs(BUTTONS) do
        local kind = b.id
        buttons["Button"..i] = E("TextButton", {
            Name = "Dock_" .. kind,
            LayoutOrder = i,
            Size = UDim2.fromOffset(compact and 40 or 48, compact and 40 or 48),
            BackgroundColor3 = hover == kind and COLORS.hover or (kind == "bots" and botMenuOpen and COLORS.hover or COLORS.cell),
            Text = "", -- icon-only
            AutoButtonColor = true,
            BorderSizePixel = 0,
            [React.Event.Activated] = function()
                setFeedback(nil)
                if kind == "bots" then
                    setBotMenuOpen(function(open) return not open end)
                else
                    local ok, msg = Actions.Toggle(kind)
                    if not ok then setFeedback(msg) end
                end
            end,
            [React.Event.MouseEnter] = function() setHover(kind) end,
            [React.Event.MouseLeave] = function() setHover(function(old) if old == kind then return nil end return old end) end,
        }, {
            Rounded = rounded(10),
            Stroke = E("UIStroke", {Color = kind == "bots" and botMenuOpen and COLORS.accent or COLORS.stroke,
                Transparency = hover == kind and 0.3 or 0.7, Thickness = 1}),
            Icon = symbol(kind),
        })
    end

    local botRows={}
    for id=1,botCount do
        local botId=id
        botRows["Bot"..id]=E("TextButton",{
            Name="Bot"..id, LayoutOrder=id*2-1,
            Size=UDim2.new(1,-24,0,38), BackgroundColor3=COLORS.cell,
            BorderSizePixel=0, Text=string.format("BOT %02d    OPEN EDITOR",id),
            Font=Enum.Font.GothamBold,TextSize=12,TextColor3=COLORS.ink,
            [React.Event.Activated]=function()
                local ok,msg=Actions.OpenBot(botId)
                if not ok then setFeedback(msg) end
                setBotMenuOpen(false)
            end,
        },buttonChrome(8))
        botRows["Focus"..id]=E("TextButton",{
            Name="FocusBot"..id, LayoutOrder=id*2,
            Size=UDim2.new(1,-24,0,28), BackgroundColor3=COLORS.dark,
            BorderSizePixel=0, Text=string.format("FOCUS BOT %02d",id),
            Font=Enum.Font.GothamMedium,TextSize=11,TextColor3=COLORS.muted,
            [React.Event.Activated]=function()
                local ok,msg=Actions.FocusBot(botId)
                if not ok then setFeedback(msg) end
                setBotMenuOpen(false)
            end,
        },buttonChrome(7))
    end
    botRows.Arrange=E("TextButton",{
        Name="ArrangeWindows", LayoutOrder=30,
        Size=UDim2.new(1,-24,0,34), BackgroundColor3=COLORS.cell,
        BorderSizePixel=0, Text="ARRANGE OPEN EDITORS",
        Font=Enum.Font.GothamBold, TextSize=11, TextColor3=COLORS.ink,
        [React.Event.Activated]=function()
            local ok,msg=Actions.ArrangeEditors()
            if not ok then setFeedback(msg) end
            setBotMenuOpen(false)
        end,
    },buttonChrome(8))
    if botCount<3 then
        local price=botCount==1 and 500 or 1250
        botRows.Purchase=E("TextButton",{
            Name="BuyBot",LayoutOrder=29, Size=UDim2.new(1,-24,0,38),
            BackgroundColor3=COLORS.accent, BorderSizePixel=0,
            Text=buying and "PURCHASING..." or ("UNLOCK NEXT BOT  •  "..price.." COINS"),
            TextColor3=COLORS.ink,TextSize=11,Font=Enum.Font.GothamBold,
            [React.Event.Activated]=function()
                if buying then return end
                setBuying(true)
                task.spawn(function()
                    local remote=ReplicatedStorage:WaitForChild("PurchaseBot",10)
                    if not remote then setFeedback("Bot shop unavailable");setBuying(false);return end
                    local ok,result=pcall(function() return remote:InvokeServer() end)
                    if not ok then setFeedback("Purchase request failed")
                    elseif type(result)=="table" then
                        setFeedback(result.Message)
                        if result.Success then setBotCount(result.BotId) end
                    end
                    setBuying(false)
                end)
            end,
        },buttonChrome(8))
    end
    return E(React.Fragment, nil, {
        Dock = E("Frame", {
            Name = "Dock",
            AnchorPoint = Vector2.new(0.5, 1),
            Position = UDim2.new(0.5, 0, 1, -14),
            Size = UDim2.fromOffset(compact and 340 or 396, compact and 58 or 66),
            BackgroundColor3 = COLORS.dark,
            BorderSizePixel = 0,
        }, {
            Corner = rounded(16),
            Stroke = E("UIStroke", { Color = COLORS.stroke, Transparency = 0.32, Thickness = 1 }),
            Gradient = E("UIGradient", {Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 36, 49)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 25, 37)),
            }), Rotation = 90}),
            Padding = E("UIPadding", {
                PaddingLeft = UDim.new(0, 11), PaddingRight = UDim.new(0, 11),
                PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9),
            }),
            Layout = E("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                HorizontalAlignment = Enum.HorizontalAlignment.Center,
                VerticalAlignment = Enum.VerticalAlignment.Center,
                Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder,
            }),
            Buttons = E(React.Fragment, nil, buttons),
        }),
        CompactToggle = E("TextButton", {
            Name="CompactDock", AnchorPoint=Vector2.new(0,1),
            Position=UDim2.new(0.5, (compact and 178 or 206),1,-25),
            Size=UDim2.fromOffset(25,27), BackgroundColor3=COLORS.cell,
            BorderSizePixel=0, Text=compact and "+" or "−",
            Font=Enum.Font.GothamBold, TextSize=17, TextColor3=COLORS.muted,
            [React.Event.Activated]=function() setCompact(function(v) return not v end) end,
        },buttonChrome(7)),
        Tooltip = hover and E("TextLabel", {
            Name = "Tooltip", Text = BUTTONS[({bots=1,editor=2,grid=3,docs=4,farm=5,upgrades=6,tutorial=7})[hover]].name,
            AnchorPoint = Vector2.new(0.5,1), Position = UDim2.new(0.5,0,1,-88),
            Size = UDim2.fromOffset(190, 29), BackgroundColor3 = COLORS.dark,
            TextColor3 = COLORS.ink, TextSize = 13, Font = Enum.Font.GothamMedium,
            BorderSizePixel = 0,
        }, { Corner = rounded(8) }) or nil,
        Feedback = feedback and E("TextLabel", {
            Name = "DockFeedback", Text = feedback,
            AnchorPoint = Vector2.new(0.5,1), Position = UDim2.new(0.5,0,1,-126),
            Size = UDim2.fromOffset(320, 30), BackgroundColor3 = COLORS.dark,
            TextColor3 = Color3.fromRGB(255, 185, 160), TextSize = 12, Font = Enum.Font.Gotham,
            BorderSizePixel = 0,
        }, { Corner = rounded(8) }) or nil,
        BotMenu = botMenuOpen and E("CanvasGroup", {
            Name="BotManager",AnchorPoint=Vector2.new(0.5,1),
            ref=menuRef,
            Position=UDim2.new(0.5,0,1,-88),
            Size=UDim2.fromOffset(298,103+botCount*73+(botCount<3 and 43 or 0)),
            BackgroundColor3=COLORS.dark,BorderSizePixel=0,
        },{
            Corner=rounded(14),
            Scale=E("UIScale",{ref=menuScaleRef}),
            Stroke=E("UIStroke",{Color=COLORS.stroke,Transparency=0.35}),
            Title=E("TextLabel",{
                Position=UDim2.fromOffset(12,7),Size=UDim2.new(1,-24,0,27),
                BackgroundTransparency=1,Text="MY BOTS  ("..botCount.."/3)",
                Font=Enum.Font.GothamBold,TextColor3=COLORS.ink,TextSize=14,
                TextXAlignment=Enum.TextXAlignment.Left,
            }),
            Content=E("Frame",{
                Position=UDim2.fromOffset(0,40),Size=UDim2.new(1,0,1,-46),
                BackgroundTransparency=1,
            },{
                Padding=E("UIPadding",{PaddingLeft=UDim.new(0,12),PaddingRight=UDim.new(0,12)}),
                Layout=E("UIListLayout",{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder}),
                Rows=E(React.Fragment,nil,botRows),
            }),
        }) or nil,
    })
end

local gui = Instance.new("ScreenGui")
gui.Name = "GrowABotReactDock"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 60
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local root = ReactRoblox.createRoot(gui)
root:render(E(App))
