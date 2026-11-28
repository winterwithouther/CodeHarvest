local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FarmGridConfig = require(ReplicatedStorage.Shared.Config.FarmGridConfig)
local GridUtils = require(ReplicatedStorage.Shared.Utils.GridUtils)

local FarmGrid = {}

local function validDimension(n)
    return type(n) == "number" and n == n and n > 0 and n % 1 == 0
end

local function createTile(farm: Model, x: number, z: number, origin: Vector3)
    local tileName = string.format("Tile_%d_%d", x, z)
    if farm:FindFirstChild(tileName) then
        return
    end

    local tile = Instance.new("Part")
    local gap = 0.25
    tile.Name = tileName
    tile.Size = Vector3.new(
        FarmGridConfig.TileSize - gap,
        FarmGridConfig.TileHeight,
        FarmGridConfig.TileSize - gap
    )
    tile.Position = GridUtils.GridToWorld(
        x, z, FarmGridConfig.TileSize, origin
    )
    tile.Anchored = true
    tile.Color = FarmGridConfig.TileColor
    tile.Material = FarmGridConfig.TileMaterial
    tile.TopSurface = Enum.SurfaceType.Smooth
    tile.BottomSurface = Enum.SurfaceType.Smooth
    tile.CastShadow = true
    tile:SetAttribute("GridX", x)
    tile:SetAttribute("GridZ", z)
    tile.Parent = farm
end

local function resizeGrass(farm: Model, width: number, depth: number, origin: Vector3)
    local grass = farm:FindFirstChild("GrassPlatform")
    if not grass then
        grass = Instance.new("Part")
        grass.Name = "GrassPlatform"
        grass.Anchored = true
        grass.Color = Color3.fromRGB(90, 170, 75)
        grass.Material = Enum.Material.Grass
        grass.Parent = farm
    end
    grass.Size = Vector3.new(
        width * FarmGridConfig.TileSize + 8,
        1,
        depth * FarmGridConfig.TileSize + 8
    )
    grass.Position = Vector3.new(
        origin.X + (width - 1) * FarmGridConfig.TileSize / 2,
        origin.Y - FarmGridConfig.TileHeight / 2 - 0.5,
        origin.Z + (depth - 1) * FarmGridConfig.TileSize / 2
    )
end

function FarmGrid.Generate(width: number?, depth: number?, origin: Vector3?): Model
    origin = origin or FarmGridConfig.Origin
    width = width or FarmGridConfig.Width
    depth = depth or FarmGridConfig.Depth
    assert(validDimension(width) and validDimension(depth), "Invalid farm dimensions")

    local farm = Instance.new("Model")
    farm.Name = "FarmGrid"
    for x = 0, width - 1 do
        for z = 0, depth - 1 do
            createTile(farm, x, z, origin)
        end
    end
    resizeGrass(farm, width, depth, origin)
    farm:SetAttribute("GridWidth", width)
    farm:SetAttribute("GridDepth", depth)
    return farm
end

-- Add only newly unlocked tiles; never destroy existing tiles or crops.
function FarmGrid.Expand(farm: Model, newWidth: number, newDepth: number, origin: Vector3?): (boolean, string?)
    origin = origin or FarmGridConfig.Origin
    if not farm or not farm:IsA("Model") then
        return false, "Farm model is missing."
    end
    if not validDimension(newWidth) or not validDimension(newDepth) then
        return false, "Farm dimensions must be positive integers."
    end
    local oldWidth = farm:GetAttribute("GridWidth") or FarmGridConfig.Width
    local oldDepth = farm:GetAttribute("GridDepth") or FarmGridConfig.Depth
    if newWidth < oldWidth or newDepth < oldDepth then
        return false, "Farm expansion cannot shrink the current farm."
    end
    if newWidth == oldWidth and newDepth == oldDepth then
        return false, "Farm is already this size."
    end

    for x = 0, newWidth - 1 do
        for z = 0, newDepth - 1 do
            if x >= oldWidth or z >= oldDepth then
                createTile(farm, x, z, origin)
            end
        end
    end
    resizeGrass(farm, newWidth, newDepth, origin)
    farm:SetAttribute("GridWidth", newWidth)
    farm:SetAttribute("GridDepth", newDepth)
    return true
end

return FarmGrid
