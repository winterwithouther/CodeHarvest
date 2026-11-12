-- Grow a Bot: bounded AST interpreter, never executes arbitrary Luau/Python.
local Interpreter = {}

local MAX_INSTRUCTIONS = 100        -- Robot commands per run (prototype limit)
local MAX_OPERATIONS = 1000         -- AST statement/loop checks per run
local MAX_ITERATIONS = 20          -- Per for/while loop
local MAX_WAIT_SECONDS = 120       -- Sum of robot.wait durations
local MAX_NESTING = 8
local MAX_EXPRESSION_DEPTH = 25
local MAX_VARIABLES = 50
local MAX_ABS_NUMBER = 1000000000  -- Keep numeric state bounded
local METHODS = {
    move_to = { "number", "number" },
    plant = { "string" },
    wait = { "number" },
    harvest = {},
}
local CROPS = { Carrot = true, Corn = true, Pumpkin = true }

local function isFiniteNumber(value)
    return type(value) == "number"
        and value == value
        and value ~= math.huge
        and value ~= -math.huge
        and math.abs(value) <= MAX_ABS_NUMBER
end

function Interpreter.Execute(ast, farmService, onProgress)
    if type(ast) ~= "table" or ast.Type ~= "Program" or type(ast.Body) ~= "table" then
        return false, "Invalid program AST"
    end
    if type(farmService) ~= "table" or type(farmService.ExecuteCommand) ~= "function" then
        return false, "FarmService is not available"
    end
    local environment = {}
    local instructions, operations, totalWait = 0, 0, 0
    local variableCount = 0

    local function consumeOperation()
        operations += 1
        if operations > MAX_OPERATIONS then return false, "Operation budget exceeded" end
        return true
    end
    local function assign(name, value)
        if type(name) ~= "string" or name == "" or name == "robot" or name == "range" then
            return false, "Invalid assignment target"
        end
        if type(value) == "number" and not isFiniteNumber(value) then
            return false, "Numeric value out of supported range"
        end
        if environment[name] == nil then
            if variableCount >= MAX_VARIABLES then return false, "Maximum variable count exceeded" end
            variableCount += 1
        end
        environment[name] = value
        return true
    end
    local function unset(name)
        if environment[name] ~= nil then
            environment[name] = nil
            variableCount -= 1
        end
    end

    local evaluate
    evaluate = function(node, depth)
        depth = depth or 0
        if depth > MAX_EXPRESSION_DEPTH then return nil, "Expression too deeply nested" end
        if type(node) ~= "table" then return nil, "Invalid expression" end
        if node.Type == "Literal" then
            if type(node.Value) == "number" and not isFiniteNumber(node.Value) then
                return nil, "Numeric literal out of range"
            end
            return node.Value
        elseif node.Type == "Variable" then
            if environment[node.Name] == nil then
                return nil, "Undefined variable: " .. tostring(node.Name)
            end
            return environment[node.Name]
        elseif node.Type == "Condition" then
            if node.Method == "is_empty" then
                if type(farmService.IsTileEmpty) ~= "function" then return nil, "Missing FarmService:IsTileEmpty()" end
                local result = farmService:IsTileEmpty()
                if type(result) ~= "boolean" then return nil, "is_empty must return Boolean" end
                return result
            elseif node.Method == "is_ready" then
                if type(farmService.IsCropReady) ~= "function" then return nil, "Missing FarmService:IsCropReady()" end
                local result = farmService:IsCropReady()
                if type(result) ~= "boolean" then return nil, "is_ready must return Boolean" end
                return result
            end
            return nil, "Unknown farm query"
        elseif node.Type == "NotExpression" then
            local v, err = evaluate(node.Operand, depth + 1)
            if err then return nil, err end
            if type(v) ~= "boolean" then return nil, "not expects Boolean" end
            return not v
        elseif node.Type == "UnaryExpression" then
            local v, err = evaluate(node.Operand, depth + 1)
            if err then return nil, err end
            if not isFiniteNumber(v) then return nil, "Unary arithmetic expects number" end
            if node.Operator == "+" then return v end
            if node.Operator == "-" then return -v end
            return nil, "Unsupported unary operator"
        elseif node.Type == "BinaryExpression" then
            if node.Operator ~= "and" and node.Operator ~= "or" then return nil, "Unknown Boolean operator" end
            local left, err = evaluate(node.Left, depth + 1)
            if err then return nil, err end
            if type(left) ~= "boolean" then return nil, "Boolean operator expects Boolean" end
            if node.Operator == "and" and not left then return false end
            if node.Operator == "or" and left then return true end
            local right, rightErr = evaluate(node.Right, depth + 1)
            if rightErr then return nil, rightErr end
            if type(right) ~= "boolean" then return nil, "Boolean operator expects Boolean" end
            return right
        elseif node.Type == "ArithmeticExpression" or node.Type == "ComparisonExpression" then
            local left, leftErr = evaluate(node.Left, depth + 1)
            if leftErr then return nil, leftErr end
            local right, rightErr = evaluate(node.Right, depth + 1)
            if rightErr then return nil, rightErr end
            local op = node.Operator
            if node.Type == "ComparisonExpression" then
                if op == "==" then return left == right end
                if op == "!=" then return left ~= right end
                if type(left) ~= "number" or type(right) ~= "number" then
                    return nil, "Ordered comparisons require numbers"
                end
                if op == "<" then return left < right end
                if op == "<=" then return left <= right end
                if op == ">" then return left > right end
                if op == ">=" then return left >= right end
                return nil, "Unknown comparison operator"
            end
            if not isFiniteNumber(left) or not isFiniteNumber(right) then
                return nil, "Arithmetic requires numbers"
            end
            local result
            if op == "+" then result = left + right
            elseif op == "-" then result = left - right
            elseif op == "*" then result = left * right
            elseif op == "/" then
                if right == 0 then return nil, "Division by zero" end
                result = left / right
            else return nil, "Unknown arithmetic operator" end
            if not isFiniteNumber(result) then return nil, "Arithmetic result out of range" end
            return result
        end
        return nil, "Unsupported expression node: " .. tostring(node.Type)
    end

    local function buildCommand(node)
        if node.Object ~= "robot" then return nil, "Only robot commands are supported" end
        local signature = METHODS[node.Method]
        if not signature then return nil, "Unknown robot method: " .. tostring(node.Method) end
        if type(node.Arguments) ~= "table" or #node.Arguments ~= #signature then
            return nil, "Wrong number of arguments for " .. node.Method
        end
        local values = {}
        for i, expectedType in ipairs(signature) do
            local value, err = evaluate(node.Arguments[i], 0)
            if err then return nil, err end
            if type(value) ~= expectedType then
                return nil, ("%s argument %d must be %s"):format(node.Method, i, expectedType)
            end
            values[i] = value
        end
        if node.Method == "move_to" then
            local x, z = values[1], values[2]
            if not isFiniteNumber(x) or not isFiniteNumber(z) or x % 1 ~= 0 or z % 1 ~= 0 then
                return nil, "MOVE coordinates must be integers"
            end
            -- FarmService remains the authoritative source for bounds/ownership.
            if x < 0 or x >= 5 or z < 0 or z >= 5 then
                return nil, "MOVE coordinates outside the current 5x5 farm"
            end
            return { Action = "MOVE", X = x, Z = z }
        elseif node.Method == "plant" then
            if not CROPS[values[1]] then return nil, "Unknown crop type" end
            return { Action = "PLANT", Crop = values[1] }
        elseif node.Method == "wait" then
            local seconds = values[1]
            if not isFiniteNumber(seconds) or seconds < 0 or seconds > 60 then
                return nil, "WAIT must be between 0 and 60 seconds"
            end
            if totalWait + seconds > MAX_WAIT_SECONDS then
                return nil, "Total wait exceeds 120 seconds"
            end
            return { Action = "WAIT", Seconds = seconds }
        end
        return { Action = "HARVEST" }
    end

    local executeBlock
    executeBlock = function(body, depth)
        if depth > MAX_NESTING then return false, "Maximum block nesting exceeded" end
        if type(body) ~= "table" then return false, "Invalid statement block" end
        for _, node in ipairs(body) do
            local allowed, budgetError = consumeOperation()
            if not allowed then return false, budgetError end
            if type(node) ~= "table" then return false, "Invalid statement" end
            if node.Type == "Assignment" then
                local value, err = evaluate(node.Value, 0)
                if err then return false, err end
                local ok, assignError = assign(node.Name, value)
                if not ok then return false, assignError end
            elseif node.Type == "FunctionCall" then
                if instructions >= MAX_INSTRUCTIONS then return false, "Instruction budget exceeded (100)" end
                local command, err = buildCommand(node)
                if not command then return false, err end
                instructions += 1
                if onProgress then onProgress(instructions, command) end
                local success, commandError = farmService:ExecuteCommand(command)
                if not success then
                    return false, commandError or ("Robot instruction %d failed"):format(instructions)
                end
                if command.Action == "WAIT" then totalWait += command.Seconds end
                task.wait(0.3)
            elseif node.Type == "IfStatement" then
                local condition, err = evaluate(node.Condition, 0)
                if err then return false, err end
                if type(condition) ~= "boolean" then return false, "if condition must be Boolean" end
                local selected = condition and node.ThenBody or (node.ElseBody or {})
                local ok, branchError = executeBlock(selected, depth + 1)
                if not ok then return false, branchError end
            elseif node.Type == "ForLoop" then
                local args = node.RangeArguments
                if type(args) ~= "table" or #args < 1 or #args > 3 then return false, "Invalid range arguments" end
                local numbers = {}
                for i, arg in ipairs(args) do
                    local value, err = evaluate(arg, 0)
                    if err then return false, err end
                    if not isFiniteNumber(value) or value % 1 ~= 0 then
                        return false, "range arguments must be integers"
                    end
                    numbers[i] = value
                end
                local start, stop, step
                if #numbers == 1 then start, stop, step = 0, numbers[1], 1
                elseif #numbers == 2 then start, stop, step = numbers[1], numbers[2], 1
                else start, stop, step = numbers[1], numbers[2], numbers[3] end
                if step == 0 then return false, "range step cannot be zero" end
                local iterations = 0
                local value = start
                local prior = environment[node.Variable]
                -- Scope loop variables while allowing other assignments to persist.
                while (step > 0 and value < stop) or (step < 0 and value > stop) do
                    iterations += 1
                    if iterations > MAX_ITERATIONS then
                        if prior == nil then unset(node.Variable) else assign(node.Variable, prior) end
                        return false, "Loop exceeds 20 iterations"
                    end
                    local okAssign, assignmentError = assign(node.Variable, value)
                    if not okAssign then return false, assignmentError end
                    local ok, loopError = executeBlock(node.Body, depth + 1)
                    if not ok then
                        if prior == nil then unset(node.Variable) else assign(node.Variable, prior) end
                        return false, loopError
                    end
                    value += step
                end
                if prior == nil then unset(node.Variable) else assign(node.Variable, prior) end
            elseif node.Type == "WhileLoop" then
                local iterations = 0
                while true do
                    local okBudget, errorBudget = consumeOperation()
                    if not okBudget then return false, errorBudget end
                    local condition, err = evaluate(node.Condition, 0)
                    if err then return false, err end
                    if type(condition) ~= "boolean" then return false, "while condition must be Boolean" end
                    if not condition then break end
                    iterations += 1
                    if iterations > MAX_ITERATIONS then return false, "while loop exceeds 20 iterations" end
                    local ok, loopError = executeBlock(node.Body, depth + 1)
                    if not ok then return false, loopError end
                end
            else
                return false, "Unsupported statement: " .. tostring(node.Type)
            end
        end
        return true
    end

    local success, err = executeBlock(ast.Body, 0)
    if not success then return false, err end
    if instructions == 0 then return false, "Program completed without any robot commands" end
    return true
end

return Interpreter
