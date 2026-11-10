
local Parser = {}

-- Supported robot commands and their argument types
local METHODS = {
    move_to = {"NUMBER", "NUMBER"},
    plant = {"STRING"},
    wait = {"NUMBER"},
    harvest = {},
}

-- Supported read-only farm conditions
local CONDITION_METHODS = {
    is_empty = true,
    is_ready = true,
}

function Parser.Parse(tokens)
    if type(tokens) ~= "table" then
        return nil, "Expected a token list"
    end

    local position = 1

    -- ==========================================
    -- TOKEN HELPERS
    -- ==========================================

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

    -- Forward declaration for recursive blocks
    local parseBlock

    -- ==========================================
    -- PRIMARY CONDITIONS
    -- ==========================================

    local function parsePrimaryCondition()
        local object, err = expect("IDENTIFIER")

        if not object then
            return nil, err
        end

        if object.Value ~= "robot" then
            return nil,
                "Expected 'robot' in condition at line "
                .. tostring(object.Line)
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

        if not CONDITION_METHODS[method.Value] then
            return nil,
                "Unknown condition: " .. method.Value
        end

        local opening
        opening, err = expect("LPAREN")

        if not opening then
            return nil, err
        end

        local closing
        closing, err = expect("RPAREN")

        if not closing then
            return nil, err
        end

        return {
            Type = "Condition",
            Method = method.Value,
            Line = object.Line,
        }
    end

    -- ==========================================
    -- BOOLEAN EXPRESSIONS
    -- Precedence: NOT > AND > OR
    -- ==========================================

    local function parseNot()
        local token = current()

        if token and token.Type == "NOT" then
            position += 1

            local operand, err = parseNot()

            if not operand then
                return nil, err
            end

            return {
                Type = "NotExpression",
                Operand = operand,
                Line = token.Line,
            }
        end

        return parsePrimaryCondition()
    end

    local function parseAnd()
        local left, err = parseNot()

        if not left then
            return nil, err
        end

        while current() and current().Type == "AND" do
            local operator = current()
            position += 1

            local right
            right, err = parseNot()

            if not right then
                return nil, err
            end

            left = {
                Type = "BinaryExpression",
                Operator = "and",
                Left = left,
                Right = right,
                Line = operator.Line,
            }
        end

        return left
    end

    local function parseCondition()
        local left, err = parseAnd()

        if not left then
            return nil, err
        end

        while current() and current().Type == "OR" do
            local operator = current()
            position += 1

            local right
            right, err = parseAnd()

            if not right then
                return nil, err
            end

            left = {
                Type = "BinaryExpression",
                Operator = "or",
                Left = left,
                Right = right,
                Line = operator.Line,
            }
        end

        return left
    end

    -- ==========================================
    -- ROBOT FUNCTION CALLS
    -- ==========================================

    local function parseFunctionCall()
        local object, err = expect("IDENTIFIER")

        if not object then
            return nil, err
        end

        if object.Value ~= "robot" then
            return nil,
                "Expected 'robot' at line "
                .. tostring(object.Line)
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
                "Unknown robot method '"
                .. method.Value
                .. "' at line "
                .. tostring(method.Line)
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
                    "Invalid argument at line "
                    .. tostring(token.Line)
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

    -- ==========================================
    -- FOR LOOPS
    -- ==========================================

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
                "Empty loop body at line "
                .. tostring(forToken.Line)
        end

        return {
            Type = "ForLoop",
            Variable = variable.Value,
            Count = count.Value,
            Body = body,
            Line = forToken.Line,
        }
    end

    -- ==========================================
    -- IF / ELSE STATEMENTS
    -- ==========================================

    local function parseIfStatement()
        local ifToken, err = expect("IF")

        if not ifToken then
            return nil, err
        end

        local condition
        condition, err = parseCondition()

        if not condition then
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

        local thenBody
        thenBody, err = parseBlock(true)

        if not thenBody then
            return nil, err
        end

        if #thenBody == 0 then
            return nil,
                "Empty if body at line "
                .. tostring(ifToken.Line)
        end

        local elseBody = nil

        if current() and current().Type == "ELSE" then
            position += 1

            local elseColon
            elseColon, err = expect("COLON")

            if not elseColon then
                return nil, err
            end

            local elseNewline
            elseNewline, err = expect("NEWLINE")

            if not elseNewline then
                return nil, err
            end

            skipNewlines()

            local elseIndent
            elseIndent, err = expect("INDENT")

            if not elseIndent then
                return nil, err
            end

            elseBody, err = parseBlock(true)

            if not elseBody then
                return nil, err
            end

            if #elseBody == 0 then
                return nil,
                    "Empty else body at line "
                    .. tostring(ifToken.Line)
            end
        end

        return {
            Type = "IfStatement",
            Condition = condition,
            ThenBody = thenBody,
            ElseBody = elseBody,
            Line = ifToken.Line,
        }
    end

    -- ==========================================
    -- STATEMENT BLOCKS
    -- ==========================================

    parseBlock = function(insideBlock)
        local body = {}

        skipNewlines()

        while current()
            and current().Type ~= "EOF"
            and current().Type ~= "DEDENT" do

            local node
            local err

            if current().Type == "FOR" then
                node, err = parseForLoop()

            elseif current().Type == "IF" then
                node, err = parseIfStatement()

            elseif current().Type == "IDENTIFIER" then
                node, err = parseFunctionCall()

                if node then
                    local nextToken = current()

                    if nextToken
                        and nextToken.Type ~= "NEWLINE"
                        and nextToken.Type ~= "EOF"
                        and nextToken.Type ~= "DEDENT" then

                        return nil,
                            "Expected newline at line "
                            .. tostring(nextToken.Line)
                    end
                end

            else
                return nil,
                    "Unexpected token "
                    .. tostring(current().Type)
                    .. " at line "
                    .. tostring(current().Line)
            end

            if not node then
                return nil, err
            end

            table.insert(body, node)
            skipNewlines()
        end

        if insideBlock then
            local dedent, err = expect("DEDENT")

            if not dedent then
                return nil, err
            end

        elseif current() and current().Type == "DEDENT" then
            return nil, "Unexpected indentation"
        end

        return body
    end

    -- ==========================================
    -- PROGRAM
    -- ==========================================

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
