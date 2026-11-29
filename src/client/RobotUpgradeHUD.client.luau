-- Grow a Bot: per-player robot upgrades shop.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("RobotUpgradeConfig"))
local buyRemote = ReplicatedStorage:WaitForChild("PurchaseRobotUpgrade")
local farmData = player:WaitForChild("FarmData")
local coins = farmData:WaitForChild("FarmCoins")
local movement = farmData:WaitForChild("MovementLevel")
local farming = farmData:WaitForChild("FarmingLevel")

local gui = Instance.new("ScreenGui")
gui.Name = "RobotUpgradeHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius)
    c.Parent = parent
end
local function label(parent, text, height, size, bold)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, 0, 0, height)
    l.BackgroundTransparency = 1
    l.Text = text
    l.TextColor3 = Color3.fromRGB(238, 242, 250)
    l.TextSize = size
    l.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Parent = parent
    return l
end

local openButton = Instance.new("TextButton")
openButton.Name = "OpenRobotUpgrades"
openButton.AnchorPoint = Vector2.new(1, 1)
openButton.Position = UDim2.new(1, -18, 1, -80)
openButton.Size = UDim2.fromOffset(160, 42)
openButton.BackgroundColor3 = Color3.fromRGB(43, 100, 135)
openButton.TextColor3 = Color3.new(1, 1, 1)
openButton.Text = "ROBOT UPGRADES"
openButton.Font = Enum.Font.GothamBold
openButton.TextSize = 13
openButton.Parent = gui
corner(openButton, 10)

local panel = Instance.new("Frame")
panel.Name = "Shop"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.new(0.92, 0, 0, 385)
panel.BackgroundColor3 = Color3.fromRGB(24, 30, 42)
panel.BorderSizePixel = 0
panel.Visible = false
panel.Parent = gui
corner(panel, 14)
local maxSize = Instance.new("UISizeConstraint")
maxSize.MaxSize = Vector2.new(420, 385)
maxSize.Parent = panel

local padding = Instance.new("UIPadding")
padding.PaddingLeft = UDim.new(0, 18)
padding.PaddingRight = UDim.new(0, 18)
padding.PaddingTop = UDim.new(0, 14)
padding.PaddingBottom = UDim.new(0, 12)
padding.Parent = panel

local title = label(panel, "ROBOT UPGRADES", 28, 20, true)
local close = Instance.new("TextButton")
close.Name = "Close"
close.AnchorPoint = Vector2.new(1, 0)
close.Position = UDim2.new(1, 0, 0, 0)
close.Size = UDim2.fromOffset(30, 30)
close.BackgroundColor3 = Color3.fromRGB(61, 68, 85)
close.Text = "X"
close.TextColor3 = Color3.new(1, 1, 1)
close.Font = Enum.Font.GothamBold
close.TextSize = 14
close.Parent = panel
corner(close, 7)

local balance = label(panel, "Coins: ...", 26, 15, false)
balance.Position = UDim2.fromOffset(0, 35)

local rows = {}
local pending = false
local status = label(panel, "", 36, 13, false)
status.Position = UDim2.new(0, 0, 1, -42)
status.TextWrapped = true
status.TextColor3 = Color3.fromRGB(171, 202, 220)

local function makeRow(upgradeName, y)
    local frame = Instance.new("Frame")
    frame.Name = upgradeName
    frame.Position = UDim2.fromOffset(0, y)
    frame.Size = UDim2.new(1, 0, 0, 108)
    frame.BackgroundColor3 = Color3.fromRGB(37, 45, 61)
    frame.BorderSizePixel = 0
    frame.Parent = panel
    corner(frame, 10)
    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 12)
    pad.PaddingRight = UDim.new(0, 12)
    pad.PaddingTop = UDim.new(0, 8)
    pad.Parent = frame

    local name = label(frame, upgradeName == "Movement" and "Movement speed" or "Farming speed", 24, 16, true)
    local description = label(frame, "Loading...", 20, 12, false)
    description.Position = UDim2.fromOffset(0, 25)
    description.TextColor3 = Color3.fromRGB(188, 202, 221)
    local button = Instance.new("TextButton")
    button.AnchorPoint = Vector2.new(1, 0)
    button.Position = UDim2.new(1, 0, 0, 55)
    button.Size = UDim2.fromOffset(150, 34)
    button.BackgroundColor3 = Color3.fromRGB(43, 125, 93)
    button.TextColor3 = Color3.new(1, 1, 1)
    button.TextSize = 13
    button.Font = Enum.Font.GothamBold
    button.Parent = frame
    corner(button, 8)
    rows[upgradeName] = {button = button, description = description}
    button.Activated:Connect(function()
        if pending then return end
        pending = true
        status.Text = "Processing purchase..."
        local success, result = pcall(function()
            return buyRemote:InvokeServer(upgradeName)
        end)
        if success and type(result) == "table" then
            status.Text = tostring(result.Message or "Purchase processed.")
        else
            status.Text = "Purchase failed. Check server Output."
        end
        pending = false
        -- Value changes from the server will refresh the shop automatically.
    end)
end

makeRow("Movement", 75)
makeRow("Farming", 195)

local function refresh()
    balance.Text = "Coins: " .. tostring(coins.Value)
    for _, name in ipairs({"Movement", "Farming"}) do
        local levels = config[name]
        local current = name == "Movement" and movement.Value or farming.Value
        local nextTier = levels[current + 2]
        local row = rows[name]
        local detail
        if name == "Movement" then
            local currentTier = levels[current + 1]
            detail = string.format("Level %d · %.0f%% movement speed", current, (currentTier.SpeedMultiplier or 1) * 100)
        else
            local currentTier = levels[current + 1]
            detail = string.format("Level %d · %.0f%% action time", current, (currentTier.ActionMultiplier or 1) * 100)
        end
        row.description.Text = detail
        row.button.Text = nextTier and ("BUY · " .. nextTier.Price .. " coins") or "MAX LEVEL"
        row.button.Active = nextTier ~= nil
        row.button.AutoButtonColor = nextTier ~= nil
        row.button.BackgroundColor3 = nextTier and Color3.fromRGB(43, 125, 93) or Color3.fromRGB(76, 83, 96)
    end
end

openButton.Activated:Connect(function()
    panel.Visible = not panel.Visible
end)
close.Activated:Connect(function() panel.Visible = false end)
coins:GetPropertyChangedSignal("Value"):Connect(refresh)
movement:GetPropertyChangedSignal("Value"):Connect(refresh)
farming:GetPropertyChangedSignal("Value"):Connect(refresh)
refresh()

-- React dock: refresh shop data before showing it.
openButton:GetAttributeChangedSignal("DockToggleRequest"):Connect(function()
    panel.Visible = not panel.Visible
    if panel.Visible then
        refresh()
    end
end)
