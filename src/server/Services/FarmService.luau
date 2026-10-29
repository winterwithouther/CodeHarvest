
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local FarmGrid = require(script.Parent.Parent.FarmGrid)
local FarmState = require(script.Parent.Parent.FarmState)

local Config = ReplicatedStorage.Shared.Config
local FarmGridConfig = require(Config.FarmGridConfig)
local CropConfig = require(Config.CropConfig)
local TileState = require(Config.TileState)

local RobotModel = require(script.Parent.Parent.RobotModel)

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

    task.spawn(function()
        while self.Robot and self.Robot.Parent do
            if not self.IsMoving and self.RobotIdleBase then
                local offset = math.sin(os.clock() * 2) * 0.18

                self.Robot:PivotTo(
                    self.RobotIdleBase
                        * CFrame.new(0, offset, 0)
                )
            end

            task.wait(0.05)
        end
    end)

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
    if cropType == "Corn" then
        crop.Shape = Enum.PartType.Cylinder
    else
        crop.Shape = Enum.PartType.Ball
    end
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
                    if tile.CropType == "Corn" then
                        crop.Size = Vector3.new(size * 0.7, size * 1.5, size * 0.7)
                    else
                        crop.Size = Vector3.new(size, size, size)
                    end

                    local basePosition = GridUtils.GridToWorld(
                        x, z,
                        FarmGridConfig.TileSize,
                        FarmGridConfig.Origin
                    )

                    crop.Position = basePosition + Vector3.new(
                        0,
                        FarmGridConfig.TileHeight / 2 + crop.Size.Y / 2,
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
    self.Robot = RobotModel.Create()
    self.Robot.Parent = workspace

    local boxCFrame, boxSize = self.Robot:GetBoundingBox()
    local bottomY = boxCFrame.Position.Y - boxSize.Y / 2

    self.RobotBottomOffset =
        self.Robot:GetPivot().Position.Y - bottomY

    self.IsMoving = false
end


function FarmService:MoveRobot(x, z)
    self.IsMoving = true

    local position = GridUtils.GridToWorld(
        x, z,
        FarmGridConfig.TileSize,
        FarmGridConfig.Origin
    )

    local hoverHeight =
        FarmGridConfig.TileHeight / 2 + 0.6

    local targetCFrame = CFrame.new(
        position + Vector3.new(
            0,
            hoverHeight + self.RobotBottomOffset,
            0
        )
    )

    local startCFrame = self.Robot:GetPivot()

    local distance = (
        startCFrame.Position - targetCFrame.Position
    ).Magnitude

    local duration = math.clamp(distance / 12, 0.15, 1.5)

    local progress = Instance.new("NumberValue")
    local connection = progress.Changed:Connect(function(alpha)
        self.Robot:PivotTo(
            startCFrame:Lerp(targetCFrame, alpha)
        )
    end)

    local tween = TweenService:Create(
        progress,
        TweenInfo.new(
            duration,
            Enum.EasingStyle.Quad,
            Enum.EasingDirection.InOut
        ),
        {Value = 1}
    )

    tween:Play()
    tween.Completed:Wait()

    connection:Disconnect()
    progress:Destroy()

    self.Robot:PivotTo(targetCFrame)
    self.RobotIdleBase = targetCFrame
    self.IsMoving = false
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

            local action = string.upper(words[1] or "")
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
                local cropName = words[2]
                cropName = cropName:sub(1, 1):upper() .. cropName:sub(2):lower()

                if not CropConfig[cropName] then
                    return nil, "Invalid crop type."
                end

                command = {
                    Action = "PLANT",
                    Crop = cropName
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
                return nil, "Invalid command on line: " .. line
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
