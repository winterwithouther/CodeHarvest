-- Grow a Bot: multi-bot editor launcher.
-- The reusable code editor is a ModuleScript child of this LocalScript
-- under the Rojo mapping src/client/init.client.luau -> Client.
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local BotEditorFactory = require(script:WaitForChild("BotEditorFactory"))

-- Other client UI scripts ask this launcher to open or close a specific bot editor.
local command = playerGui:FindFirstChild("BotEditorCommand")
if not command then
    command = Instance.new("BindableEvent")
    command.Name = "BotEditorCommand"
    command.Parent = playerGui
end

local windows = {}

local function ensure(botId)
    if windows[botId] then
        return windows[botId]
    end

    local gui = BotEditorFactory(botId)
    windows[botId] = gui
    gui.Enabled = (botId == 1)
    return gui
end

local function validId(botId)
    local data = player:FindFirstChild("FarmData")
    local count = data and data:FindFirstChild("BotCount")
    return type(botId) == "number"
        and botId % 1 == 0
        and botId >= 1
        and botId <= (count and count.Value or 1)
end

command.Event:Connect(function(action, botId)
    if not validId(botId) then
        return
    end

    local gui = ensure(botId)
    if action == "open" then
        gui.Enabled = true
    elseif action == "close" then
        gui.Enabled = false
    elseif action == "toggle" then
        gui.Enabled = not gui.Enabled
    end
end)

-- Always create the starter bot's editor.
ensure(1)

-- Create additional editors when the player's bot count is replicated.
task.spawn(function()
    local data = player:WaitForChild("FarmData", 30)
    local count = data and data:WaitForChild("BotCount", 30)
    if not count then
        warn("[BotEditor] FarmData.BotCount unavailable; only Bot 01 editor initialized")
        return
    end

    local function syncEditors()
        for botId = 2, count.Value do
            ensure(botId)
        end
    end

    syncEditors()
    count:GetPropertyChangedSignal("Value"):Connect(syncEditors)
end)
 