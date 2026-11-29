-- Grow a Bot | Tile Surface Coordinates
-- Replace the previous GridCoordinates.client.luau with this LocalScript.
-- Extra-large bold white coordinates fill the tile face without a background panel.
-- Works with newly added farm tiles without a fixed grid-size limit.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local FARM_FOLDER_NAME = "FarmGrid"
local farmRoot = Workspace:WaitForChild("PlayerFarms")
local ownerFolder = farmRoot:WaitForChild("Farm_" .. tostring(player.UserId))
local ROBOT_NAME = "FarmRobot"
local TILE_NAME_PATTERN = "^Tile_(-?%d+)_(-?%d+)$"
local INITIAL_VISIBLE = false

local gui = Instance.new("ScreenGui")
gui.Name = "GrowABotGridOverlay"
gui.ResetOnSpawn = false
gui.DisplayOrder = 15
gui.Parent = playerGui

local button = Instance.new("TextButton")
button.Name = "GridToggle"
button.Size = UDim2.fromOffset(148, 34)
button.Position = UDim2.fromOffset(10, 90)
button.BackgroundColor3 = Color3.fromRGB(30, 42, 57)
button.BorderSizePixel = 0
button.TextColor3 = Color3.fromRGB(225, 240, 249)
button.Font = Enum.Font.GothamBold
button.TextSize = 12
button.Text = "GRID: OFF"
button.Parent = gui

local buttonCorner = Instance.new("UICorner")
buttonCorner.CornerRadius = UDim.new(0, 8)
buttonCorner.Parent = button

local buttonStroke = Instance.new("UIStroke")
buttonStroke.Color = Color3.fromRGB(92, 117, 137)
buttonStroke.Transparency = 0.35
buttonStroke.Parent = button

local positionBadge = Instance.new("TextLabel")
positionBadge.Name = "RobotCoordinates"
positionBadge.Size = UDim2.fromOffset(170, 28)
positionBadge.Position = UDim2.fromOffset(10, 130)
positionBadge.BackgroundColor3 = Color3.fromRGB(20, 29, 40)
positionBadge.BackgroundTransparency = 0.15
positionBadge.BorderSizePixel = 0
positionBadge.TextColor3 = Color3.fromRGB(174, 234, 202)
positionBadge.Font = Enum.Font.Code
positionBadge.TextSize = 14
positionBadge.Text = "Robot: [--, --]"
positionBadge.Visible = false
positionBadge.Parent = gui

local badgeCorner = Instance.new("UICorner")
badgeCorner.CornerRadius = UDim.new(0, 7)
badgeCorner.Parent = positionBadge

local visible = INITIAL_VISIBLE
local surfaces = {} -- [BasePart] = SurfaceGui
local tilesByCoord = {} -- ["x,z"] = BasePart

local function coordKey(x, z)
    return tostring(x) .. "," .. tostring(z)
end

local function readCoordinates(part)
    if not part:IsA("BasePart") then
        return nil, nil
    end

    local x = part:GetAttribute("GridX")
    local z = part:GetAttribute("GridZ")

    if type(x) ~= "number" or type(z) ~= "number" then
        local sx, sz = part.Name:match(TILE_NAME_PATTERN)
        x, z = tonumber(sx), tonumber(sz)
    end

    if type(x) ~= "number" or type(z) ~= "number" then
        return nil, nil
    end
    if x % 1 ~= 0 or z % 1 ~= 0 then
        return nil, nil
    end

    return x, z
end

local function isFarmTile(part)
    local farm = ownerFolder:FindFirstChild(FARM_FOLDER_NAME)
    return farm ~= nil and part:IsA("BasePart") and part:IsDescendantOf(farm)
end

local function makeTileSurface(part, x, z)
    -- Flat labels are sized to the physical tile, not to the camera.
    -- As the camera zooms out, the text shrinks along with the farm tile.
    local existing = part:FindFirstChild("CoordinateSurface")
    if existing then
        existing:Destroy()
    end

    local surface = Instance.new("SurfaceGui")
    surface.Name = "CoordinateSurface"
    surface.Face = Enum.NormalId.Top
    surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
    surface.PixelsPerStud = 96
    surface.AlwaysOnTop = false
    surface.LightInfluence = 0
    surface.Enabled = visible
    surface.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    surface.Parent = part

    local label = Instance.new("TextLabel")
    label.Name = "CoordinateText"
    label.Position = UDim2.fromScale(0, 0)
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.BorderSizePixel = 0
    label.Text = string.format("[%d, %d]", x, z)
    label.Font = Enum.Font.GothamBlack
    label.TextColor3 = Color3.fromRGB(255, 255, 255)
    label.TextStrokeColor3 = Color3.fromRGB(20, 20, 20)
    label.TextStrokeTransparency = 0.65
    label.TextScaled = false
    label.TextWrapped = false
    label.TextXAlignment = Enum.TextXAlignment.Center
    label.TextYAlignment = Enum.TextYAlignment.Center

    -- Use the largest real text size that will fit on this tile.
    -- Avoid TextScaled and UITextSizeConstraint; those made text tiny
    -- on some SurfaceGui configurations in Roblox Studio.
    local maxWidth = part.Size.X * surface.PixelsPerStud * 0.96
    local maxHeight = part.Size.Z * surface.PixelsPerStud * 0.96
    local low, high, best = 1, 1000, 1

    while low <= high do
        local size = math.floor((low + high) / 2)
        local bounds = TextService:GetTextSize(
            label.Text,
            size,
            label.Font,
            Vector2.new(10000, 10000)
        )
        if bounds.X <= maxWidth and bounds.Y <= maxHeight then
            best = size
            low = size + 1
        else
            high = size - 1
        end
    end

    label.TextSize = best
    label.Parent = surface
    return surface
end

local function registerPart(part)
    if surfaces[part] or not isFarmTile(part) then
        return
    end

    local x, z = readCoordinates(part)
    if x == nil then
        return
    end

    surfaces[part] = makeTileSurface(part, x, z)
    tilesByCoord[coordKey(x, z)] = part
end

local function unregisterPart(part)
    local surface = surfaces[part]
    if not surface then
        return
    end

    surfaces[part] = nil
    surface:Destroy()

    local x, z = readCoordinates(part)
    if x ~= nil then
        local key = coordKey(x, z)
        if tilesByCoord[key] == part then
            tilesByCoord[key] = nil
        end
    end
end

local function scanFarm()
    local farm = ownerFolder:FindFirstChild(FARM_FOLDER_NAME)
    if not farm then
        return
    end

    for _, descendant in ipairs(farm:GetDescendants()) do
        registerPart(descendant)
    end
end

local function refreshVisibility()
    button.Text = visible and "GRID: ON" or "GRID: OFF"
    button.BackgroundColor3 = visible
        and Color3.fromRGB(33, 118, 82)
        or Color3.fromRGB(30, 42, 57)
    positionBadge.Visible = visible

    for part, surface in pairs(surfaces) do
        if part.Parent ~= nil then
            surface.Enabled = visible
        else
            unregisterPart(part)
        end
    end
end

button.MouseButton1Click:Connect(function()
    visible = not visible
    if visible then
        scanFarm()
    end
    refreshVisibility()
end)

ownerFolder.DescendantAdded:Connect(function(descendant)
    if descendant:IsA("BasePart") then
        registerPart(descendant)
    elseif descendant.Name == FARM_FOLDER_NAME then
        task.defer(scanFarm)
    end
end)

ownerFolder.DescendantRemoving:Connect(function(descendant)
    if surfaces[descendant] then
        unregisterPart(descendant)
    end
end)

-- Optional fixed-screen readout for the drone's current position.
-- Find the nearest known tile, including any tiles added as the farm expands.
local refreshAccumulator = 0
RunService.Heartbeat:Connect(function(dt)
    if not visible then
        return
    end

    refreshAccumulator += dt
    if refreshAccumulator < 0.15 then
        return
    end
    refreshAccumulator = 0

    local robot = ownerFolder:FindFirstChild(ROBOT_NAME)
    if not robot then
        positionBadge.Text = "Robot: [--, --]"
        return
    end

    local robotPos
    if robot:IsA("Model") then
        robotPos = robot:GetPivot().Position
    elseif robot:IsA("BasePart") then
        robotPos = robot.Position
    else
        positionBadge.Text = "Robot: [--, --]"
        return
    end

    local bestX, bestZ, bestDistance = nil, nil, math.huge
    for part in pairs(surfaces) do
        if part.Parent ~= nil then
            local dx = robotPos.X - part.Position.X
            local dz = robotPos.Z - part.Position.Z
            local distance = dx * dx + dz * dz
            if distance < bestDistance then
                local x, z = readCoordinates(part)
                if x ~= nil then
                    bestDistance, bestX, bestZ = distance, x, z
                end
            end
        end
    end

    if bestX ~= nil then
        positionBadge.Text = string.format("Robot: [%d, %d]", bestX, bestZ)
    else
        positionBadge.Text = "Robot: [--, --]"
    end
end)

scanFarm()
refreshVisibility()
print("[GrowABot] Tile surface coordinate overlay ready")

-- React dock: toggle the actual grid rendering, not only the button.
button:GetAttributeChangedSignal("DockToggleRequest"):Connect(function()
    visible = not visible
    if visible then
        scanFarm()
    end
    refreshVisibility()
end)
