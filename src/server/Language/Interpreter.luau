
local Interpreter = {}

local MAX_INSTRUCTIONS = 100
local MAX_ITERATIONS = 20
local MAX_TOTAL_WAIT = 120
local MAX_NESTING_DEPTH = 5

local METHOD_SIGNATURES = {
    move_to = {"number", "number"},
    plant = {"string"},
    wait = {"number"},
    harvest = {},
}

function Interpreter.Execute(ast, farmService, onProgress)
    if type(ast) ~= "table"
        or ast.Type ~= "Program"
        or type(ast.Body) ~= "table" then
        return false, "Invalid program"
    end

    local commands = {}
    local instructionCount = 0
    local totalWait = 0

    -- Each loop iteration receives its own variable environment.
    local function evaluateArgument(argument, environment)
        if type(argument) ~= "table" then
            return nil, "Invalid argument node"
        end

        if argument.Type == "Literal" then
            return argument.Value
        end

        if argument.Type == "Variable" then
            local value = environment[argument.Name]

            if value == nil then
                return nil,
                    "Undefined variable: " .. tostring(argument.Name)
            end

            return value
        end

        return nil, "Unknown argument type"
    end

    -- Build commands and validate all instructions
    -- before executing anything.
    local function compileBlock(body, environment, depth)
        if depth > MAX_NESTING_DEPTH then
            return false, "Maximum loop nesting exceeded"
        end

        if type(body) ~= "table" then
            return false, "Invalid program body"
        end

        for _, node in ipairs(body) do
            if type(node) ~= "table" then
                return false, "Invalid AST node"
            end

            if node.Type == "ForLoop" then
                local count = node.Count

                if type(count) ~= "number"
                    or count % 1 ~= 0
                    or count < 0
                    or count > MAX_ITERATIONS then
                    return false, "Invalid range count"
                end

                if type(node.Variable) ~= "string" then
                    return false, "Invalid loop variable"
                end

                for i = 0, count - 1 do
                    -- Copy the environment so nested loops
                    -- don't overwrite the outer loop variable.
                    local childEnvironment = table.clone(environment)
                    childEnvironment[node.Variable] = i

                    local ok, err = compileBlock(
                        node.Body,
                        childEnvironment,
                        depth + 1
                    )

                    if not ok then
                        return false, err
                    end
                end

            elseif node.Type == "FunctionCall" then
                if node.Object ~= "robot" then
                    return false, "Invalid function object"
                end

                local signature = METHOD_SIGNATURES[node.Method]

                if not signature then
                    return false, "Unknown robot method"
                end

                if type(node.Arguments) ~= "table"
                    or #node.Arguments ~= #signature then
                    return false, "Invalid argument count"
                end

                local args = {}

                for index, expectedType in ipairs(signature) do
                    local value, err = evaluateArgument(
                        node.Arguments[index],
                        environment
                    )

                    if err then
                        return false, err
                    end

                    if type(value) ~= expectedType then
                        return false,
                            "Invalid argument type for "
                            .. node.Method
                    end

                    args[index] = value
                end

                local command

                if node.Method == "move_to" then
                    local x = args[1]
                    local z = args[2]

                    if x % 1 ~= 0 or z % 1 ~= 0
                        or x < 0 or x >= 5
                        or z < 0 or z >= 5 then
                        return false, "Invalid MOVE coordinates"
                    end

                    command = {
                        Action = "MOVE",
                        X = x,
                        Z = z,
                    }

                elseif node.Method == "plant" then
                    if args[1] ~= "Carrot"
                        and args[1] ~= "Corn"
                        and args[1] ~= "Pumpkin" then
                        return false, "Invalid crop type"
                    end

                    command = {
                        Action = "PLANT",
                        Crop = args[1],
                    }

                elseif node.Method == "wait" then
                    local seconds = args[1]

                    if seconds < 0 or seconds > 60 then
                        return false, "Invalid wait duration"
                    end

                    totalWait += seconds

                    if totalWait > MAX_TOTAL_WAIT then
                        return false, "Total wait exceeds 120 seconds"
                    end

                    command = {
                        Action = "WAIT",
                        Seconds = seconds,
                    }

                elseif node.Method == "harvest" then
                    command = {Action = "HARVEST"}
                end

                instructionCount += 1

                if instructionCount > MAX_INSTRUCTIONS then
                    return false, "Maximum instruction count exceeded"
                end

                table.insert(commands, command)

            else
                return false,
                    "Unsupported AST node: " .. tostring(node.Type)
            end
        end

        return true
    end

    -- Compile the full program before running the drone.
    local compiled, compileError = compileBlock(ast.Body, {}, 0)

    if not compiled then
        return false, compileError
    end

    if #commands == 0 then
        return false, "Program has no executable instructions"
    end

    -- Execute the validated commands sequentially.
    for index, command in ipairs(commands) do
        if onProgress then
            onProgress(index, command)
        end

        local success = farmService:ExecuteCommand(command)

        if not success then
            return false, "Instruction " .. index .. " failed"
        end

        task.wait(0.3)
    end

    return true
end

return Interpreter
