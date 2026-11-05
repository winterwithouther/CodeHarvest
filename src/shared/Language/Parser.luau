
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
        while current() and current().Type == "NEWLINE" do
            position += 1
        end
    end

    -- Forward declaration for recursive parsing
    local parseBlock

    local function parseFunctionCall()
        local object, err = expect("IDENTIFIER")
        if not object then
            return nil, err
        end

        if object.Value ~= "robot" then
            return nil,
                "Expected 'robot' at line " .. object.Line
        end

        local dot
        dot, err = expect("DOT")
        if not dot then
            return nil, err
        end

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

            local token = current()

            if not token then
                return nil, "Unexpected end of arguments"
            end

            if token.Type == expectedType then
                table.insert(args, {
                    Type = "Literal",
                    Value = token.Value,
                })
                position += 1

            elseif token.Type == "IDENTIFIER" then
                table.insert(args, {
                    Type = "Variable",
                    Name = token.Value,
                    ExpectedType = expectedType,
                })
                position += 1

            else
                return nil,
                    "Invalid argument at line " ..
                    tostring(token.Line)
            end
        end

        local closing
        closing, err = expect("RPAREN")
        if not closing then
            return nil, err
        end

        return {
            Type = "FunctionCall",
            Object = "robot",
            Method = method.Value,
            Arguments = args,
            Line = object.Line,
        }
    end

    local function parseForLoop()
        local forToken, err = expect("FOR")
        if not forToken then
            return nil, err
        end

        local variable
        variable, err = expect("IDENTIFIER")
        if not variable then
            return nil, err
        end

        local inToken
        inToken, err = expect("IN")
        if not inToken then
            return nil, err
        end

        local rangeToken
        rangeToken, err = expect("RANGE")
        if not rangeToken then
            return nil, err
        end

        local opening
        opening, err = expect("LPAREN")
        if not opening then
            return nil, err
        end

        local count
        count, err = expect("NUMBER")
        if not count then
            return nil, err
        end

        local closing
        closing, err = expect("RPAREN")
        if not closing then
            return nil, err
        end

        local colon
        colon, err = expect("COLON")
        if not colon then
            return nil, err
        end

        local newline
        newline, err = expect("NEWLINE")
        if not newline then
            return nil, err
        end

        skipNewlines()

        local indent
        indent, err = expect("INDENT")
        if not indent then
            return nil, err
        end

        local body
        body, err = parseBlock(true)
        if not body then
            return nil, err
        end

        if #body == 0 then
            return nil,
                "Empty loop body at line " .. forToken.Line
        end

        return {
            Type = "ForLoop",
            Variable = variable.Value,
            Count = count.Value,
            Body = body,
            Line = forToken.Line,
        }
    end

    parseBlock = function(insideLoop)
        local body = {}

        skipNewlines()

        while current()
            and current().Type ~= "EOF"
            and current().Type ~= "DEDENT" do

            local node
            local err

            if current().Type == "FOR" then
                node, err = parseForLoop()

            elseif current().Type == "IDENTIFIER" then
                node, err = parseFunctionCall()

                if node then
                    local nextToken = current()

                    if nextToken
                        and nextToken.Type ~= "NEWLINE"
                        and nextToken.Type ~= "EOF"
                        and nextToken.Type ~= "DEDENT" then

                        return nil,
                            "Expected newline at line " ..
                            tostring(nextToken.Line)
                    end
                end

            else
                return nil,
                    "Unexpected token " ..
                    current().Type ..
                    " at line " ..
                    tostring(current().Line)
            end

            if not node then
                return nil, err
            end

            table.insert(body, node)
            skipNewlines()
        end

        if insideLoop then
            local dedent, err = expect("DEDENT")
            if not dedent then
                return nil, err
            end
        elseif current() and current().Type == "DEDENT" then
            return nil, "Unexpected indentation"
        end

        return body
    end

    local body, err = parseBlock(false)

    if not body then
        return nil, err
    end

    local eof
    eof, err = expect("EOF")

    if not eof then
        return nil, err
    end

    return {
        Type = "Program",
        Body = body,
    }
end

return Parser
