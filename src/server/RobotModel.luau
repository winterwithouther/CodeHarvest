
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RobotModel = {}

function RobotModel.Create()
    local template = ReplicatedStorage
        :WaitForChild("Assets")
        :WaitForChild("FarmingRobotTemplate")

    local robot = template:Clone()
    robot.Name = "FarmingRobot"

    for _, part in ipairs(robot:GetDescendants()) do
        if part:IsA("BasePart") then
            part.Anchored = true
            part.CanCollide = false
        end
    end

    return robot
end

return RobotModel
