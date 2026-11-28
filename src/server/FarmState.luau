local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FarmGridConfig = require(ReplicatedStorage.Shared.Config.FarmGridConfig)
local TileState = require(ReplicatedStorage.Shared.Config.TileState)
local GridUtils = require(ReplicatedStorage.Shared.Utils.GridUtils)
local CropConfig = require(ReplicatedStorage.Shared.Config.CropConfig)

local FarmState = {}
FarmState.__index = FarmState

local function validDimension(value)
    return type(value) == "number"
        and value == value
        and value > 0
        and value % 1 == 0
end

local function newTile(x, z)
    return {
        X = x,
        Z = z,
        State = TileState.Empty,
        CropType = nil,
        GrowthProgress = 0,
        IsWatered = false,
    }
end

function FarmState.new(width: number?, depth: number?)
    local self = setmetatable({}, FarmState)
    self.Width = width or FarmGridConfig.Width
    self.Depth = depth or FarmGridConfig.Depth
    assert(validDimension(self.Width) and validDimension(self.Depth), "Invalid farm dimensions")
    self.Tiles = {}

    for x = 0, self.Width - 1 do
        self.Tiles[x] = {}
        for z = 0, self.Depth - 1 do
            self.Tiles[x][z] = newTile(x, z)
        end
    end
    return self
end

function FarmState:GetTile(x: number, z: number)
    if not GridUtils.IsWithinBounds(x, z, self.Width, self.Depth) then
        return nil
    end
    local column = self.Tiles[x]
    return column and column[z] or nil
end

-- Expand in the positive X/Z directions, preserving all existing tile tables.
-- Returns true if the requested dimensions were applied, otherwise false and a reason.
function FarmState:Expand(newWidth: number, newDepth: number): (boolean, string?)
    if not validDimension(newWidth) or not validDimension(newDepth) then
        return false, "Farm dimensions must be positive integers."
    end
    if newWidth < self.Width or newDepth < self.Depth then
        return false, "Farm expansion cannot shrink the current farm."
    end
    if newWidth == self.Width and newDepth == self.Depth then
        return false, "Farm is already this size."
    end

    local oldWidth, oldDepth = self.Width, self.Depth
    for x = 0, newWidth - 1 do
        if not self.Tiles[x] then
            self.Tiles[x] = {}
        end
        for z = 0, newDepth - 1 do
            if x >= oldWidth or z >= oldDepth then
                self.Tiles[x][z] = newTile(x, z)
            end
        end
    end
    self.Width, self.Depth = newWidth, newDepth
    return true
end

function FarmState:SetTileState(x: number, z: number, newState: string): boolean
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

function FarmState:ClearTile(x: number, z: number): boolean
    local tile = self:GetTile(x, z)
    if not tile then
        return false
    end
    tile.State = TileState.Empty
    tile.CropType = nil
    tile.GrowthProgress = 0
    tile.IsWatered = false
    return true
end

function FarmState:PlantCrop(x: number, z: number, cropType: string): boolean
    local tile = self:GetTile(x, z)
    if not tile or type(cropType) ~= "string" or not CropConfig[cropType] then
        return false
    end
    if tile.State ~= TileState.Empty then
        return false
    end
    tile.State = TileState.Planted
    tile.CropType = cropType
    tile.GrowthProgress = 0
    tile.IsWatered = false
    return true
end

return FarmState
