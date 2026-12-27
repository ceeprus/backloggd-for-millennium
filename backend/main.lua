--[[
    Backloggd for Millennium - Plugin Entry Point (fork of HLTB for Millennium)

    Displays Backloggd play times on Steam game pages.
]]

local logger = require("logger")
local millennium = require("millennium")
local json = require("json")
local backloggd = require("backloggd")
local steam = require("steam")
local steamhunters = require("steamhunters")
local utils = require("hltb_utils")
local settings = require("settings")
local cache = require("cache")

-- Get game name and Steam release year, with a name-only fallback source
local function get_game_info(app_id)
    -- 1. Try first-party Steam API
    local details, err = steam.get_app_details(app_id)
    if details and details.name then
        local date = type(details.release_date) == "table" and details.release_date.date
        return details.name, tonumber(tostring(date):match("%d%d%d%d"))
    end

    logger:info("Steam API failed for " .. tostring(app_id) .. ": " .. (err or "unknown") .. ". Trying fallback...")

    -- 2. Fall back to SteamHunters
    local name = steamhunters.get_game_name(app_id)
    if name then
        logger:info("Fallback successful: Found via SteamHunters")
    end
    return name
end

-- Internal fetch (always hits Backloggd, bypasses cache)
local function fetch_fresh(app_id, fallback_name)
    local name, year = get_game_info(app_id)
    name = name or fallback_name
    if not name or name == "" then return nil, "Could not get game name" end
    name = utils.sanitize_game_name(name)
    year = tonumber(name:match("%((%d%d%d%d)%)$")) or year -- "Resident Evil 4 (2005)"

    -- The library name can be shorter than the store name ("Wagotabi")
    local slug, err
    local tried = {}
    for _, candidate in ipairs({ name, utils.simplify_game_name(name), utils.sanitize_game_name(fallback_name or name) }) do
        if candidate ~= "" and not tried[candidate] then
            tried[candidate] = true
            slug, err = backloggd.find(candidate, year)
            if slug ~= false then break end
        end
    end
    if slug == nil then return nil, err end
    if not slug then return { searched_name = name } end

    local data, fetch_err = backloggd.fetch(slug)
    if not data then return nil, fetch_err end
    data.searched_name = name
    data.game_name = name
    return data
end

-- Main function called by frontend and webkit
function GetHltbData(app_id, fallback_name, force_refresh)
    local success, result = pcall(function()
        local name_hint = (fallback_name and fallback_name ~= "") and fallback_name or nil
        logger:info("GetHltbData called for app_id: " .. tostring(app_id) .. (name_hint and (" (" .. name_hint .. ")") or ""))

        -- Check result cache (skip if force refresh)
        if not force_refresh then
            local entry, is_stale = cache.get(app_id)
            if entry then
                local cache_name = entry.data and entry.data.game_name or entry.data and entry.data.searched_name or "unknown"
                logger:info("Cache " .. (is_stale and "stale" or "fresh") .. " hit for app_id " .. tostring(app_id) .. ": " .. cache_name)
                return json.encode({
                    success = true,
                    data = entry.data,
                    fromCache = true,
                    isStale = is_stale,
                })
            end
        end

        -- Cache miss or force refresh: fetch from Backloggd
        local data, err = fetch_fresh(app_id, fallback_name)
        if not data then
            logger:error("Fetch failed: " .. (err or "unknown"))
            return json.encode({ success = false, error = err or "Unknown error" })
        end

        -- Cache the result
        cache.set(app_id, data)

        return json.encode({
            success = true,
            data = data,
            fromCache = false,
            isStale = false,
        })
    end)

    if not success then
        logger:error("GetHltbData error: " .. tostring(result))
        return json.encode({ success = false, error = tostring(result) })
    end

    return result
end

-- Backloggd has no Steam library import; kept because the frontend calls it
function InitIdCache(steam_user_id)
    return json.encode({ success = true, alreadyValid = true })
end

-- Get cache statistics for both caches
function GetCacheStats()
    local success, result = pcall(function()
        local result_stats = cache.stats()
        local id_stats = cache.id_cache_stats()

        return json.encode({
            success = true,
            data = {
                resultCache = result_stats,
                idCache = id_stats,
            },
        })
    end)

    if not success then
        logger:error("GetCacheStats error: " .. tostring(result))
        return json.encode({ success = false, error = tostring(result) })
    end

    return result
end

-- Clear both caches
function ClearCache()
    local success, result = pcall(function()
        cache.clear()
        cache.clear_id_cache()
        return json.encode({ success = true })
    end)

    if not success then
        logger:error("ClearCache error: " .. tostring(result))
        return json.encode({ success = false, error = tostring(result) })
    end

    return result
end

-- Settings management (shared between frontend and webkit)
function GetSettings()
    local success, result = pcall(function()
        local current = settings.load()
        return json.encode({ success = true, data = current })
    end)

    if not success then
        logger:error("GetSettings error: " .. tostring(result))
        return json.encode({ success = false, error = tostring(result) })
    end

    return result
end

function SaveSettings(settings_json)
    local success, result = pcall(function()
        local parsed = json.decode(settings_json)
        if type(parsed) ~= "table" then
            return json.encode({ success = false, error = "Invalid settings" })
        end

        local merged = settings.merge_defaults(parsed)
        local ok = settings.save(merged)
        if not ok then
            return json.encode({ success = false, error = "Failed to write settings file" })
        end

        return json.encode({ success = true })
    end)

    if not success then
        logger:error("SaveSettings error: " .. tostring(result))
        return json.encode({ success = false, error = tostring(result) })
    end

    return result
end

-- Plugin lifecycle
local function on_load()
    logger:info("HLTB plugin loaded, Millennium " .. millennium.version())
    cache.load()
    millennium.ready()
end

local function on_frontend_loaded()
    logger:info("HLTB: Frontend loaded")
end

local function on_unload()
    logger:info("HLTB plugin unloaded")
end

return {
    on_load = on_load,
    on_frontend_loaded = on_frontend_loaded,
    on_unload = on_unload,
    GetHltbData = GetHltbData,
    InitIdCache = InitIdCache,
    GetCacheStats = GetCacheStats,
    ClearCache = ClearCache,
    GetSettings = GetSettings,
    SaveSettings = SaveSettings,
}
