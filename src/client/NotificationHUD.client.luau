-- Grow a Bot | Phase 6: React Luau notification HUD
-- Additive client-only UI. All currency and purchase values come from server-owned FarmData.
-- Does not award coins, modify upgrades, or run gameplay actions.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(packages:WaitForChild("React"))
local ReactRoblox = require(packages:WaitForChild("ReactRoblox"))
local E = React.createElement

local COLORS = {
    background = Color3.fromRGB(18, 27, 39),
    border = Color3.fromRGB(77, 103, 125),
    text = Color3.fromRGB(237, 246, 251),
    muted = Color3.fromRGB(177, 196, 209),
    success = Color3.fromRGB(66, 189, 127),
    reward = Color3.fromRGB(244, 193, 84),
    error = Color3.fromRGB(238, 101, 105),
    info = Color3.fromRGB(100, 169, 235),
}

local MAX_NOTIFICATIONS = 4
local DEFAULT_DURATION = 4.5

local function Corner(radius)
    return E("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function Toast(item)
    local color = COLORS[item.kind] or COLORS.info
    return E("Frame", {
        Name = "Toast_" .. tostring(item.id),
        LayoutOrder = -item.id, -- newest on top
        Size = UDim2.new(1, 0, 0, 66),
        BackgroundColor3 = COLORS.background,
        BorderSizePixel = 0,
    }, {
        Corner = Corner(11),
        Stroke = E("UIStroke", { Color = COLORS.border, Transparency = 0.25, Thickness = 1 }),
        Accent = E("Frame", {
            Name = "Accent", Position = UDim2.fromOffset(0, 10),
            Size = UDim2.fromOffset(4, 46), BorderSizePixel = 0,
            BackgroundColor3 = color,
        }, { Corner = Corner(2) }),
        Heading = E("TextLabel", {
            Name = "Heading", Position = UDim2.fromOffset(16, 10),
            Size = UDim2.new(1, -30, 0, 20), BackgroundTransparency = 1,
            Text = item.title, TextColor3 = color, Font = Enum.Font.GothamBold,
            TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }),
        Detail = E("TextLabel", {
            Name = "Detail", Position = UDim2.fromOffset(16, 32),
            Size = UDim2.new(1, -30, 0, 22), BackgroundTransparency = 1,
            Text = item.message, TextColor3 = COLORS.text, Font = Enum.Font.Gotham,
            TextSize = 12, TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Center,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }),
    })
end

local function NotificationApp()
    local notifications, setNotifications = React.useState({})

    React.useEffect(function()
        local alive = true
        local connections = {}
        local nextId = 0

        local function connect(signal, callback)
            table.insert(connections, signal:Connect(callback))
        end

        local function notify(kind, title, message, seconds)
            if not alive then return end
            nextId += 1
            local id = nextId
            setNotifications(function(previous)
                local updated = { { id = id, kind = kind, title = title, message = message } }
                for _, item in ipairs(previous) do
                    if #updated >= MAX_NOTIFICATIONS then break end
                    table.insert(updated, item)
                end
                return updated
            end)
            task.delay(seconds or DEFAULT_DURATION, function()
                if not alive then return end
                setNotifications(function(previous)
                    local updated = {}
                    for _, item in ipairs(previous) do
                        if item.id ~= id then table.insert(updated, item) end
                    end
                    return updated
                end)
            end)
        end

        -- Optional local-only hook for future UI components; no server gameplay authority.
        -- Example from a client LocalScript:
        -- player.PlayerGui:WaitForChild("GrowABotNotify"):Fire("info", "Hello", "Notification test")
        local event = playerGui:FindFirstChild("GrowABotNotify")
        if not event then
            event = Instance.new("BindableEvent")
            event.Name = "GrowABotNotify"
            event.Parent = playerGui
        end
        connect(event.Event, function(kind, title, message)
            if type(kind) ~= "string" or COLORS[kind] == nil then kind = "info" end
            if type(title) ~= "string" or type(message) ~= "string" then return end
            notify(kind, string.sub(title, 1, 65), string.sub(message, 1, 150))
        end)

        -- Wait for server-replicated values, then capture a baseline so loading saved
        -- progression does not generate false 'new purchase' notifications.
        task.spawn(function()
            local data = player:WaitForChild("FarmData", 30)
            if not data or not alive then return end
            local tracked = {
                {name = "FarmCoins", callback = function(old, new)
                    if new > old then
                        notify("reward", "Coins earned", "+" .. tostring(new - old) .. " coins")
                    end
                end},
                {name = "FarmSize", callback = function(old, new)
                    if new > old then
                        notify("success", "Farm expanded", tostring(new) .. " x " .. tostring(new) .. " tiles unlocked")
                    end
                end},
                {name = "MovementLevel", callback = function(old, new)
                    if new > old then notify("success", "Robot upgraded", "Movement speed level " .. tostring(new)) end
                end},
                {name = "FarmingLevel", callback = function(old, new)
                    if new > old then notify("success", "Robot upgraded", "Farming speed level " .. tostring(new)) end
                end},
                {name = "BotCount", callback = function(old, new)
                    if new > old then
                        notify("success", "New bot unlocked", string.format("Bot %02d is ready to program", new))
                    end
                end},
            }
            for _, item in ipairs(tracked) do
                local value = data:WaitForChild(item.name, 30)
                if not alive then return end
                if value and value:IsA("IntValue") then
                    local old = value.Value
                    connect(value:GetPropertyChangedSignal("Value"), function()
                        local current = value.Value
                        if current ~= old then
                            local previous = old
                            old = current
                            item.callback(previous, current)
                        end
                    end)
                else
                    warn("[Notifications] Missing replicated IntValue:", item.name)
                end
            end
        end)

        task.spawn(function()
            local remote = ReplicatedStorage:WaitForChild("RunRobotProgram", 30)
            if not remote or not alive then return end
            connect(remote.OnClientEvent, function(payload)
                if type(payload) ~= "table" then return end
                if payload.Type == "ProgramStatus" and payload.Error == true then
                    local id = tonumber(payload.BotId) or 1
                    notify("error", string.format("Bot %02d: program error", id),
                        tostring(payload.Message or "Execution failed"), 6)
                end
            end)
        end)

        return function()
            alive = false
            for _, connection in ipairs(connections) do connection:Disconnect() end
        end
    end, {})

    local toastElements = {
        Layout = E("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 8),
        }),
    }
    for _, item in ipairs(notifications) do
        toastElements["Toast" .. tostring(item.id)] = Toast(item)
    end
    return E("Frame", {
        Name = "ToastStack", AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -18, 0, 98),
        Size = UDim2.new(0, 320, 0, 300),
        BackgroundTransparency = 1,
    }, toastElements)
end

local gui = Instance.new("ScreenGui")
gui.Name = "GrowABotNotifications"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 50
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local root = ReactRoblox.createRoot(gui)
root:render(E(NotificationApp))
