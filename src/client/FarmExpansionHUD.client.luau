-- Grow a Bot | Farm Expansion Shop
-- Standalone client UI. The server owns prices, currency and grid changes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local farmData = Players.LocalPlayer:WaitForChild("FarmData")
local coins = farmData:WaitForChild("FarmCoins")
local farmSize = farmData:WaitForChild("FarmSize")
local purchaseRemote = ReplicatedStorage:WaitForChild("PurchaseFarmExpansion")

local TIERS = {
    {Size = 5, Cost = 0},
    {Size = 7, Cost = 250},
    {Size = 10, Cost = 750},
    {Size = 15, Cost = 2000},
}

local function new(class, props, parent)
    local obj = Instance.new(class)
    for key, value in pairs(props) do
        obj[key] = value
    end
    obj.Parent = parent
    return obj
end

local function corner(obj, radius)
    new("UICorner", {CornerRadius = UDim.new(0, radius)}, obj)
end

local gui = new("ScreenGui", {
    Name = "GrowABotFarmExpansionShop",
    ResetOnSpawn = false,
    DisplayOrder = 18,
    IgnoreGuiInset = false,
}, playerGui)

-- Placed below the separate GRID control on the left edge.
local openButton = new("TextButton", {
    Name = "OpenFarmShop",
    Size = UDim2.fromOffset(170, 38),
    Position = UDim2.fromOffset(10, 176),
    BackgroundColor3 = Color3.fromRGB(34, 112, 86),
    BorderSizePixel = 0,
    Text = "EXPAND FARM",
    TextSize = 13,
    Font = Enum.Font.GothamBold,
    TextColor3 = Color3.fromRGB(245, 255, 250),
    AutoButtonColor = true,
}, gui)
corner(openButton, 9)
new("UIStroke", {Color = Color3.fromRGB(105, 183, 150), Transparency = 0.4}, openButton)

local panel = new("Frame", {
    Name = "ExpansionWindow",
    Size = UDim2.fromOffset(394, 344),
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    BackgroundColor3 = Color3.fromRGB(23, 31, 45),
    BorderSizePixel = 0,
    Visible = false,
}, gui)
corner(panel, 12)
new("UIStroke", {
    Color = Color3.fromRGB(85, 111, 132),
    Thickness = 1,
    Transparency = 0.22,
}, panel)

new("TextLabel", {
    Name = "Title",
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(20, 12),
    Size = UDim2.new(1, -85, 0, 36),
    Text = "FARM EXPANSION",
    Font = Enum.Font.GothamBold,
    TextSize = 20,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextColor3 = Color3.fromRGB(239, 249, 255),
}, panel)

local closeButton = new("TextButton", {
    Name = "Close",
    Position = UDim2.new(1, -49, 0, 13),
    Size = UDim2.fromOffset(32, 32),
    Text = "X",
    TextSize = 16,
    Font = Enum.Font.GothamBold,
    TextColor3 = Color3.fromRGB(238, 243, 250),
    BackgroundColor3 = Color3.fromRGB(62, 72, 89),
    BorderSizePixel = 0,
}, panel)
corner(closeButton, 7)

local function label(name, top, height, textSize, color)
    return new("TextLabel", {
        Name = name,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(20, top),
        Size = UDim2.new(1, -40, 0, height),
        Font = Enum.Font.Gotham,
        TextSize = textSize,
        TextColor3 = color,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true,
    }, panel)
end

local balanceLabel = label("Balance", 64, 28, 16, Color3.fromRGB(244, 214, 122))
local currentLabel = label("CurrentSize", 108, 30, 16, Color3.fromRGB(224, 237, 249))
local nextLabel = label("NextSize", 149, 30, 16, Color3.fromRGB(224, 237, 249))
local costLabel = label("Cost", 190, 30, 16, Color3.fromRGB(244, 214, 122))

local purchaseButton = new("TextButton", {
    Name = "Purchase",
    Position = UDim2.fromOffset(20, 234),
    Size = UDim2.new(1, -40, 0, 44),
    BackgroundColor3 = Color3.fromRGB(38, 138, 96),
    BorderSizePixel = 0,
    Font = Enum.Font.GothamBold,
    Text = "PURCHASE EXPANSION",
    TextSize = 14,
    TextColor3 = Color3.fromRGB(255, 255, 255),
}, panel)
corner(purchaseButton, 8)

local messageLabel = label("Message", 288, 42, 12, Color3.fromRGB(161, 180, 197))
messageLabel.Text = "Grow your farm by harvesting and selling crops."

local pending = false
local function nextTierFor(size)
    for index, tier in ipairs(TIERS) do
        if tier.Size == size then
            return TIERS[index + 1]
        end
    end
    return nil
end

local function refresh()
    local size = farmSize.Value
    local balance = coins.Value
    local tier = nextTierFor(size)
    balanceLabel.Text = string.format("Your coins: %d", balance)
    currentLabel.Text = string.format("Current farm: %d x %d (%d tiles)", size, size, size * size)

    if not tier then
        nextLabel.Text = "Next expansion: MAX LEVEL"
        costLabel.Text = "All expansion tiers unlocked"
        purchaseButton.Text = "MAXIMUM FARM SIZE"
        purchaseButton.BackgroundColor3 = Color3.fromRGB(69, 81, 94)
        purchaseButton.Active = false
        purchaseButton.AutoButtonColor = false
        return
    end

    nextLabel.Text = string.format("Next farm: %d x %d (%d tiles)", tier.Size, tier.Size, tier.Size * tier.Size)
    costLabel.Text = string.format("Price: %d coins", tier.Cost)
    if pending then
        purchaseButton.Text = "PURCHASING..."
        purchaseButton.BackgroundColor3 = Color3.fromRGB(69, 81, 94)
        purchaseButton.Active = false
    elseif balance < tier.Cost then
        purchaseButton.Text = string.format("NEED %d MORE COINS", tier.Cost - balance)
        purchaseButton.BackgroundColor3 = Color3.fromRGB(80, 91, 104)
        purchaseButton.Active = true -- server still validates; click shows feedback
    else
        purchaseButton.Text = "PURCHASE EXPANSION"
        purchaseButton.BackgroundColor3 = Color3.fromRGB(38, 138, 96)
        purchaseButton.Active = true
    end
end

local function setOpen(open)
    panel.Visible = open
    if open then
        panel.Position = UDim2.fromScale(0.5, 0.52)
        TweenService:Create(panel, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Position = UDim2.fromScale(0.5, 0.5)
        }):Play()
        refresh()
    end
end

openButton.MouseButton1Click:Connect(function()
    setOpen(not panel.Visible)
end)
closeButton.MouseButton1Click:Connect(function()
    setOpen(false)
end)

purchaseButton.MouseButton1Click:Connect(function()
    if pending then return end
    if not nextTierFor(farmSize.Value) then return end
    pending = true
    messageLabel.Text = "Checking purchase with server..."
    messageLabel.TextColor3 = Color3.fromRGB(161, 180, 197)
    refresh()

    task.spawn(function()
        local reachedServer, result = pcall(function()
            return purchaseRemote:InvokeServer("purchase")
        end)
        pending = false
        if not reachedServer then
            messageLabel.Text = "Could not contact the farm server."
            messageLabel.TextColor3 = Color3.fromRGB(255, 150, 157)
        elseif type(result) ~= "table" then
            messageLabel.Text = "Unexpected purchase response."
            messageLabel.TextColor3 = Color3.fromRGB(255, 150, 157)
        else
            messageLabel.Text = tostring(result.Message or "Purchase finished.")
            messageLabel.TextColor3 = result.Success
                and Color3.fromRGB(126, 231, 166)
                or Color3.fromRGB(255, 171, 158)
        end
        refresh()
    end)
end)

coins:GetPropertyChangedSignal("Value"):Connect(refresh)
farmSize:GetPropertyChangedSignal("Value"):Connect(refresh)
refresh()
print("[GrowABot] Farm expansion shop ready")

-- React dock: open and close through the same handler as the legacy button.
openButton:GetAttributeChangedSignal("DockToggleRequest"):Connect(function()
    setOpen(not panel.Visible)
end)
