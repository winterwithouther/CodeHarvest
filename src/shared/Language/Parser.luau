
local Parser = {}

local METHODS = {
    move_to = {"NUMBER", "NUMBER"},
    plant = {"STRING"},
    wait = {"NUMBER"},
    harvest = {},
}

function Parser.Parse(tokens)
    if type(tokens) ~= "table" then
        return nil, "Expected a token list"
    end

    local position = 1
    local ast = {
        Type = "Program",
        Body = {},
    }

    local function current()
        return tokens[position]
    end

    local function expect(tokenType)
        local token = current()

        if not token or token.Type ~= tokenType then
            local line = token and token.Line or "EOF"

            return nil,
                "Expected " .. tokenType ..
                " at line " .. tostring(line)
        end

        position += 1
        return token
    end

    local function skipNewlines()
        while current()
            and current().Type == "NEWLINE" do
            position += 1
        end
    end

    skipNewlines()

    while current() and current().Type ~= "EOF" do
        -- Expect: robot
        local object, err = expect("IDENTIFIER")
        if not object then
            return nil, err
        end

        if object.Value ~= "robot" then
            return nil,
                "Expected 'robot' at line " .. object.Line
        end

        -- Expect: .
        local dot
        dot, err = expect("DOT")
        if not dot then
            return nil, err
        end

        -- Expect: method name
        local method
        method, err = expect("IDENTIFIER")
        if not method then
            return nil, err
        end

        local signature = METHODS[method.Value]

        if not signature then
            return nil,
                "Unknown robot method '" .. method.Value ..
                "' at line " .. method.Line
        end

        -- Expect: (
        local opening
        opening, err = expect("LPAREN")
        if not opening then
            return nil, err
        end

        local args = {}

        for index, expectedType in ipairs(signature) do
            if index > 1 then
                local comma
                comma, err = expect("COMMA")
                if not comma then
                    return nil, err
                end
            end

            local argument
            argument, err = expect(expectedType)
            if not argument then
                return nil, err
            end

            table.insert(args, argument.Value)
        end

        -- Expect: )
        local closing
        closing, err = expect("RPAREN")
        if not closing then
            return nil, err
        end

        table.insert(ast.Body, {
            Type = "FunctionCall",
            Object = "robot",
            Method = method.Value,
            Arguments = args,
            Line = object.Line,
        })

        -- Require each statement to end on its own line
        if current() and current().Type ~= "EOF"
            and current().Type ~= "NEWLINE" then
            return nil,
                "Expected newline at line " ..
                tostring(current().Line)
        end

        skipNewlines()
    end

    if not current() or current().Type ~= "EOF" then
        return nil, "Missing EOF token"
    end

    return ast
end

return Parser
