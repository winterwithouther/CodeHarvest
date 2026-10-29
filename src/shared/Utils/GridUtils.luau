
local GridUtils = {}

function GridUtils.IsWithinBounds(
    x: number,
    z: number,
    width: number,
    depth: number
): boolean
    return x >= 0
        and x < width
        and z >= 0
        and z < depth
        and x % 1 == 0
        and z % 1 == 0
end

function GridUtils.GridToWorld(
    x: number,
    z: number,
    tileSize: number,
    origin: Vector3
) : Vector3
    local worldX = origin.X + (x * tileSize)
    local worldZ = origin.Z + (z * tileSize)

    return Vector3.new(worldX, origin.Y, worldZ)
end

function GridUtils.WorldToGrid(
    position: Vector3,
    tileSize: number,
    origin: Vector3
) : (number, number)

    local gridX = math.floor(
        (position.X - origin.X) / tileSize + 0.5
    )

    local gridZ = math.floor(
        (position.Z - origin.Z) / tileSize + 0.5
    )

    return gridX, gridZ
end

function GridUtils.GetNeighbors(
    x: number,
    z: number,
    width: number,
    depth: number
) : {{x: number, z: number}}

    local neighbors = {}

    local directions = {
        {x = 0, z = -1}, -- North
        {x = 1, z = 0},  -- East
        {x = 0, z = 1},  -- South
        {x = -1, z = 0}, -- West
    }

    for _, direction in ipairs(directions) do
        local neighborX = x + direction.x
        local neighborZ = z + direction.z

        if GridUtils.IsWithinBounds(x, z, width, depth) then
            table.insert(neighbors, {x = neighborX, z = neighborZ}) 
        end
    end

    return neighbors
end

return GridUtils