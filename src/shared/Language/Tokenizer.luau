
local Tokenizer = {}

local SYMBOLS = {
    ["."] = "DOT",
    ["("] = "LPAREN",
    [")"] = "RPAREN",
    [","] = "COMMA",
    [":"] = "COLON",
    ["="] = "EQUALS",
    ["+"] = "PLUS",
    ["-"] = "MINUS",
    ["*"] = "STAR",
    ["/"] = "SLASH",
}

local KEYWORDS = {
    ["while"] = "WHILE",
    ["if"] = "IF",
    ["else"] = "ELSE",
    ["not"] = "NOT",
    ["and"] = "AND",
    ["or"] = "OR",
    ["True"] = "TRUE",
    ["False"] = "FALSE",
}

function Tokenizer.Tokenize(source: string)
    local tokens = {}
    local position = 1
    local line = 1
    local length = #source

    local function addToken(tokenType, value)
        table.insert(tokens, {
            Type = tokenType,
            Value = value,
            Line = line,
        })
    end

    while position <= length do
        local char = source:sub(position, position)

        -- Ignore spaces and tabs
        if char == " " or char == "\t" or char == "\r" then
            position += 1

        -- Track new lines
        elseif char == "\n" then
            addToken("NEWLINE", "\n")
            line += 1
            position += 1

        -- Ignore comments
        elseif char == "#" then
            while position <= length
                and source:sub(position, position) ~= "\n" do
                position += 1
            end

        -- Recognize numbers
        elseif char:match("%d") then
            local start = position

            while position <= length
                and source:sub(position, position):match("%d") do
                position += 1
            end

            local value = tonumber(
                source:sub(start, position - 1)
            )

            addToken("NUMBER", value)

        -- Recognize identifiers and keywords
        elseif char:match("[%a_]") then
            local start = position

            while position <= length
                and source:sub(position, position):match("[%w_]") do
                position += 1
            end

            local word = source:sub(start, position - 1)

            addToken(
                KEYWORDS[word] or "IDENTIFIER",
                word
            )

        -- Recognize strings
        elseif char == '"' or char == "'" then
            local quote = char
            local startLine = line
            position += 1

            local start = position

            while position <= length
                and source:sub(position, position) ~= quote do

                if source:sub(position, position) == "\n" then
                    return nil,
                        "Unterminated string at line " .. startLine
                end

                position += 1
            end

            if position > length then
                return nil,
                    "Unterminated string at line " .. startLine
            end

            addToken(
                "STRING",
                source:sub(start, position - 1)
            )

            position += 1

        -- Recognize symbols
        elseif SYMBOLS[char] then
            addToken(SYMBOLS[char], char)
            position += 1

        else
            return nil,
                "Unexpected character '" .. char
                .. "' at line " .. line
        end
    end

    addToken("EOF", "")

    return tokens
end

return Tokenizer
