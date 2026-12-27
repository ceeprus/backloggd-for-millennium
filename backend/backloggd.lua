--[[ Backloggd scraper: finds the game by name and year, then reads play times from its public page ]]
local http = require("http")

local M = {}
M.SEARCH_URL = "https://backloggd.com/search/results.turbo_stream?page=1&type=games&query="
M.GAME_URL = "https://backloggd.com/games/"
M._http = http -- exposed for testing

local ACCENTS = { ["é"]="e", ["è"]="e", ["ê"]="e", ["É"]="e", ["á"]="a", ["à"]="a", ["ä"]="a",
    ["í"]="i", ["ó"]="o", ["ö"]="o", ["ō"]="o", ["Ō"]="o", ["ú"]="u", ["ü"]="u", ["ū"]="u", ["ñ"]="n", ["ç"]="c" }
local ROMAN = { ii="2", iii="3", iv="4", v="5", vi="6", vii="7", viii="8", ix="9", x="10" }

-- Comparison key: "Baldur's Gate 3" and "Baldur&#39;s Gate III" give the same one
function M.normalize(name)
    name = name:gsub("&#39;", "'"):gsub("&quot;", '"'):gsub("&amp;", "&")
    for from, to in pairs(ACCENTS) do name = name:gsub(from, to) end
    name = name:gsub("™", ""):gsub("®", ""):gsub("©", ""):gsub("’", ""):gsub("'", "")
    name = name:lower():gsub("&", " and "):gsub("[^a-z0-9]+", " ")
    return (name:gsub("%a+", ROMAN):gsub(" ", ""))
end

local function get(url)
    local response, err = M._http.get(url, {
        timeout = 15,
        headers = {
            ["Accept"] = "text/html",
            ["User-Agent"] = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
        },
    })
    if not response then return nil, "Request failed: " .. (err or "unknown") end
    if response.status ~= 200 then return nil, "HTTP " .. response.status end
    return response.body
end

function M.parse_search(html)
    local results = {}
    for slug, title, year in html:gmatch('<a href="/games/([^"/]+)/">%s*<h3[^>]*>([^<]*)<span[^>]*>([^<]*)') do
        table.insert(results, { slug = slug, title = title, year = tonumber(year:match("%d%d%d%d")) })
    end
    return results
end

-- Same-named games (Hades 1995/2020): take the newest one released by the Steam year,
-- since ports reach Steam after the original release.
function M.pick(results, name, steam_year)
    local want = M.normalize(name)
    local first, best
    if want == "" then return nil end
    for _, r in ipairs(results) do
        if M.normalize(r.title) == want then
            first = first or r
            if steam_year and r.year and r.year <= steam_year and (not best or r.year > best.year) then best = r end
        end
    end
    local match = best or first
    return match and match.slug
end

-- Returns the slug, false when no title matches, or nil plus an error
function M.find(name, steam_year)
    local query = name:gsub("[^%w]", function(c) return string.format("%%%02X", c:byte()) end)
    local html, err = get(M.SEARCH_URL .. query)
    if not html then return nil, err end
    return M.pick(M.parse_search(html), name, steam_year) or false
end

function M.parse(html)
    local text = html:gsub("<script.-</script>", " "):gsub("<style.-</style>", " ")
    text = text:gsub("<[^>]*>", " "):gsub("Hidden", " "):gsub("&nbsp;", " "):gsub("%s+", " ")

    local function hours(label)
        local value, unit = text:match("([%d%.]+) ?([hm]) " .. label)
        value = tonumber(value)
        if not value then return nil end
        if unit == "m" then value = math.floor(value / 6 + 0.5) / 10 end
        return value
    end

    return { comp_main = hours("to finish"), comp_plus = hours("average"), comp_100 = hours("to master") }
end

-- Returns data, or nil plus an error
function M.fetch(slug)
    local html, err = get(M.GAME_URL .. slug .. "/")
    if not html then return nil, err end
    local data = M.parse(html)
    data.game_id = slug
    return data
end

return M
