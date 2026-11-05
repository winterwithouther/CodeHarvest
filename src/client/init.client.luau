
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("RunRobotProgram")

local gui = Instance.new("ScreenGui")
gui.Name = "RobotEditor"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(380, 400)
frame.Position = UDim2.new(1, -400, 0.5, -200)
frame.BackgroundColor3 = Color3.fromRGB(25, 30, 45)
frame.Parent = gui

Instance.new("UICorner", frame).CornerRadius =
    UDim.new(0, 12)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -20, 0, 45)
title.Position = UDim2.fromOffset(10, 8)
title.BackgroundTransparency = 1
title.Text = "GROW A BOT | CODE EDITOR"
title.TextColor3 = Color3.new(1, 1, 1)
title.TextSize = 20
title.Font = Enum.Font.GothamBold
title.Parent = frame

local editor = Instance.new("TextBox")
editor.Size = UDim2.new(1, -20, 0, 265)
editor.Position = UDim2.fromOffset(10, 60)
editor.BackgroundColor3 = Color3.fromRGB(15, 20, 30)
editor.TextColor3 = Color3.fromRGB(150, 230, 180)
editor.Font = Enum.Font.Code
editor.TextSize = 16
editor.TextXAlignment = Enum.TextXAlignment.Left
editor.TextYAlignment = Enum.TextYAlignment.Top
editor.MultiLine = true
editor.TextWrapped = false
editor.ClearTextOnFocus = false
editor.TextEditable = true

editor.Text = table.concat({
    'robot.move_to(2, 3)',
    'robot.plant("Carrot")',
    'robot.wait(12)',
    'robot.harvest()',
    '',
    'robot.move_to(1, 1)',
    'robot.plant("Corn")',
    'robot.wait(22)',
    'robot.harvest()',
}, "\n")


editor.Parent = frame

local runButton = Instance.new("TextButton")
runButton.Size = UDim2.fromOffset(140, 42)
runButton.Position = UDim2.fromOffset(10, 338)
runButton.BackgroundColor3 = Color3.fromRGB(45, 145, 85)
runButton.Text = "RUN PROGRAM"
runButton.TextColor3 = Color3.new(1, 1, 1)
runButton.Font = Enum.Font.GothamBold
runButton.TextSize = 14
runButton.Parent = frame

Instance.new("UICorner", runButton).CornerRadius =
    UDim.new(0, 8)

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -165, 0, 42)
status.Position = UDim2.fromOffset(160, 338)
status.BackgroundTransparency = 1
status.Text = "Ready"
status.TextColor3 = Color3.new(1, 1, 1)
status.TextSize = 13
status.TextWrapped = true
status.Parent = frame

runButton.MouseButton1Click:Connect(function()
    status.Text = "Submitting..."
    remote:FireServer(editor.Text)
end)

local harvestCounter = Instance.new("TextLabel")
harvestCounter.Name = "HarvestCounter"
harvestCounter.Size = UDim2.fromOffset(180, 30)
harvestCounter.Position = UDim2.fromOffset(10, 5)
harvestCounter.BackgroundTransparency = 1
harvestCounter.Text = "Harvested: 0"
harvestCounter.TextColor3 = Color3.fromRGB(255, 215, 100)
harvestCounter.TextSize = 16
harvestCounter.Font = Enum.Font.GothamBold
harvestCounter.TextXAlignment = Enum.TextXAlignment.Left
harvestCounter.Parent = gui

remote.OnClientEvent:Connect(function(message)
    if type(message) == "table" then
        if message.Type == "HarvestUpdate" then
            harvestCounter.Text = "Harvested: " .. message.Count
        end
    else
        status.Text = tostring(message)
    end
end)

