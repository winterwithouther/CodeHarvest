local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FarmGridConfig = require(
    ReplicatedStorage.Shared.Config.FarmGridConfig
)

local TileState = require(
    ReplicatedStorage.Shared.Config.TileState
)

local GridUtils = require(
    ReplicatedStorage.Shared.Utils.GridUtils
)

local FarmState = {}
FarmState.__index = FarmState

function FarmState.new()
    local self = setmetatable({}, FarmState)

    self.Tiles = {}

    for x = 0, FarmGridConfig.Width - 1 do
        self.Tiles[x] = {}

        for z = 0, FarmGridConfig.Depth - 1 do
            self.Tiles[x][z] = {
                X = x,
                Z = z,
                State = TileState.Empty,
                CropType = nil,
                GrowthProgress = 0,
                IsWatered = false,
            }
        end
    end

    return self
end

function FarmState:GetTile(x: number, z: number)
    if not GridUtils.IsWithinBounds(
        x,
        z,
        FarmGridConfig.Width,
        FarmGridConfig.Depth
    ) then
        return nil
    end

    return self.Tiles[x][z]
end

function FarmState:SetTileState(
    x: number,
    z: number,
    newState: string
): boolean

    local tile = self:GetTile(x, z)

    if not tile then
        return false
    end

    local validState = false

    for _, state in pairs(TileState) do
        if state == newState then
            validState = true
            break
        end
    end

    if not validState then
        return false
    end

    tile.State = newState

    return true
end

return FarmState