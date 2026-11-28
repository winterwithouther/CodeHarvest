-- Grow a Bot | Economy HUD (Phase 5.1)
-- Standalone client display. The server owns the local player FarmData.FarmCoins.
-- Add to src/client alongside init.client.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local farmCoins = Players.LocalPlayer:WaitForChild("FarmData"):WaitForChild("FarmCoins")

local screen = Instance.new("ScreenGui")
screen.Name = "GrowABotEconomyHUD"
screen.ResetOnSpawn = false
screen.DisplayOrder = 12
screen.Parent = playerGui

local panel = Instance.new("Frame")
panel.Name = "CoinCounter"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Position = UDim2.new(1, -16, 0, 12)
panel.Size = UDim2.fromOffset(176, 45)
panel.BackgroundColor3 = Color3.fromRGB(23, 31, 45)
panel.BackgroundTransparency = 0.08
panel.BorderSizePixel = 0
panel.Parent = screen

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = panel

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(85, 106, 128)
stroke.Thickness = 1
stroke.Transparency = 0.3
stroke.Parent = panel

local scale = Instance.new("UIScale")
scale.Scale = 1
scale.Parent = panel

local icon = Instance.new("TextLabel")
icon.Name = "CoinIcon"
icon.Size = UDim2.fromOffset(35, 45)
icon.Position = UDim2.fromOffset(9, 0)
icon.BackgroundTransparency = 1
icon.Font = Enum.Font.GothamBold
icon.TextSize = 25
icon.TextColor3 = Color3.fromRGB(255, 208, 80)
icon.Text = "$"
icon.Parent = panel

local count = Instance.new("TextLabel")
count.Name = "CoinValue"
count.Position = UDim2.fromOffset(47, 0)
count.Size = UDim2.new(1, -58, 1, 0)
count.BackgroundTransparency = 1
count.Font = Enum.Font.GothamBold
count.TextSize = 21
count.TextColor3 = Color3.fromRGB(246, 240, 210)
count.TextXAlignment = Enum.TextXAlignment.Right
count.Text = tostring(farmCoins.Value)
count.Parent = panel

local lastAmount = farmCoins.Value
local pulse = nil
local function update()
    local amount = farmCoins.Value
    count.Text = tostring(amount)
    if pulse then pulse:Cancel() end
    scale.Scale = amount > lastAmount and 1.12 or 1
    pulse = TweenService:Create(scale,
        TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
        {Scale = 1})
    pulse:Play()
    lastAmount = amount
end

farmCoins:GetPropertyChangedSignal("Value"):Connect(update)
print("[GrowABot] Economy HUD ready")
