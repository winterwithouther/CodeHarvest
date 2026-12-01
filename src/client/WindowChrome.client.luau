-- Grow a Bot | optional, additive panel chrome
-- Styles legacy windows without taking control of their visibility, position, or size.
-- Complements WindowPolish.client.luau, if it is already installed.
local Players = game:GetService("Players")
local guiRoot = Players.LocalPlayer:WaitForChild("PlayerGui")

local WINDOW_OWNERS = {
    DocumentationWindow = "GrowABotLanguageDocs",
    ExpansionWindow = "GrowABotFarmExpansionShop",
    Shop = "RobotUpgradeHUD",
    TutorialPanel = "GrowABotTutorial",
}
local seen = setmetatable({}, {__mode = "k"})
local borderColor = Color3.fromRGB(91, 122, 141)

local function isTargetPanel(inst)
    if not inst:IsA("GuiObject") or not WINDOW_OWNERS[inst.Name] then
        return false
    end
    local owner = inst:FindFirstAncestorOfClass("ScreenGui")
    return owner ~= nil and owner.Name == WINDOW_OWNERS[inst.Name]
end

local function addPanelChrome(panel)
    if seen[panel] or not isTargetPanel(panel) then return end
    seen[panel] = true

    if not panel:FindFirstChildOfClass("UICorner") then
        local corner = Instance.new("UICorner")
        corner.Name = "GrowABotChromeCorner"
        corner.CornerRadius = UDim.new(0, 12)
        corner.Parent = panel
    end

    if not panel:FindFirstChildOfClass("UIStroke") then
        local outline = Instance.new("UIStroke")
        outline.Name = "GrowABotChromeOutline"
        outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        outline.Color = borderColor
        outline.Thickness = 1
        outline.Transparency = 0.45
        outline.Parent = panel
    end
end

local function inspect(inst)
    if isTargetPanel(inst) then
        addPanelChrome(inst)
    end
end

for _, inst in ipairs(guiRoot:GetDescendants()) do
    inspect(inst)
end
guiRoot.DescendantAdded:Connect(inspect)
