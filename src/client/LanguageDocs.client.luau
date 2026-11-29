-- Grow a Bot | standalone in-game language handbook
-- Add as src/client/LanguageDocs.client.luau (do NOT replace init.client.luau).
-- Read-only UI; no gameplay remotes, no editor modifications.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local player = Players.LocalPlayer

local function new(className, props, parent)
    local object = Instance.new(className)
    for property, value in pairs(props) do object[property] = value end
    object.Parent = parent
    return object
end

local function rounded(object, pixels)
    new("UICorner", {CornerRadius = UDim.new(0, pixels)}, object)
end

local gui = new("ScreenGui", {
    Name = "GrowABotLanguageDocs",
    ResetOnSpawn = false,
    DisplayOrder = 25,
    IgnoreGuiInset = false,
}, player:WaitForChild("PlayerGui"))

-- -- PLAYER DOCUMENTATION OVERLAY
-- This is a read-only in-game language guide. It does not touch the
-- editor's text, selection, Run/Stop, or server execution flow.
-- ==========================================
local docsPages = {
    {
        Name = "Start",
        Sections = {
            {"heading", "Welcome to Grow a Bot"},
            {"text", "Program your drone using a safe, Python-like language. It is a small custom language, not full Python or Luau."},
            {"heading", "Your first program"},
            {"code", 'robot.move_to(2, 2)\nrobot.plant("Carrot")\nrobot.wait(12)\nrobot.harvest()'},
            {"text", "RUN sends code to the server. STOP requests cancellation. SAVE / LOAD use slots 1-3. Green highlights show the running line; red highlights show errors."},
            {"heading", "Grid coordinates"},
            {"text", "Farms begin at 5 x 5 tiles (coordinates 0 through 4). Expand your farm in the shop to unlock higher coordinates. move_to uses tile coordinates, not Roblox world positions."},
            {"heading", "Editor shortcuts"},
            {"text", "Press Enter after ':' to indent automatically. Shift+Tab or UNINDENT removes indentation. Drag the editor by its title bar."},
        }
    },
    {
        Name = "Syntax",
        Sections = {
            {"heading", "Comments and variables"},
            {"code", '# A comment\ncrop = "Corn"\ncount = 3\nready = True'},
            {"text", "Assign using =. Values include numbers, quoted strings and True/False. Variables must be assigned before reading."},
            {"heading", "If / elif / else"},
            {"code", 'if robot.is_ready():\n    robot.harvest()\nelif robot.is_empty():\n    robot.plant("Carrot")\nelse:\n    robot.wait(1)'},
            {"heading", "For loops"},
            {"code", 'for x in range(3):\n    robot.move_to(x, 0)\n\nfor x in range(4, 0, -1):\n    robot.move_to(x, 1)'},
            {"text", "range(stop), range(start, stop), and range(start, stop, step) are supported. The stop value is excluded."},
            {"heading", "While loops"},
            {"code", 'x = 0\nwhile x < 3:\n    robot.move_to(x, 2)\n    x = x + 1'},
            {"heading", "Expressions"},
            {"text", "Arithmetic: + - * /\nComparison: == != < <= > >=\nBoolean: and or not\nGroup expressions using parentheses. Chained comparisons like 0 < x < 5 are not supported."},
            {"heading", "Indentation"},
            {"text", "Use spaces, not tabs. A colon introduces a block. Blank and comment-only lines are allowed."},
        }
    },
    {
        Name = "Robot API",
        Sections = {
            {"heading", "Built-in object: robot"},
            {"text", "robot is the only built-in gameplay object exposed to programs. Use the following methods exactly as written."},
            {"heading", "robot.move_to(x, z)"},
            {"text", "Move to a tile. x and z must be integer coordinates within your current unlocked farm size."},
            {"code", 'robot.move_to(2, 3)'},
            {"heading", "robot.plant(crop)"},
            {"text", 'Plant at the current tile. Supported crops: "Carrot", "Corn", "Pumpkin". The tile must be empty.'},
            {"code", 'robot.plant("Corn")'},
            {"heading", "robot.wait(seconds)"},
            {"text", "Pause execution. Each call allows 0-60 seconds; total wait per program is 120 seconds."},
            {"code", 'robot.wait(5)'},
            {"heading", "robot.harvest()"},
            {"text", "Harvest the crop under the drone, if it is ready."},
            {"code", 'robot.harvest()'},
            {"heading", "robot.is_empty()"},
            {"text", "Returns True when the current tile is empty. Use inside if / while or assign to a variable."},
            {"heading", "robot.is_ready()"},
            {"text", "Returns True when the crop under the drone is ready to harvest."},
            {"code", 'if robot.is_ready():\n    robot.harvest()'},
            {"text", "There is no farm object, drone.position property, print(), import, custom function definition or general Roblox API access."},
        }
    },
    {
        Name = "Examples",
        Sections = {
            {"heading", "Plant a row"},
            {"code", 'for x in range(3):\n    robot.move_to(x, 0)\n    if robot.is_empty():\n        robot.plant("Carrot")'},
            {"heading", "Plant a 3 x 3 patch"},
            {"code", 'for x in range(3):\n    for z in range(3):\n        robot.move_to(x, z)\n        if robot.is_empty():\n            robot.plant("Corn")'},
            {"heading", "Harvest ready crops"},
            {"code", 'for x in range(3):\n    for z in range(3):\n        robot.move_to(x, z)\n        if robot.is_ready():\n            robot.harvest()'},
            {"text", "Tip: Plant first, then run the harvest program after crops grow. All examples stay within the prototype instruction budget."},
        }
    },
    {
        Name = "Limits",
        Sections = {
            {"heading", "Execution safeguards"},
            {"text", "Source: 2,000 characters\nRobot commands: 100 per run\nInterpreter operations: 1,000\nLoop iterations: 20 per loop\nNested blocks: 8\nVariables: 50\nWait: 60 seconds per call, 120 total"},
            {"heading", "Common mistakes"},
            {"text", "Undefined variable: assign it first.\nUnknown robot method: check Robot API.\nPlant/harvest failed: inspect tile state.\nIndentation error: use spaces and ':' before a block.\nLoop limit: lower iteration count or update while variable."},
            {"heading", "Runtime behavior"},
            {"text", "Programs are tokenized and parsed, then run on the server by a restricted interpreter. STOP is cooperative; an ongoing action may finish first."},
            {"heading", "Save / Load"},
            {"text", "Choose slot 1, 2 or 3. Save/load behavior depends on the current server setup and configured DataStore access."},
        }
    },
}

-- Independent game HUD button: no longer attached to the code editor.
local docsButton = new("TextButton", {
    Name = "OpenDocumentation",
    AnchorPoint = Vector2.new(0, 0),
    Position = UDim2.fromOffset(16, 102),
    Size = UDim2.fromOffset(132, 42),
    BackgroundColor3 = Color3.fromRGB(37, 118, 92),
    BorderSizePixel = 0,
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    TextColor3 = Color3.fromRGB(239, 255, 249),
    Text = "?  HELP / DOCS",
    AutoButtonColor = true,
    ZIndex = 21,
}, gui)
rounded(docsButton, 10)
new("UIStroke", {Color = Color3.fromRGB(91, 180, 147), Transparency = 0.35, Thickness = 1}, docsButton)

local docsShadow = new("Frame", {
    Name = "DocumentationShadow",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, 6, 0.5, 9),
    Size = UDim2.fromOffset(650, 550),
    BackgroundColor3 = Color3.fromRGB(2, 5, 12),
    BackgroundTransparency = 0.45,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 24,
}, gui)
rounded(docsShadow, 15)

local docsOverlay = new("Frame", {
    Name = "DocumentationWindow",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(650, 550),
    BackgroundColor3 = Color3.fromRGB(18, 27, 39),
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 25,
}, gui)
rounded(docsOverlay, 13)
new("UIStroke", {
    Color = Color3.fromRGB(68, 95, 113),
    Thickness = 1,
    Transparency = 0.15,
}, docsOverlay)

local docsTitleDrag = new("TextButton", {
    Name = "DocumentationDragHandle",
    Position = UDim2.fromOffset(8, 5),
    Size = UDim2.new(1, -64, 0, 39),
    BackgroundTransparency = 1,
    Text = "",
    BorderSizePixel = 0,
    AutoButtonColor = false,
    Active = true,
    ZIndex = 26,
}, docsOverlay)
new("TextLabel", {
    Position = UDim2.fromOffset(17, 10),
    Size = UDim2.new(1, -95, 0, 26),
    BackgroundTransparency = 1,
    Text = "GROW A BOT  |  LANGUAGE HANDBOOK",
    Font = Enum.Font.GothamBold,
    TextSize = 17,
    TextColor3 = Color3.fromRGB(228, 240, 249),
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 27,
}, docsOverlay)
local docsClose = new("TextButton", {
    Name = "CloseDocs",
    Position = UDim2.new(1, -47, 0, 9),
    Size = UDim2.fromOffset(33, 28),
    BackgroundColor3 = Color3.fromRGB(65, 77, 93),
    BorderSizePixel = 0,
    Text = "X",
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    TextColor3 = Color3.fromRGB(255, 255, 255),
    ZIndex = 29,
}, docsOverlay)
rounded(docsClose, 6)

local docsTabs = new("Frame", {
    Position = UDim2.fromOffset(12, 52),
    Size = UDim2.new(1, -20, 0, 32),
    BackgroundTransparency = 1,
    ZIndex = 27,
}, docsOverlay)
local tabLayout = new("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    HorizontalAlignment = Enum.HorizontalAlignment.Center,
    Padding = UDim.new(0, 5),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, docsTabs)

local docsScroll = new("ScrollingFrame", {
    Name = "DocsContent",
    Position = UDim2.fromOffset(12, 94),
    Size = UDim2.new(1, -24, 1, -107),
    BackgroundColor3 = Color3.fromRGB(13, 21, 31),
    BorderSizePixel = 0,
    ScrollBarThickness = 5,
    ScrollBarImageColor3 = Color3.fromRGB(85, 125, 142),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    CanvasSize = UDim2.fromOffset(0, 0),
    ScrollingDirection = Enum.ScrollingDirection.Y,
    ZIndex = 27,
}, docsOverlay)
rounded(docsScroll, 6)
new("UIPadding", {
    PaddingLeft = UDim.new(0, 12),
    PaddingRight = UDim.new(0, 13),
    PaddingTop = UDim.new(0, 12),
    PaddingBottom = UDim.new(0, 12),
}, docsScroll)
new("UIListLayout", {
    Padding = UDim.new(0, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, docsScroll)

local tabButtons = {}
local activeDocsPage = 1
local docsParagraphColor = Color3.fromRGB(190, 205, 222)
local function drawDocsPage(index)
    activeDocsPage = index
    for _, child in ipairs(docsScroll:GetChildren()) do
        if child:IsA("TextLabel") or child:IsA("Frame") then
            child:Destroy()
        end
    end
    docsScroll.CanvasPosition = Vector2.zero
    for i, button in ipairs(tabButtons) do
        button.BackgroundColor3 = i == index
            and Color3.fromRGB(43, 120, 94)
            or Color3.fromRGB(43, 58, 77)
    end
    for order, section in ipairs(docsPages[index].Sections) do
        local kind, content = section[1], section[2]
        local isCode = kind == "code"
        local isHeading = kind == "heading"
        local label = new("TextLabel", {
            Name = "DocsEntry" .. order,
            LayoutOrder = order,
            Size = UDim2.new(1, -6, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = isCode and 0 or 1,
            BackgroundColor3 = Color3.fromRGB(30, 43, 58),
            BorderSizePixel = 0,
            Font = isCode and Enum.Font.Code or (isHeading and Enum.Font.GothamBold or Enum.Font.Gotham),
            TextSize = isHeading and 15 or (isCode and 13 or 13),
            TextColor3 = isCode and Color3.fromRGB(177, 233, 208)
                or (isHeading and Color3.fromRGB(240, 247, 252) or docsParagraphColor),
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
            TextWrapped = true,
            RichText = false,
            Text = (isCode and "  " or "") .. content .. (isCode and "\n" or ""),
            ZIndex = 28,
        }, docsScroll)
        if isCode then rounded(label, 5) end
    end
end

for index, page in ipairs(docsPages) do
    local button = new("TextButton", {
        Name = "Tab" .. page.Name:gsub("%s", ""),
        LayoutOrder = index,
        Size = UDim2.new(0, index == 3 and 96 or 78, 1, 0),
        BackgroundColor3 = Color3.fromRGB(43, 58, 77),
        BorderSizePixel = 0,
        Text = page.Name,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        TextColor3 = Color3.fromRGB(241, 247, 252),
        ZIndex = 28,
    }, docsTabs)
    rounded(button, 6)
    table.insert(tabButtons, button)
    button.MouseButton1Click:Connect(function()
        drawDocsPage(index)
    end)
end

-- Make the documentation window independently draggable (mouse and touch).
local docsDragging = false
local docsDragInput = nil
local docsDragStart = nil
local docsStartPosition = nil

local function syncDocsShadow()
    docsShadow.Position = docsOverlay.Position + UDim2.fromOffset(6, 9)
end
docsOverlay:GetPropertyChangedSignal("Position"):Connect(syncDocsShadow)
syncDocsShadow()

local function dragDocs(input)
    if not docsDragging or not docsStartPosition or not docsDragStart then return end
    local delta = input.Position - docsDragStart
    local camera = workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
    local x = docsStartPosition.X.Offset + docsStartPosition.X.Scale * viewport.X + delta.X
    local y = docsStartPosition.Y.Offset + docsStartPosition.Y.Scale * viewport.Y + delta.Y
    local width = docsOverlay.AbsoluteSize.X
    local height = docsOverlay.AbsoluteSize.Y
    -- Keep the title bar reachable, even on a smaller viewport.
    x = math.clamp(x, -width / 2 + 100, viewport.X + width / 2 - 100)
    y = math.clamp(y, height / 2, viewport.Y + height / 2 - 46)
    docsOverlay.Position = UDim2.fromOffset(x, y)
end

docsTitleDrag.InputBegan:Connect(function(input)
    if input.UserInputType ~= Enum.UserInputType.MouseButton1
        and input.UserInputType ~= Enum.UserInputType.Touch then return end
    docsDragging = true
    docsDragInput = input
    docsDragStart = input.Position
    docsStartPosition = docsOverlay.Position
end)

UserInputService.InputChanged:Connect(function(input)
    if not docsDragging then return end
    if docsDragInput and docsDragInput.UserInputType == Enum.UserInputType.Touch then
        if input == docsDragInput then dragDocs(input) end
    elseif input.UserInputType == Enum.UserInputType.MouseMovement then
        dragDocs(input)
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if not docsDragging then return end
    if input == docsDragInput or (
        docsDragInput and docsDragInput.UserInputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseButton1
    ) then
        docsDragging = false
        docsDragInput = nil
        docsDragStart = nil
        docsStartPosition = nil
    end
end)

local function setDocsVisible(visible)
    docsOverlay.Visible = visible
    docsShadow.Visible = visible
    if visible then
        -- Independent reference window; does not alter editor focus or code.
        drawDocsPage(activeDocsPage)
    end
end

docsButton.MouseButton1Click:Connect(function()
    setDocsVisible(not docsOverlay.Visible)
end)
docsClose.MouseButton1Click:Connect(function()
    setDocsVisible(false)
end)

-- React dock: reuse the existing documentation visibility handler.
docsButton:GetAttributeChangedSignal("DockToggleRequest"):Connect(function()
    setDocsVisible(not docsOverlay.Visible)
end)
