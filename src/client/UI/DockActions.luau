-- Bridge between the new React dock and the current (non-React) windows.
-- No network requests and no gameplay logic are performed here.
local Players = game:GetService("Players")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local Actions = {}
local function editorCommand(verb, botId)
    local event=playerGui:FindFirstChild("BotEditorCommand")
    if not event or not event:IsA("BindableEvent") then
        return false,"Bot editors are still loading"
    end
    event:Fire(verb,botId or 1)
    return true
end


local LEGACY_BUTTONS = {
    GrowABotGridOverlay = "GridToggle",
    GrowABotLanguageDocs = "OpenDocumentation",
    GrowABotFarmExpansionShop = "OpenFarmShop",
    RobotUpgradeHUD = "OpenRobotUpgrades",
    GrowABotTutorial = "TutorialHelp",
}

local function find(guiName, descendantName)
    local gui = playerGui:FindFirstChild(guiName)
    return gui and gui:FindFirstChild(descendantName, true) or nil
end

function Actions.HideOldLaunchButtons()
    for guiName, buttonName in pairs(LEGACY_BUTTONS) do
        local button = find(guiName, buttonName)
        if button and button:IsA("GuiObject") then
            button.Visible = false
        end
    end
end

function Actions.Start()
    Actions.HideOldLaunchButtons()
    playerGui.ChildAdded:Connect(function()
        task.defer(Actions.HideOldLaunchButtons)
    end)
    -- Older UI scripts may create the launcher after its ScreenGui.
    task.spawn(function()
        for _ = 1, 24 do
            Actions.HideOldLaunchButtons()
            task.wait(0.5)
        end
    end)
end

function Actions.Toggle(kind)
    if kind == "grid" then
        local button = find("GrowABotGridOverlay", "GridToggle")
        if not button then return false, "Coordinate overlay not loaded" end
        button:SetAttribute("DockToggleRequest", (button:GetAttribute("DockToggleRequest") or 0) + 1)
        return true
    elseif kind == "docs" then
        local panel = find("GrowABotLanguageDocs", "DocumentationWindow")
        local shadow = find("GrowABotLanguageDocs", "DocumentationShadow")
        if not panel then return false, "Documentation window not loaded" end
        local launcher = find("GrowABotLanguageDocs", "OpenDocumentation")
        if launcher then
            launcher:SetAttribute("DockToggleRequest", (launcher:GetAttribute("DockToggleRequest") or 0) + 1)
        else
            local opened = not panel.Visible
            panel.Visible = opened
            if shadow then shadow.Visible = opened end
        end
        return true
    elseif kind == "farm" then
        local panel = find("GrowABotFarmExpansionShop", "ExpansionWindow")
        if not panel then return false, "Farm expansion shop not loaded" end
        local launcher = find("GrowABotFarmExpansionShop", "OpenFarmShop")
        if launcher then
            launcher:SetAttribute("DockToggleRequest", (launcher:GetAttribute("DockToggleRequest") or 0) + 1)
        else
            panel.Visible = not panel.Visible
        end
        return true
    elseif kind == "upgrades" then
        local panel = find("RobotUpgradeHUD", "Shop")
        if not panel then return false, "Robot upgrades shop not loaded" end
        local launcher = find("RobotUpgradeHUD", "OpenRobotUpgrades")
        if launcher then
            launcher:SetAttribute("DockToggleRequest", (launcher:GetAttribute("DockToggleRequest") or 0) + 1)
        else
            panel.Visible = not panel.Visible
        end
        return true
    elseif kind == "editor" then
        return editorCommand("toggle",1)
    elseif kind == "tutorial" then
        local panel = find("GrowABotTutorial", "TutorialPanel")
        if not panel then return false, "Tutorial not loaded" end
        local launcher = find("GrowABotTutorial", "TutorialHelp")
        if launcher then
            launcher:SetAttribute("DockToggleRequest", (launcher:GetAttribute("DockToggleRequest") or 0) + 1)
        else
            panel.Visible = not panel.Visible
        end
        return true
    end
    return false, "Unsupported dock action"
end

function Actions.OpenEditor()
    return editorCommand("open",1)
end
function Actions.OpenBot(botId)
    return editorCommand("open",botId)
end
function Actions.ToggleBot(botId)
    return editorCommand("toggle",botId)
end
function Actions.EditorIsOpen()
    local gui=playerGui:FindFirstChild("RobotEditor_Bot1")
    return gui~=nil and gui.Enabled
end


-- UI-only window management. No bot state or running program is changed.
local function editorWindows()
    local result = {}
    for _, child in ipairs(playerGui:GetChildren()) do
        if child:IsA("ScreenGui") then
            local id = tonumber(child.Name:match("^RobotEditor_Bot(%d+)$"))
            if id then
                local panel = child:FindFirstChildWhichIsA("Frame")
                if panel then table.insert(result, {id=id, gui=child, panel=panel}) end
            end
        end
    end
    table.sort(result, function(x,y) return x.id < y.id end)
    return result
end

function Actions.ArrangeEditors()
    local visible = {}
    for _, entry in ipairs(editorWindows()) do
        if entry.gui.Enabled then table.insert(visible, entry) end
    end
    if #visible == 0 then return false, "Open a bot editor first" end
    local camera = workspace.CurrentCamera
    if not camera then return false, "Camera not ready" end
    local viewport = camera.ViewportSize
    local usableWidth = math.max(320, viewport.X - 32)
    local usableHeight = math.max(280, viewport.Y - 115) -- reserve the dock
    local gap = 12
    local count = #visible
    -- We scale the actual editor panel rather than altering its internal layout.
    local panelWidth, panelHeight = 500, 535
    local scale = math.min(1, (usableWidth - (count-1)*gap)/(count*panelWidth), usableHeight/panelHeight)
    scale = math.max(0.45, scale)
    local totalWidth = count*panelWidth*scale + (count-1)*gap
    local left = math.max(8, (viewport.X-totalWidth)/2)
    local top = math.max(10, (usableHeight-panelHeight*scale)/2)
    for index, entry in ipairs(visible) do
        local panel = entry.panel
        local uiScale = panel:FindFirstChild("GrowABotWindowScale")
        if not uiScale then
            uiScale = Instance.new("UIScale")
            uiScale.Name = "GrowABotWindowScale"
            uiScale.Parent = panel
        end
        uiScale.Scale = scale
        panel.AnchorPoint = Vector2.new(0, 0)
        panel.Position = UDim2.fromOffset(math.floor(left+(index-1)*(panelWidth*scale+gap)), math.floor(top))
    end
    return true
end

function Actions.FocusBot(botId)
    if type(botId) ~= "number" then return false, "Invalid bot" end
    local ok, msg = Actions.OpenBot(botId)
    if not ok then return false, msg end
    -- Defer to let the editor launcher create the requested GUI first.
    task.defer(function()
        for _, entry in ipairs(editorWindows()) do
            entry.gui.Enabled = entry.id == botId
        end
    end)
    return true
end

function Actions.VisibleEditorCount()
    local count = 0
    for _, entry in ipairs(editorWindows()) do
        if entry.gui.Enabled then count += 1 end
    end
    return count
end

return Actions
