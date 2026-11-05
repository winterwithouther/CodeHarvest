
local Interpreter = {}

local MAX_INSTRUCTIONS = 30
local MAX_TOTAL_WAIT = 120

function Interpreter.Execute(ast, farmService, onProgress)
    if type(ast) ~= "table"
        or ast.Type ~= "Program"
        or type(ast.Body) ~= "table" then

        return false, "Invalid program"
    end

    if #ast.Body == 0 then
        return false, "Program is empty"
    end

    if #ast.Body > MAX_INSTRUCTIONS then
        return false, "Too many instructions"
    end

    local totalWait = 0

    -- Validate the entire program before execution
    local commands = {}

    for _, node in ipairs(ast.Body) do
        if node.Type ~= "FunctionCall"
            or node.Object ~= "robot" then
            return false, "Invalid instruction"
        end

        local args = node.Arguments

        if type(args) ~= "table" then
            return false, "Invalid arguments"
        end

        local command

        if node.Method == "move_to" then
            command = {
                Action = "MOVE",
                X = args[1],
                Z = args[2],
            }

        elseif node.Method == "plant" then
            command = {
                Action = "PLANT",
                Crop = args[1],
            }

        elseif node.Method == "wait" then
            local seconds = args[1]

            if type(seconds) ~= "number"
                or seconds < 0
                or seconds > 60 then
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
            command = {
                Action = "HARVEST",
            }

        else
            return false, "Unknown robot method"
        end

        table.insert(commands, command)
    end

    -- Execute the validated instructions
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
