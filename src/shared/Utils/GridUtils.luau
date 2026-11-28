local GridUtils = {}

function GridUtils.IsWithinBounds(
    x: number, z: number, width: number, depth: number
): boolean
    return type(x) == "number"
        and type(z) == "number"
        and x == x
        and z == z
        and x >= 0
        and x < width
        and z >= 0
        and z < depth
        and x % 1 == 0
        and z % 1 == 0
end

function GridUtils.GridToWorld(
    x: number, z: number, tileSize: number, origin: Vector3
): Vector3
    return Vector3.new(
        origin.X + x * tileSize,
        origin.Y,
        origin.Z + z * tileSize
    )
end

function GridUtils.WorldToGrid(
    position: Vector3, tileSize: number, origin: Vector3
): (number, number)
    return math.floor((position.X - origin.X) / tileSize + 0.5),
        math.floor((position.Z - origin.Z) / tileSize + 0.5)
end

function GridUtils.GetNeighbors(
    x: number, z: number, width: number, depth: number
): {{x: number, z: number}}
    local neighbors = {}
    local directions = {
        {x = 0, z = -1},
        {x = 1, z = 0},
        {x = 0, z = 1},
        {x = -1, z = 0},
    }
    for _, direction in ipairs(directions) do
        local neighborX = x + direction.x
        local neighborZ = z + direction.z
        if GridUtils.IsWithinBounds(neighborX, neighborZ, width, depth) then
            table.insert(neighbors, {x = neighborX, z = neighborZ})
        end
    end
    return neighbors
end

return GridUtils
