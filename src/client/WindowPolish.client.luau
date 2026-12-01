-- Grow a Bot | visual-only legacy-window transitions. React dock/editor logic unchanged.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local guiRoot = Players.LocalPlayer:WaitForChild("PlayerGui")

-- Only known legacy panels: do not animate React-managed instances, text editor,
-- draggable position or ScreenGui.Enabled (which may be controlled by other code).
local WINDOWS = {
    DocumentationWindow = true,
    ExpansionWindow = true,
    Shop = true,
    TutorialPanel = true,
}
local attached = setmetatable({}, {__mode="k"})
local HOVER_DURATION = 0.12

local function animateWindow(panel)
    if attached[panel] or not panel:IsA("GuiObject") or not WINDOWS[panel.Name] then return end
    if not panel:FindFirstAncestorOfClass("ScreenGui") then return end
    -- "Shop" is intentionally restricted to the robot-upgrade ScreenGui.
    if panel.Name == "Shop" then
        local gui = panel:FindFirstAncestorOfClass("ScreenGui")
        if not gui or gui.Name ~= "RobotUpgradeHUD" then return end
    end
    attached[panel] = true
    local scale = panel:FindFirstChild("GrowABotOpenScale")
    if not scale then
        scale = Instance.new("UIScale")
        scale.Name = "GrowABotOpenScale"
        scale.Scale = 1
        scale.Parent = panel
    end
    local currentTween
    local function open()
        if currentTween then currentTween:Cancel() end
        scale.Scale = 0.94
        currentTween = TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale=1})
        currentTween:Play()
    end
    panel:GetPropertyChangedSignal("Visible"):Connect(function()
        if panel.Visible then open() end
    end)
    if panel.Visible then open() end
end

local function enhanceButton(button)
    if attached[button] or not button:IsA("GuiButton") then return end
    local panel = button:FindFirstAncestorWhichIsA("GuiObject")
    if not panel or not WINDOWS[panel.Name] then return end
    -- Don't alter button positions/sizes; the existing layouts own those.
    attached[button] = true
    local base = button.BackgroundColor3
    local tween
    local function shift(color)
        if tween then tween:Cancel() end
        tween = TweenService:Create(button, TweenInfo.new(HOVER_DURATION), {BackgroundColor3=color})
        tween:Play()
    end
    button.MouseEnter:Connect(function()
        if button.Active then shift(base:Lerp(Color3.new(1,1,1), 0.13)) end
    end)
    button.MouseLeave:Connect(function() shift(base) end)
    button.Activated:Connect(function()
        -- Subtle click flash only; original event handlers remain intact.
        shift(base:Lerp(Color3.new(1,1,1), 0.23))
        task.delay(0.13, function()
            if button.Parent then shift(base) end
        end)
    end)
end

local function inspect(inst)
    if inst:IsA("GuiObject") then
        animateWindow(inst)
        if inst:IsA("GuiButton") then enhanceButton(inst) end
    end
end

for _, item in ipairs(guiRoot:GetDescendants()) do inspect(item) end
guiRoot.DescendantAdded:Connect(inspect)
