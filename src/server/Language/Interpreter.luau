
local Interpreter = {}

-- ==========================================
-- EXECUTION SAFETY LIMITS
-- ==========================================

local MAX_INSTRUCTIONS = 100
local MAX_ITERATIONS = 20
local MAX_TOTAL_WAIT = 120
local MAX_NESTING_DEPTH = 5
local MAX_OPERATIONS = 1000

-- Supported robot commands
local METHOD_SIGNATURES = {
    move_to = {"number", "number"},
    plant = {"string"},
    wait = {"number"},
    harvest = {},
}

-- ==========================================
-- MAIN INTERPRETER
-- ==========================================

function Interpreter.Execute(ast, farmService, onProgress)
    if type(ast) ~= "table"
        or ast.Type ~= "Program"
        or type(ast.Body) ~= "table" then
        return false, "Invalid program"
    end

    local instructionCount = 0
    local operationCount = 0
    local totalWait = 0

    -- ==========================================
    -- EVALUATE ARGUMENTS
    -- ==========================================

    local function evaluateArgument(argument, environment)
        if type(argument) ~= "table" then
            return nil, "Invalid argument"
        end

        if argument.Type == "Literal" then
            return argument.Value

        elseif argument.Type == "Variable" then
            local value = environment[argument.Name]

            if value == nil then
                return nil,
                    "Undefined variable: " .. tostring(argument.Name)
            end

            return value
        end

        return nil, "Unknown argument type"
    end

    -- ==========================================
    -- BUILD ROBOT COMMAND
    -- ==========================================

    local function buildCommand(node, environment)
        if node.Object ~= "robot" then
            return nil, "Invalid function object"
        end

        local signature = METHOD_SIGNATURES[node.Method]

        if not signature then
            return nil, "Unknown robot method"
        end

        if type(node.Arguments) ~= "table"
            or #node.Arguments ~= #signature then
            return nil, "Invalid argument count"
        end

        local args = {}

        for index, expectedType in ipairs(signature) do
            local value, err = evaluateArgument(
                node.Arguments[index],
                environment
            )

            if err then
                return nil, err
            end

            if type(value) ~= expectedType then
                return nil,
                    "Invalid argument type for " .. node.Method
            end

            args[index] = value
        end

        if node.Method == "move_to" then
            local x = args[1]
            local z = args[2]

            if x % 1 ~= 0 or z % 1 ~= 0
                or x < 0 or x >= 5
                or z < 0 or z >= 5 then
                return nil, "Invalid MOVE coordinates"
            end

            return {
                Action = "MOVE",
                X = x,
                Z = z,
            }

        elseif node.Method == "plant" then
            if args[1] ~= "Carrot"
                and args[1] ~= "Corn"
                and args[1] ~= "Pumpkin" then
                return nil, "Invalid crop type"
            end

            return {
                Action = "PLANT",
                Crop = args[1],
            }

        elseif node.Method == "wait" then
            local seconds = args[1]

            if seconds < 0 or seconds > 60 then
                return nil, "Invalid wait duration"
            end

            if totalWait + seconds > MAX_TOTAL_WAIT then
                return nil, "Total wait exceeds 120 seconds"
            end

            return {
                Action = "WAIT",
                Seconds = seconds,
            }

        elseif node.Method == "harvest" then
            return {
                Action = "HARVEST",
            }
        end

        return nil, "Unsupported robot method"
    end

    -- ==========================================
    -- EVALUATE BOOLEAN CONDITIONS
    -- Supports NOT, AND, OR and farm queries
    -- ==========================================

    local function evaluateCondition(condition)
        if type(condition) ~= "table" then
            return nil, "Invalid condition"
        end

        -- NOT
        if condition.Type == "NotExpression" then
            local value, err = evaluateCondition(
                condition.Operand
            )

            if err then
                return nil, err
            end

            return not value
        end

        -- AND / OR
        if condition.Type == "BinaryExpression" then
            local left, err = evaluateCondition(
                condition.Left
            )

            if err then
                return nil, err
            end

            if type(left) ~= "boolean" then
                return nil, "Expected Boolean condition"
            end

            if condition.Operator == "and" then
                -- Short circuit: false AND anything = false
                if not left then
                    return false
                end

                return evaluateCondition(condition.Right)

            elseif condition.Operator == "or" then
                -- Short circuit: true OR anything = true
                if left then
                    return true
                end

                return evaluateCondition(condition.Right)
            end

            return nil, "Unknown Boolean operator"
        end

        -- FARM STATE QUERIES
        if condition.Type == "Condition" then
            if condition.Method == "is_empty" then
                return farmService:IsTileEmpty()

            elseif condition.Method == "is_ready" then
                return farmService:IsCropReady()
            end

            return nil,
                "Unknown condition: "
                .. tostring(condition.Method)
        end

        return nil, "Unknown condition node"
    end

    -- ==========================================
    -- EXECUTE STATEMENT BLOCKS
    -- ==========================================

    local executeBlock

    executeBlock = function(body, environment, depth)
        if depth > MAX_NESTING_DEPTH then
            return false, "Maximum nesting depth exceeded"
        end

        if type(body) ~= "table" then
            return false, "Invalid statement block"
        end

        for _, node in ipairs(body) do
            if type(node) ~= "table" then
                return false, "Invalid AST node"
            end

            operationCount += 1

            if operationCount > MAX_OPERATIONS then
                return false, "Maximum operation count exceeded"
            end

            -- ======================================
            -- ROBOT FUNCTION CALL
            -- ======================================

            if node.Type == "FunctionCall" then
                if instructionCount >= MAX_INSTRUCTIONS then
                    return false,
                        "Maximum instruction count exceeded"
                end

                local command, err = buildCommand(
                    node,
                    environment
                )

                if not command then
                    return false, err
                end

                if command.Action == "WAIT" then
                    totalWait += command.Seconds
                end

                instructionCount += 1

                if onProgress then
                    onProgress(instructionCount, command)
                end

                local success = farmService:ExecuteCommand(command)

                if not success then
                    return false,
                        "Instruction "
                        .. instructionCount
                        .. " failed"
                end

                task.wait(0.3)

            -- ======================================
            -- FOR LOOP
            -- ======================================

            elseif node.Type == "ForLoop" then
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
                    local childEnvironment = table.clone(environment)
                    childEnvironment[node.Variable] = i

                    local ok, err = executeBlock(
                        node.Body,
                        childEnvironment,
                        depth + 1
                    )

                    if not ok then
                        return false, err
                    end
                end

            -- ======================================
            -- IF / ELSE
            -- ======================================

            elseif node.Type == "IfStatement" then
                local result, err = evaluateCondition(
                    node.Condition
                )

                if err then
                    return false, err
                end

                local selectedBody

                if result then
                    selectedBody = node.ThenBody
                else
                    selectedBody = node.ElseBody or {}
                end

                local ok, blockError = executeBlock(
                    selectedBody,
                    environment,
                    depth + 1
                )

                if not ok then
                    return false, blockError
                end

            else
                return false,
                    "Unsupported AST node: "
                    .. tostring(node.Type)
            end
        end

        return true
    end

    -- ==========================================
    -- EXECUTE PROGRAM
    -- ==========================================

    local success, err = executeBlock(
        ast.Body,
        {},
        0
    )

    if not success then
        return false, err
    end

    if instructionCount == 0 then
        return false, "Program has no executed instructions"
    end

    return true
end

-- Required ModuleScript return value
return Interpreter
