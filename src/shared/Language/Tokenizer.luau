-- Grow a Bot: restricted, indentation-aware Python-like tokenizer.
local Tokenizer = {}

local KEYWORDS = {
    ["for"] = "FOR", ["in"] = "IN", ["range"] = "RANGE",
    ["if"] = "IF", ["elif"] = "ELIF", ["else"] = "ELSE",
    ["while"] = "WHILE", ["not"] = "NOT", ["and"] = "AND", ["or"] = "OR",
    ["True"] = "TRUE", ["False"] = "FALSE",
}

local SYMBOLS = {
    ["."] = "DOT", ["("] = "LPAREN", [")"] = "RPAREN",
    [","] = "COMMA", [":"] = "COLON", ["="] = "EQUALS",
    ["+"] = "PLUS", ["-"] = "MINUS", ["*"] = "STAR",
    ["/"] = "SLASH", ["<"] = "LT", [">"] = "GT",
}
local COMPARISONS = { ["=="] = "EQEQ", ["!="] = "NEQ", ["<="] = "LTE", [">="] = "GTE" }

local function isDigit(c)
    return c ~= "" and c >= "0" and c <= "9"
end
local function isAlpha(c)
    return c ~= "" and (c:match("^[%a_]$") ~= nil)
end
local function isAlnum(c)
    return isAlpha(c) or isDigit(c)
end

function Tokenizer.Tokenize(source)
    if type(source) ~= "string" then
        return nil, "Source must be a string"
    end
    if #source > 2000 then
        return nil, "Program exceeds 2000 characters"
    end

    -- Normalize newlines once, so line handling is predictable on Windows/WSL.
    source = source:gsub("\r\n", "\n"):gsub("\r", "\n")
    local tokens = {}
    local indentStack = { 0 }
    local pos, line, column = 1, 1, 1
    local length = #source
    local atLineStart = true
    local lastType = "NEWLINE"

    local function emit(kind, value, tokenLine, tokenColumn)
        table.insert(tokens, { Type = kind, Value = value, Line = tokenLine or line, Column = tokenColumn or column })
        lastType = kind
    end
    local function take()
        local c = source:sub(pos, pos)
        pos += 1
        column += 1
        return c
    end
    local function newline()
        emit("NEWLINE", "\n")
        pos += 1
        line += 1
        column = 1
        atLineStart = true
    end

    while pos <= length do
        if atLineStart then
            local spaces = 0
            while source:sub(pos, pos) == " " and pos <= length do
                spaces += 1
                take()
            end
            local nextChar = source:sub(pos, pos)
            if nextChar == "\t" then
                return nil, ("Line %d: use spaces, not tabs, for indentation"):format(line)
            end
            -- Blank/comment-only lines never open or close a block.
            if nextChar ~= "\n" and nextChar ~= "#" and nextChar ~= "" then
                local currentIndent = indentStack[#indentStack]
                if spaces > currentIndent then
                    table.insert(indentStack, spaces)
                    emit("INDENT", spaces, line, 1)
                elseif spaces < currentIndent then
                    while #indentStack > 1 and spaces < indentStack[#indentStack] do
                        table.remove(indentStack)
                        emit("DEDENT", spaces, line, 1)
                    end
                    if spaces ~= indentStack[#indentStack] then
                        return nil, ("Line %d: inconsistent indentation"):format(line)
                    end
                end
            end
            atLineStart = false
        end

        local c = source:sub(pos, pos)
        if c == "\n" then
            -- Do not emit redundant newlines for empty or comment-only lines.
            if lastType ~= "NEWLINE" and lastType ~= "INDENT" and lastType ~= "DEDENT" then
                newline()
            else
                pos += 1
                line += 1
                column = 1
                atLineStart = true
            end
        elseif c == " " then
            take()
        elseif c == "\t" then
            -- Tabs are disallowed throughout, avoiding ambiguous indentation.
            return nil, ("Line %d: tabs are not supported"):format(line)
        elseif c == "#" then
            while pos <= length and source:sub(pos, pos) ~= "\n" do
                take()
            end
        elseif isAlpha(c) then
            local start, startColumn = pos, column
            repeat
                take()
                c = source:sub(pos, pos)
            until not isAlnum(c)
            local word = source:sub(start, pos - 1)
            emit(KEYWORDS[word] or "IDENTIFIER", word, line, startColumn)
        elseif isDigit(c) then
            local start, startColumn = pos, column
            repeat
                take()
                c = source:sub(pos, pos)
            until not isDigit(c)
            if c == "." and isDigit(source:sub(pos + 1, pos + 1)) then
                take()
                while isDigit(source:sub(pos, pos)) do take() end
            end
            c = source:sub(pos, pos)
            if isAlpha(c) then
                return nil, ("Line %d: invalid number"):format(line)
            end
            local number = tonumber(source:sub(start, pos - 1))
            if number == nil then return nil, ("Line %d: invalid number"):format(line) end
            emit("NUMBER", number, line, startColumn)
        elseif c == '"' or c == "'" then
            local quote, startLine, startColumn = c, line, column
            take()
            local chars = {}
            local closed = false
            while pos <= length do
                c = source:sub(pos, pos)
                if c == quote then
                    take()
                    closed = true
                    break
                elseif c == "\n" then
                    break
                elseif c == "\\" then
                    take()
                    local escaped = source:sub(pos, pos)
                    local escapeMap = { n = "\n", t = "\t", r = "\r", ["\\"] = "\\", ["\""] = '"', ["'"] = "'" }
                    if escapeMap[escaped] == nil then
                        return nil, ("Line %d: unsupported string escape"):format(line)
                    end
                    table.insert(chars, escapeMap[escaped])
                    take()
                else
                    table.insert(chars, take())
                end
            end
            if not closed then
                return nil, ("Line %d: unterminated string"):format(startLine)
            end
            emit("STRING", table.concat(chars), startLine, startColumn)
        else
            local startColumn = column
            local pair = source:sub(pos, pos + 1)
            if COMPARISONS[pair] then
                take(); take()
                emit(COMPARISONS[pair], pair, line, startColumn)
            elseif SYMBOLS[c] then
                take()
                emit(SYMBOLS[c], c, line, startColumn)
            else
                return nil, ("Line %d, column %d: unexpected character '%s'"):format(line, column, c)
            end
        end
    end

    if lastType ~= "NEWLINE" and lastType ~= "DEDENT" then
        emit("NEWLINE", "\n")
    end
    while #indentStack > 1 do
        table.remove(indentStack)
        emit("DEDENT", 0)
    end
    emit("EOF", "")
    return tokens
end

return Tokenizer
