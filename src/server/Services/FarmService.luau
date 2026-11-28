
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local FarmGrid = require(script.Parent.Parent.FarmGrid)
local FarmState = require(script.Parent.Parent.FarmState)

local Config = ReplicatedStorage.Shared.Config
local FarmGridConfig = require(Config.FarmGridConfig)

local RobotModel = require(script.Parent.Parent.RobotModel)
local CropVisuals = require(script.Parent.Parent.CropVisuals)

-- Tokenization, parsing, and interpretation are now handled by EditorServer.

local CropConfig = require(
    ReplicatedStorage.Shared.Config.CropConfig
)

local TileState = require(
    ReplicatedStorage.Shared.Config.TileState
)

local GridUtils = require(
    ReplicatedStorage.Shared.Utils.GridUtils
)

local FarmService = {}

-- Phase 5.1 prototype economy: one shared farm and one shared balance.
-- These values are deliberately server-owned; clients only display the balance.
local SELL_PRICES = {
    Carrot = 5,
    Corn = 12,
    Pumpkin = 25,
}

-- Server-authoritative shared-farm expansion prices. No per-player ownership yet.
local EXPANSION_LEVELS = {
    {Size = 5, Price = 0},
    {Size = 7, Price = 250},
    {Size = 10, Price = 750},
    {Size = 15, Price = 2000},
}

local function getExpansionIndex(size)
    for index, tier in ipairs(EXPANSION_LEVELS) do
        if tier.Size == size then
            return index
        end
    end
    return nil
end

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

    -- Replicated IntValue lets every client see the current server balance.
    -- No DataStore yet: this resets at the beginning of each server session.
    local coins = ReplicatedStorage:FindFirstChild("FarmCoins")
    if coins then
        assert(coins:IsA("IntValue"), "FarmCoins must be an IntValue")
    else
        coins = Instance.new("IntValue")
        coins.Name = "FarmCoins"
        coins.Parent = ReplicatedStorage
    end
    coins.Value = 0
    self.CoinsValue = coins

    -- These replicated values power the independent shop UI.
    local sizeValue = ReplicatedStorage:FindFirstChild("FarmSize")
    if sizeValue then
        assert(sizeValue:IsA("IntValue"), "FarmSize must be an IntValue")
    else
        sizeValue = Instance.new("IntValue")
        sizeValue.Name = "FarmSize"
        sizeValue.Parent = ReplicatedStorage
    end
    sizeValue.Value = self.FarmState.Width
    self.FarmSizeValue = sizeValue

    local purchaseRemote = ReplicatedStorage:FindFirstChild("PurchaseFarmExpansion")
    if purchaseRemote then
        assert(purchaseRemote:IsA("RemoteFunction"),
            "PurchaseFarmExpansion must be a RemoteFunction")
    else
        purchaseRemote = Instance.new("RemoteFunction")
        purchaseRemote.Name = "PurchaseFarmExpansion"
        purchaseRemote.Parent = ReplicatedStorage
    end
    self.PurchaseFarmExpansionRemote = purchaseRemote
    self.ExpansionPurchaseBusy = false

    local remote = Instance.new("RemoteEvent")
    remote.Name = "RunRobotProgram"
    remote.Parent = ReplicatedStorage

    self.ProgramRemote = remote
end

function FarmService:Start()
    self.FarmModel = FarmGrid.Generate(
        self.FarmState.Width,
        self.FarmState.Depth
    )
    self.FarmModel.Parent = workspace

    self:CreateRobot()
    self:MoveRobot(0, 0)
    self.RobotX = 0
    self.RobotZ = 0
    self.PropellerConnection = RobotModel.StartPropellers(self.Robot)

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

    
    -- Bind the new editor bridge exactly once. It reuses RunRobotProgram and
    -- creates StopRobotProgram and ProgramStorage in ReplicatedStorage.
    -- The old OnServerEvent handler has been removed so Run does not execute twice.
    local EditorServer = require(script.Parent.Parent.EditorServer)
    EditorServer.Bind(self)

    -- Clients request only "purchase". The server decides the next size
    -- and cost; clients cannot supply prices or arbitrary grid dimensions.
    self.PurchaseFarmExpansionRemote.OnServerInvoke = function(player, action)
        if action ~= "purchase" then
            return {Success = false, Message = "Invalid shop action."}
        end
        return self:PurchaseNextExpansion(player)
    end

    print("[FarmService] EditorServer initialized!")
    print("[FarmService] Robot programming ready!")
end


function FarmService:PlantCrop(x, z, cropType)
    local crop = CropVisuals.Create(cropType)

    if not crop then
        return false
    end

    if not self.FarmState:PlantCrop(x, z, cropType) then
        crop:Destroy()
        return false
    end

    local tilePosition = GridUtils.GridToWorld(
        x,
        z,
        FarmGridConfig.TileSize,
        FarmGridConfig.Origin
    )

    crop.Parent = self.FarmModel

    CropVisuals.SetGrowth(
        crop,
        0,
        tilePosition,
        FarmGridConfig.TileHeight
    )

    self.CropModels[tileKey(x, z)] = crop

    print("[FarmService] Planted", cropType, x, z)

    return true
end



function FarmService:UpdateCrops()
    for x = 0, self.FarmState.Width - 1 do
        for z = 0, self.FarmState.Depth - 1 do
            local tile = self.FarmState:GetTile(x, z)

            -- Only update crops that haven't fully grown
            if tile.CropType
                and tile.State ~= TileState.Ready then

                -- Increase growth progress each tick
                tile.GrowthProgress += 1

                local requiredTicks =
                    CropConfig[tile.CropType].GrowthTicks

                -- Calculate growth percentage (0 to 1)
                local progress = math.clamp(
                    tile.GrowthProgress / requiredTicks,
                    0,
                    1
                )

                -- Retrieve the imported crop model
                local crop = self.CropModels[tileKey(x, z)]

                if crop then
                    -- Calculate the tile's world position
                    local tilePosition = GridUtils.GridToWorld(
                        x,
                        z,
                        FarmGridConfig.TileSize,
                        FarmGridConfig.Origin
                    )

                    -- Scale and position the 3D crop model
                    CropVisuals.SetGrowth(
                        crop,
                        progress,
                        tilePosition,
                        FarmGridConfig.TileHeight
                    )
                end

                -- Check if the crop has finished growing
                if tile.GrowthProgress >= requiredTicks then
                    tile.State = TileState.Ready

                    -- Highlight fully grown crops
                    if crop and not crop:FindFirstChild("ReadyHighlight") then
                        local highlight = Instance.new("Highlight")
                        highlight.Name = "ReadyHighlight"
                        highlight.FillColor = Color3.fromRGB(
                            255, 230, 100
                        )
                        highlight.OutlineColor = Color3.fromRGB(
                            255, 215, 60
                        )
                        highlight.FillTransparency = 0.8
                        highlight.OutlineTransparency = 0
                        highlight.Parent = crop
                    end

                    print(
                        "[FarmService]",
                        tile.CropType,
                        "ready at",
                        x,
                        z
                    )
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

    -- Award coins only after a ready crop was successfully removed.
    -- A second harvest on the same tile cannot award coins again.
    local reward = SELL_PRICES[cropType] or 0
    self.CoinsValue.Value += reward

    self.HarvestCount += 1
    print("[Economy] Earned", reward, "coins from", cropType,
        "| Balance:", self.CoinsValue.Value)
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
        FarmGridConfig.TileHeight / 2 + 2.5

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

function FarmService:IsTileEmpty(): boolean
    local tile = self.FarmState:GetTile(
        self.RobotX,
        self.RobotZ
    )

    if not tile then
        return false
    end

    return tile.State == TileState.Empty
end

function FarmService:IsCropReady(): boolean
    local tile = self.FarmState:GetTile(
        self.RobotX,
        self.RobotZ
    )

    if not tile then
        return false
    end

    return tile.State == TileState.Ready
end

-- Expand the shared farm without resetting existing crops or the economy.
-- Used by the upcoming server-authorized expansion purchase handler.
function FarmService:ExpandFarm(newWidth: number, newDepth: number): (boolean, string?)
    if not self.FarmModel then
        return false, "Farm model has not been created."
    end

    -- Expand visible tiles first, then the backing state. Both modules validate
    -- dimensions; no existing tiles or crop models are destroyed.
    local visualSuccess, visualError = FarmGrid.Expand(
        self.FarmModel,
        newWidth,
        newDepth
    )

    if not visualSuccess then
        return false, visualError
    end

    local stateSuccess, stateError = self.FarmState:Expand(
        newWidth,
        newDepth
    )
    if not stateSuccess then
        warn("[FarmService] Farm state expansion failed:", stateError)
        return false, stateError
    end

    print(string.format(
        "[FarmService] Expanded farm to %dx%d",
        self.FarmState.Width,
        self.FarmState.Depth
    ))
    return true
end

-- Purchase only the next configured upgrade. This is one shared balance/farm;
-- purchases affect every player in this server, pending player-owned farms.
function FarmService:PurchaseNextExpansion(player)
    if self.ExpansionPurchaseBusy then
        return {Success = false, Message = "Another expansion is in progress."}
    end
    self.ExpansionPurchaseBusy = true

    local ok, response = pcall(function()
        local currentSize = self.FarmState.Width
        if self.FarmState.Depth ~= currentSize then
            return {Success = false, Message = "Farm must be square to upgrade."}
        end
        local index = getExpansionIndex(currentSize)
        if not index then
            return {Success = false, Message = "Current farm size is not an upgrade tier."}
        end
        local nextTier = EXPANSION_LEVELS[index + 1]
        if not nextTier then
            return {Success = false, Message = "Farm is already at maximum size."}
        end
        if self.CoinsValue.Value < nextTier.Price then
            return {
                Success = false,
                Message = string.format("Need %d more coins.",
                    nextTier.Price - self.CoinsValue.Value),
            }
        end

        -- No charge until the live grid and its state have both expanded.
        local expanded, reason = self:ExpandFarm(nextTier.Size, nextTier.Size)
        if not expanded then
            return {Success = false, Message = reason or "Farm expansion failed."}
        end
        self.CoinsValue.Value -= nextTier.Price
        self.FarmSizeValue.Value = nextTier.Size
        print(string.format("[Economy] %s purchased farm %dx%d for %d coins",
            player.Name, nextTier.Size, nextTier.Size, nextTier.Price))
        return {
            Success = true,
            Message = string.format("Farm expanded to %dx%d!", nextTier.Size, nextTier.Size),
            Size = nextTier.Size,
            Balance = self.CoinsValue.Value,
        }
    end)

    self.ExpansionPurchaseBusy = false
    if not ok then
        warn("[FarmService] Expansion purchase error:", response)
        return {Success = false, Message = "Expansion failed. Check server Output."}
    end
    return response
end

return FarmService
