
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RobotModel = {}

function RobotModel.Create()
    local assets = ReplicatedStorage:WaitForChild("Assets")
    local template = assets:WaitForChild("drone")

    local robot = template:Clone()
    robot.Name = "FarmingDrone"

    assert(robot:IsA("Model"), "Drone asset must be a Model")

    for _, part in ipairs(robot:GetDescendants()) do
        if part:IsA("BasePart") then
            part.Anchored = true
            part.CanCollide = false
        end
    end

    -- Fit the drone within approximately one farm tile
    local _, size = robot:GetBoundingBox()
    local horizontalSize = math.max(size.X, size.Z)

    if horizontalSize > 0 then
        local targetSize = 3.2
        robot:ScaleTo(
            robot:GetScale() * targetSize / horizontalSize
        )
    end

    return robot
end


function RobotModel.StartPropellers(robot: Model)
    local propellerNames = {
        "Propeller_FL",
        "Propeller_FR",
        "Propeller_BL",
        "Propeller_BR",
    }

    local directions = {1, -1, -1, 1}
    local propellers = {}

    -- Save each propeller's original transform
    -- relative to the drone.
    local dronePivot = robot:GetPivot()

    for i, name in ipairs(propellerNames) do
        local propeller = robot:FindFirstChild(name, true)

        if not propeller or not propeller:IsA("BasePart") then
            warn("[Drone] Missing propeller:", name)
            return nil
        end

        table.insert(propellers, {
            Part = propeller,
            Offset = dronePivot:ToObjectSpace(propeller.CFrame),
            Direction = directions[i],
        })
    end

    local angle = 0
    local speed = math.rad(900)

    local connection

    connection = RunService.Heartbeat:Connect(function(dt)
        if not robot.Parent then
            connection:Disconnect()
            return
        end

        angle = (angle + speed * dt) % (2 * math.pi)

        local currentPivot = robot:GetPivot()

        for _, propeller in ipairs(propellers) do
            local rotation = CFrame.Angles(
                0,
                angle * propeller.Direction,
                0
            )

            propeller.Part.CFrame =
                currentPivot * propeller.Offset * rotation
        end
    end)

    print("[Drone] Four propellers spinning!")

    return connection
end


return RobotModel
