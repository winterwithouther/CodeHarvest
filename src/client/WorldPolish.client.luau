-- Grow a Bot | cosmetic effects only; does not alter server movement, crops or economics.
-- Works with FarmRobot, FarmRobot_02/03 and all player-owned FarmGrid models.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

local localPlayer = Players.LocalPlayer
local tagged = setmetatable({}, {__mode = "k"})
local activeRobots = setmetatable({}, {__mode = "k"})
local EASE = TweenInfo.new(0.65, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

local function primaryPart(model)
    return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
end

local function createHarvestSparkles(position)
    local camera = Workspace.CurrentCamera
    if camera and (camera.CFrame.Position - position).Magnitude > 180 then return end
    local invisible = Instance.new("Part")
    invisible.Name = "HarvestSparkleFX"
    invisible.Size = Vector3.new(0.2, 0.2, 0.2)
    invisible.Anchored = true
    invisible.CanCollide = false
    invisible.CanTouch = false
    invisible.CanQuery = false
    invisible.Transparency = 1
    invisible.Position = position + Vector3.new(0, 1, 0)
    invisible.Parent = Workspace

    local burst = Instance.new("ParticleEmitter")
    burst.Name = "HarvestBurst"
    burst.Texture = "rbxasset://textures/particles/sparkles_main.dds"
    burst.Color = ColorSequence.new(Color3.fromRGB(255, 214, 110), Color3.fromRGB(109, 231, 177))
    burst.LightEmission = 0.6
    burst.Lifetime = NumberRange.new(0.3, 0.65)
    burst.Speed = NumberRange.new(3, 7)
    burst.SpreadAngle = Vector2.new(160, 160)
    burst.Rate = 0
    burst.RotSpeed = NumberRange.new(-110, 110)
    burst.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.22),
        NumberSequenceKeypoint.new(1, 0),
    })
    burst.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.05),
        NumberSequenceKeypoint.new(1, 1),
    })
    burst.Parent = invisible
    burst:Emit(18)
    Debris:AddItem(invisible, 1.4)
end

local function decorateReadyHighlight(highlight)
    if tagged[highlight] or not highlight:IsA("Highlight") or highlight.Name ~= "ReadyHighlight" then return end
    tagged[highlight] = true
    -- This tween runs locally; it does not change authoritative crop growth.
    local tween = TweenService:Create(highlight, EASE, {
        FillTransparency = 0.63,
        OutlineTransparency = 0.43,
    })
    tween:Play()
    highlight.Destroying:Connect(function() tween:Cancel() end)
end

local function decorateCrop(model)
    if tagged[model] or not model:IsA("Model") then return end
    tagged[model] = true
    local plantedAt = os.clock()
    for _, item in ipairs(model:GetDescendants()) do
        if item:IsA("Highlight") then decorateReadyHighlight(item) end
    end
    model.DescendantAdded:Connect(function(item)
        if item:IsA("Highlight") then decorateReadyHighlight(item) end
    end)
    -- Removing a crop that has existed for a moment is normally a harvest.
    -- It can also occur on farm cleanup; effects are cosmetic only.
    model.Destroying:Connect(function()
        if os.clock() - plantedAt < 0.8 then return end
        local ok, pivot = pcall(function() return model:GetPivot() end)
        if ok then createHarvestSparkles(pivot.Position) end
    end)
end

local function decorateRobot(model)
    if tagged[model] or not model:IsA("Model") then return end
    local part = primaryPart(model)
    if not part then return end
    tagged[model] = true
    local a0 = Instance.new("Attachment")
    a0.Name = "VisualTrailL"
    a0.Position = Vector3.new(-0.4, -0.4, 0.55)
    a0.Parent = part
    local a1 = Instance.new("Attachment")
    a1.Name = "VisualTrailR"
    a1.Position = Vector3.new(0.4, -0.4, 0.55)
    a1.Parent = part

    local trail = Instance.new("Trail")
    trail.Name = "GrowABotMovementTrail"
    trail.Attachment0 = a0
    trail.Attachment1 = a1
    trail.Color = ColorSequence.new(Color3.fromRGB(92, 235, 190), Color3.fromRGB(66, 150, 245))
    trail.Transparency = NumberSequence.new(0.35, 1)
    trail.Lifetime = 0.22
    trail.MinLength = 0.06
    trail.LightEmission = 0.6
    trail.Enabled = false
    trail.Parent = part

    local glow = Instance.new("PointLight")
    glow.Name = "DroneAccentLight"
    glow.Color = Color3.fromRGB(95, 233, 196)
    glow.Brightness = 0.45
    glow.Range = 7
    glow.Shadows = false
    glow.Parent = part

    local running = true
    local previous = model:GetPivot().Position
    activeRobots[model] = true
    model.Destroying:Connect(function()
        running = false
        activeRobots[model] = nil
    end)
    task.spawn(function()
        while running and model.Parent and part.Parent do
            task.wait(0.12)
            local position = model:GetPivot().Position
            local horizontal = Vector3.new(position.X - previous.X, 0, position.Z - previous.Z)
            local moving = horizontal.Magnitude > 0.07
            trail.Enabled = moving
            glow.Brightness = moving and 0.85 or 0.45
            previous = position
        end
        trail.Enabled = false
    end)
end

local function decorateFarmGrid(grid)
    if tagged[grid] or not grid:IsA("Model") or grid.Name ~= "FarmGrid" then return end
    tagged[grid] = true
    local function isCrop(child)
        return child:IsA("Model") and child.Name ~= "FarmGrid"
    end
    for _, child in ipairs(grid:GetChildren()) do
        if isCrop(child) then decorateCrop(child) end
    end
    grid.ChildAdded:Connect(function(child)
        if isCrop(child) then decorateCrop(child) end
    end)
end

local function inspect(instance)
    if instance:IsA("Model") then
        if instance.Name == "FarmRobot" or instance.Name:match("^FarmRobot_%d+$") then
            -- All clients see visuals; no gameplay ownership is modified.
            task.defer(decorateRobot, instance)
        elseif instance.Name == "FarmGrid" then
            decorateFarmGrid(instance)
        end
    elseif instance:IsA("Highlight") then
        decorateReadyHighlight(instance)
    end
end

-- Existing content and dynamically purchased bots/expanded farms.
for _, descendant in ipairs(Workspace:GetDescendants()) do inspect(descendant) end
Workspace.DescendantAdded:Connect(inspect)
