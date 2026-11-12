-- Grow a Bot: recursive-descent parser for restricted Python-like programs.
local Parser = {}

local METHODS = {
    move_to = { "number", "number" },
    plant = { "string" },
    wait = { "number" },
    harvest = {},
}
local QUERIES = { is_empty = true, is_ready = true }
local RESERVED = { robot = true, range = true, ["for"] = true, ["if"] = true, ["else"] = true, ["while"] = true }
local COMPARISON = { EQEQ = true, NEQ = true, LT = true, LTE = true, GT = true, GTE = true }

function Parser.Parse(tokens)
    if type(tokens) ~= "table" then return nil, "Expected token list" end
    local position = 1
    local function current() return tokens[position] end
    local function peek(offset) return tokens[position + offset] end
    local function kind() local t = current(); return t and t.Type or "EOF" end
    local function fail(message)
        local t = current()
        return nil, ("Line %s: %s (found %s)"):format(t and tostring(t.Line) or "EOF", message, kind())
    end
    local function accept(expected)
        if kind() ~= expected then return nil end
        local t = current()
        position += 1
        return t
    end
    local function expect(expected)
        local t = accept(expected)
        if not t then return fail("expected " .. expected) end
        return t
    end
    local function skipNewlines()
        while accept("NEWLINE") do end
    end
    local function requireIdentifier()
        local t, err = expect("IDENTIFIER")
        if not t then return nil, err end
        if RESERVED[t.Value] then return nil, ("Line %d: reserved name '%s'"):format(t.Line, t.Value) end
        return t
    end

    -- Expressions: or -> and -> not -> comparisons -> +/- -> */ -> unary -> primary
    local parseExpression, parseOr, parseAnd, parseNot, parseComparison, parseAdd, parseMultiply, parseUnary, parsePrimary

    parsePrimary = function()
        local t = current()
        if kind() == "NUMBER" or kind() == "STRING" or kind() == "TRUE" or kind() == "FALSE" then
            position += 1
            local value = t.Value
            if t.Type == "TRUE" then value = true end
            if t.Type == "FALSE" then value = false end
            return { Type = "Literal", Value = value, Line = t.Line }
        end
        if kind() == "IDENTIFIER" then
            position += 1
            if t.Value == "robot" and accept("DOT") then
                local method, err = expect("IDENTIFIER")
                if not method then return nil, err end
                if not QUERIES[method.Value] then
                    return nil, ("Line %d: unknown robot query '%s'"):format(method.Line, method.Value)
                end
                local opening; opening, err = expect("LPAREN")
                if not opening then return nil, err end
                local closing; closing, err = expect("RPAREN")
                if not closing then return nil, err end
                return { Type = "Condition", Method = method.Value, Line = t.Line }
            end
            if RESERVED[t.Value] then return nil, ("Line %d: invalid variable '%s'"):format(t.Line, t.Value) end
            return { Type = "Variable", Name = t.Value, Line = t.Line }
        end
        if accept("LPAREN") then
            local result, err = parseExpression()
            if not result then return nil, err end
            local closing; closing, err = expect("RPAREN")
            if not closing then return nil, err end
            return result
        end
        return fail("expected expression")
    end
    parseUnary = function()
        local t = current()
        if accept("MINUS") or accept("PLUS") then
            local expr, err = parseUnary()
            if not expr then return nil, err end
            return { Type = "UnaryExpression", Operator = t.Value, Operand = expr, Line = t.Line }
        end
        return parsePrimary()
    end
    parseMultiply = function()
        local left, err = parseUnary()
        if not left then return nil, err end
        while kind() == "STAR" or kind() == "SLASH" do
            local op = current(); position += 1
            local right; right, err = parseUnary()
            if not right then return nil, err end
            left = { Type = "ArithmeticExpression", Operator = op.Value, Left = left, Right = right, Line = op.Line }
        end
        return left
    end
    parseAdd = function()
        local left, err = parseMultiply()
        if not left then return nil, err end
        while kind() == "PLUS" or kind() == "MINUS" do
            local op = current(); position += 1
            local right; right, err = parseMultiply()
            if not right then return nil, err end
            left = { Type = "ArithmeticExpression", Operator = op.Value, Left = left, Right = right, Line = op.Line }
        end
        return left
    end
    parseComparison = function()
        local left, err = parseAdd()
        if not left then return nil, err end
        -- Support single comparisons, not chained comparisons.
        if COMPARISON[kind()] then
            local op = current(); position += 1
            local right; right, err = parseAdd()
            if not right then return nil, err end
            left = { Type = "ComparisonExpression", Operator = op.Value, Left = left, Right = right, Line = op.Line }
            if COMPARISON[kind()] then return fail("chained comparisons are not supported") end
        end
        return left
    end
    parseNot = function()
        local op = accept("NOT")
        if op then
            local operand, err = parseNot()
            if not operand then return nil, err end
            return { Type = "NotExpression", Operand = operand, Line = op.Line }
        end
        return parseComparison()
    end
    parseAnd = function()
        local left, err = parseNot()
        if not left then return nil, err end
        while kind() == "AND" do
            local op = current(); position += 1
            local right; right, err = parseNot()
            if not right then return nil, err end
            left = { Type = "BinaryExpression", Operator = "and", Left = left, Right = right, Line = op.Line }
        end
        return left
    end
    parseOr = function()
        local left, err = parseAnd()
        if not left then return nil, err end
        while kind() == "OR" do
            local op = current(); position += 1
            local right; right, err = parseAnd()
            if not right then return nil, err end
            left = { Type = "BinaryExpression", Operator = "or", Left = left, Right = right, Line = op.Line }
        end
        return left
    end
    parseExpression = parseOr

    local parseBlock, parseStatement
    local function parseSuite()
        local colon, err = expect("COLON")
        if not colon then return nil, err end
        local linebreak; linebreak, err = expect("NEWLINE")
        if not linebreak then return nil, err end
        skipNewlines()
        local indent; indent, err = expect("INDENT")
        if not indent then return nil, err end
        local body; body, err = parseBlock(true)
        if not body then return nil, err end
        if #body == 0 then return fail("empty indented block") end
        return body
    end
    local function parseCall()
        local obj, err = expect("IDENTIFIER")
        if not obj then return nil, err end
        if obj.Value ~= "robot" then return nil, ("Line %d: only robot method calls are supported"):format(obj.Line) end
        local dot; dot, err = expect("DOT")
        if not dot then return nil, err end
        local method; method, err = expect("IDENTIFIER")
        if not method then return nil, err end
        local signature = METHODS[method.Value]
        if not signature then return nil, ("Line %d: unknown robot method '%s'"):format(method.Line, method.Value) end
        local opening; opening, err = expect("LPAREN")
        if not opening then return nil, err end
        local arguments = {}
        for index = 1, #signature do
            if index > 1 then
                local comma; comma, err = expect("COMMA")
                if not comma then return nil, err end
            end
            local arg; arg, err = parseExpression()
            if not arg then return nil, err end
            table.insert(arguments, arg)
        end
        local closing; closing, err = expect("RPAREN")
        if not closing then return nil, err end
        return { Type = "FunctionCall", Object = "robot", Method = method.Value, Arguments = arguments, Line = obj.Line }
    end
    local function parseAssignment()
        local variable, err = requireIdentifier()
        if not variable then return nil, err end
        local equals; equals, err = expect("EQUALS")
        if not equals then return nil, err end
        local value; value, err = parseExpression()
        if not value then return nil, err end
        return { Type = "Assignment", Name = variable.Value, Value = value, Line = variable.Line }
    end
    local function parseFor()
        local keyword = accept("FOR")
        local variable, err = requireIdentifier()
        if not variable then return nil, err end
        local inToken; inToken, err = expect("IN")
        if not inToken then return nil, err end
        local rangeToken; rangeToken, err = expect("RANGE")
        if not rangeToken then return nil, err end
        local left; left, err = expect("LPAREN")
        if not left then return nil, err end
        local args = {}
        while kind() ~= "RPAREN" do
            if #args >= 3 then return fail("range accepts at most three arguments") end
            local expr; expr, err = parseExpression()
            if not expr then return nil, err end
            table.insert(args, expr)
            if not accept("COMMA") then break end
        end
        if #args < 1 then return fail("range needs at least one argument") end
        local right; right, err = expect("RPAREN")
        if not right then return nil, err end
        local body; body, err = parseSuite()
        if not body then return nil, err end
        return { Type = "ForLoop", Variable = variable.Value, RangeArguments = args, Body = body, Line = keyword.Line }
    end
    local function parseIf()
        local keyword = accept("IF")
        local condition, err = parseExpression()
        if not condition then return nil, err end
        local body; body, err = parseSuite()
        if not body then return nil, err end
        local elseBody = nil
        if kind() == "ELIF" then
            position += 1
            local nextCondition; nextCondition, err = parseExpression()
            if not nextCondition then return nil, err end
            local nextBody; nextBody, err = parseSuite()
            if not nextBody then return nil, err end
            -- Represent elif as an else branch containing another if.
            elseBody = { { Type = "IfStatement", Condition = nextCondition, ThenBody = nextBody, ElseBody = nil, Line = keyword.Line } }
            -- Additional elif/else clauses attach to this innermost node.
            local cursor = elseBody[1]
            while kind() == "ELIF" do
                local elifToken = current(); position += 1
                local expr; expr, err = parseExpression()
                if not expr then return nil, err end
                local suite; suite, err = parseSuite()
                if not suite then return nil, err end
                cursor.ElseBody = { { Type = "IfStatement", Condition = expr, ThenBody = suite, ElseBody = nil, Line = elifToken.Line } }
                cursor = cursor.ElseBody[1]
            end
            if accept("ELSE") then
                local suite; suite, err = parseSuite()
                if not suite then return nil, err end
                cursor.ElseBody = suite
            end
        elseif accept("ELSE") then
            elseBody, err = parseSuite()
            if not elseBody then return nil, err end
        end
        return { Type = "IfStatement", Condition = condition, ThenBody = body, ElseBody = elseBody, Line = keyword.Line }
    end
    local function parseWhile()
        local keyword = accept("WHILE")
        local condition, err = parseExpression()
        if not condition then return nil, err end
        local body; body, err = parseSuite()
        if not body then return nil, err end
        return { Type = "WhileLoop", Condition = condition, Body = body, Line = keyword.Line }
    end
    parseStatement = function()
        local node, err
        if kind() == "FOR" then
            node, err = parseFor()
            if not node then return nil, err end
            return node, true
        elseif kind() == "IF" then
            node, err = parseIf()
            if not node then return nil, err end
            return node, true
        elseif kind() == "WHILE" then
            node, err = parseWhile()
            if not node then return nil, err end
            return node, true
        elseif kind() == "IDENTIFIER" then
            if peek(1) and peek(1).Type == "EQUALS" then
                node, err = parseAssignment()
            else
                node, err = parseCall()
            end
            if not node then return nil, err end
            return node, false
        end
        return fail("expected statement")
    end
    parseBlock = function(indented)
        local body = {}
        skipNewlines()
        while kind() ~= "DEDENT" and kind() ~= "EOF" do
            local node, blockOrError = parseStatement()
            if not node then return nil, blockOrError end
            if not blockOrError then
                if kind() ~= "NEWLINE" and kind() ~= "DEDENT" and kind() ~= "EOF" then
                    return fail("expected end of statement")
                end
            end
            table.insert(body, node)
            skipNewlines()
        end
        if indented then
            local t, err = expect("DEDENT")
            if not t then return nil, err end
        elseif kind() == "DEDENT" then
            return fail("unexpected dedent")
        end
        return body
    end

    local body, err = parseBlock(false)
    if not body then return nil, err end
    local eof; eof, err = expect("EOF")
    if not eof then return nil, err end
    return { Type = "Program", Body = body }
end

return Parser
