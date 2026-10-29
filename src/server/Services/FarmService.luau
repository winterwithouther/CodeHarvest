
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local FarmGrid = require(script.Parent.Parent.FarmGrid)
local FarmState = require(script.Parent.Parent.FarmState)

local Config = ReplicatedStorage.Shared.Config
local FarmGridConfig = require(Config.FarmGridConfig)
local CropConfig = require(Config.CropConfig)
local TileState = require(Config.TileState)

local GridUtils = require(
    ReplicatedStorage.Shared.Utils.GridUtils
)

local FarmService = {}

local CropColors = {
    Carrot = Color3.fromRGB(255, 140, 0),
    Corn = Color3.fromRGB(255, 220, 60),
    Pumpkin = Color3.fromRGB(230, 110, 20),
}

local function tileKey(x, z)
    return x .. "_" .. z
end

function FarmService:Init()
    self.FarmState = FarmState.new()
    self.CropModels = {}
    self.HarvestCount = 0
    self.IsRunning = false

    local remote = Instance.new("RemoteEvent")
    remote.Name = "RunRobotProgram"
    remote.Parent = ReplicatedStorage

    self.ProgramRemote = remote
end

function FarmService:Start()
    self.FarmModel = FarmGrid.Generate()
    self.FarmModel.Parent = workspace

    self:CreateRobot()
    self:MoveRobot(0, 0)

    -- Run the crop growth simulation
    task.spawn(function()
        while true do
            self:UpdateCrops()
            task.wait(1)
        end
    end)

    self.ProgramRemote.OnServerEvent:Connect(function(player, source)
        if self.IsRunning then
            self.ProgramRemote:FireClient(
                player, "Robot is already running!"
            )
            return
        end

        local program, err = self:ParseProgram(source)

        if not program then
            self.ProgramRemote:FireClient(player, err)
            return
        end

        self.IsRunning = true
        self.RobotX = 0
        self.RobotZ = 0
        self:MoveRobot(0, 0)

        task.spawn(function()
            self.ProgramRemote:FireClient(
                player, "Program running..."
            )

            local ok, executionError = pcall(function()                
                for index, command in ipairs(program) do
                    local description = command.Action

                    if command.Action == "MOVE" then
                        description = string.format(
                            "MOVE %d %d", command.X, command.Z
                        )
                    elseif command.Action == "PLANT" then
                        description = "PLANT " .. command.Crop
                    elseif command.Action == "WAIT" then
                        description = "WAIT " .. tostring(command.Seconds)
                    end

                    self.ProgramRemote:FireClient(
                        player,
                        "Instruction " .. index .. ": " .. description
                    )

                    if not self:ExecuteCommand(command) then
                        error("Instruction " .. index .. " failed")
                    end

                    task.wait(0.3)
                end
            end)

            self.IsRunning = false

            if ok then
                self.ProgramRemote:FireClient(
                    player, "Program completed!"
                )
            else
                warn("[Robot] Program error:", executionError)

                self.ProgramRemote:FireClient(
                    player, "Program stopped: instruction failed"
                )
            end
        end)
    end)

    print("[FarmService] Robot programming ready!")
end

function FarmService:PlantCrop(x, z, cropType)
    if not self.FarmState:PlantCrop(x, z, cropType) then
        return false
    end

    local position = GridUtils.GridToWorld(
        x, z,
        FarmGridConfig.TileSize,
        FarmGridConfig.Origin
    )

    local crop = Instance.new("Part")
    crop.Name = cropType
    crop.Shape = Enum.PartType.Ball
    crop.Size = Vector3.new(1, 1, 1)
    crop.Position = position + Vector3.new(
        0, FarmGridConfig.TileHeight / 2 + 0.5, 0
    )
    crop.Color = CropColors[cropType]
    crop.Material = Enum.Material.SmoothPlastic
    crop.Anchored = true
    crop.CanCollide = false
    crop.Parent = self.FarmModel

    self.CropModels[tileKey(x, z)] = crop
    return true
end

function FarmService:UpdateCrops()
    for x = 0, FarmGridConfig.Width - 1 do
        for z = 0, FarmGridConfig.Depth - 1 do
            local tile = self.FarmState:GetTile(x, z)

            if tile.CropType
                and tile.State ~= TileState.Ready then

                tile.GrowthProgress += 1

                local requiredTicks =
                    CropConfig[tile.CropType].GrowthTicks

                local progress = math.min(
                    tile.GrowthProgress / requiredTicks,
                    1
                )

                local crop = self.CropModels[tileKey(x, z)]

                if crop then
                    local size = 1 + progress * 2
                    crop.Size = Vector3.new(size, size, size)

                    local basePosition = GridUtils.GridToWorld(
                        x, z,
                        FarmGridConfig.TileSize,
                        FarmGridConfig.Origin
                    )

                    crop.Position = basePosition + Vector3.new(
                        0,
                        FarmGridConfig.TileHeight / 2 + size / 2,
                        0
                    )
                end

                if tile.GrowthProgress >= requiredTicks then
                    tile.State = TileState.Ready

                    if crop then
                        crop.Material = Enum.Material.Neon
                    end

                    print("[FarmService]", tile.CropType, "ready!")
                else
                    tile.State = TileState.Growing
                end
            end
        end
    end
end

function FarmService:HarvestCrop(x, z)
    local tile = self.FarmState:GetTile(x, z)

    if not tile or tile.State ~= TileState.Ready then
        return false
    end

    local cropType = tile.CropType

    local crop = self.CropModels[tileKey(x, z)]
    if crop then
        crop:Destroy()
    end

    self.CropModels[tileKey(x, z)] = nil
    self.FarmState:ClearTile(x, z)

    self.HarvestCount += 1
    self.ProgramRemote:FireAllClients({
        Type = "HarvestUpdate",
        Count = self.HarvestCount,
    })
    print(
        "[FarmService] Harvested",
        cropType,
        "| Total:",
        self.HarvestCount
    )

    return true
end

function FarmService:CreateRobot()
    local robot = Instance.new("Part")
    robot.Name = "FarmingRobot"
    robot.Shape = Enum.PartType.Block
    robot.Size = Vector3.new(2, 2, 2)
    robot.Color = Color3.fromRGB(40, 150, 255)
    robot.Material = Enum.Material.Metal
    robot.Anchored = true
    robot.CanCollide = false
    robot.Parent = workspace

    self.Robot = robot
end


function FarmService:MoveRobot(x, z)
    local position = GridUtils.GridToWorld(
        x,
        z,
        FarmGridConfig.TileSize,
        FarmGridConfig.Origin
    )

    local targetPosition = position + Vector3.new(0, 5, 0)

    local tweenInfo = TweenInfo.new(
        0.5,
        Enum.EasingStyle.Quad,
        Enum.EasingDirection.InOut
    )

    local tween = TweenService:Create(
        self.Robot,
        tweenInfo,
        {Position = targetPosition}
    )

    tween:Play()
    tween.Completed:Wait()
end


function FarmService:ExecuteCommand(command)
    local action = command.Action

    if action == "MOVE" then
        local tile = self.FarmState:GetTile(
            command.X,
            command.Z
        )

        if not tile then
            warn("[Robot] Invalid destination")
            return false
        end

        self:MoveRobot(command.X, command.Z)

        self.RobotX = command.X
        self.RobotZ = command.Z

        print("[Robot] Moved to", command.X, command.Z)

    elseif action == "PLANT" then
        local success = self:PlantCrop(
            self.RobotX,
            self.RobotZ,
            command.Crop
        )

        print("[Robot] Plant:", command.Crop, success)
        return success

    elseif action == "HARVEST" then
        local success = self:HarvestCrop(
            self.RobotX,
            self.RobotZ
        )

        print("[Robot] Harvest:", success)
        return success

    elseif action == "WAIT" then
        local seconds = command.Seconds

        if type(seconds) ~= "number"
            or seconds < 0
            or seconds > 60 then
            return false
        end

        print("[Robot] Waiting", seconds, "seconds")
        task.wait(seconds)

    else
        warn("[Robot] Unknown command:", action)
        return false
    end

    return true
end

function FarmService:RunRobot()
    self.RobotX = 0
    self.RobotZ = 0
    self:MoveRobot(0, 0)

    local program = {
        {Action = "MOVE", X = 2, Z = 3},
        {Action = "PLANT", Crop = "Carrot"},
        {Action = "WAIT", Seconds = 11},
        {Action = "HARVEST"},

        {Action = "MOVE", X = 1, Z = 1},
        {Action = "PLANT", Crop = "Corn"},
        {Action = "WAIT", Seconds = 21},
        {Action = "HARVEST"},

        {Action = "MOVE", X = 3, Z = 3},
        {Action = "PLANT", Crop = "Pumpkin"},
        {Action = "WAIT", Seconds = 41},
        {Action = "HARVEST"},
    }

    print("[Robot] Starting program...")

    for index, command in ipairs(program) do
        print("[Robot] Instruction", index, command.Action)

        local success = self:ExecuteCommand(command)

        if not success then
            warn("[Robot] Program stopped at instruction", index)
            return
        end

        task.wait(0.5)
    end

    print("[Robot] Program completed!")
end


function FarmService:ParseProgram(source)
    if type(source) ~= "string" or #source > 2000 then
        return nil, "Program is too long."
    end

    local program = {}
    local totalWait = 0

    for line in (source .. "\n"):gmatch("(.-)\n") do
        line = line:match("^%s*(.-)%s*$")

        if line ~= "" then
            local words = {}

            for word in line:gmatch("%S+") do
                table.insert(words, word)
            end

            local action = words[1]
            local command

            if action == "MOVE" and #words == 3 then
                local x = tonumber(words[2])
                local z = tonumber(words[3])

                if not x or not z
                    or not self.FarmState:GetTile(x, z) then
                    return nil, "Invalid MOVE coordinates."
                end

                command = {Action = "MOVE", X = x, Z = z}

            elseif action == "PLANT" and #words == 2 then
                if not CropConfig[words[2]] then
                    return nil, "Invalid crop type."
                end

                command = {
                    Action = "PLANT",
                    Crop = words[2]
                }

            elseif action == "WAIT" and #words == 2 then
                local seconds = tonumber(words[2])

                if not seconds or seconds < 0
                    or seconds > 60 then
                    return nil, "Invalid WAIT duration."
                end

                totalWait += seconds

                if totalWait > 120 then
                    return nil, "Maximum total wait is 120 seconds."
                end

                command = {
                    Action = "WAIT",
                    Seconds = seconds
                }

            elseif action == "HARVEST" and #words == 1 then
                command = {Action = "HARVEST"}

            else
                return nil, "Invalid command: " .. tostring(action)
            end

            table.insert(program, command)

            if #program > 30 then
                return nil, "Maximum 30 instructions."
            end
        end
    end

    if #program == 0 then
        return nil, "Program is empty."
    end

    return program
end

return FarmService
