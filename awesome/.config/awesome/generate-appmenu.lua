-- Awesome WM application menu, generated dynamically from .desktop files.
-- In rc.lua: local appmenu = require("generate-appmenu")
-- Use appmenu.Appmenu as the applications submenu.

local function shell_quote(s)
    if s:match("^[%w_./:+,@=-]+$") then return s end
    return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function get_os()
    local pipe = io.popen("uname -s", "r")
    if not pipe then return nil end
    local osname = pipe:read("*l")
    pipe:close()
    return osname
end

local localbase = os.getenv("LOCALBASE") or
    (get_os() == "NetBSD" and "/usr/pkg" or "/usr/local")
local directory = os.getenv("XDG_APPS_DIR") or
    (localbase .. "/share/applications")

local menu_order = {
    "Utility", "Development", "Education", "Game", "Graphics",
    "Network", "AudioVideo", "Office", "Science", "Settings",
    "System", "Misc"
}

-- Use standard XDG category names for the Lua table keys.
-- Each application is put into the first matching category.
local category_rules = {
    { "AudioVideo",  "AudioVideo", "Audio", "Video" },
    { "Development", "Development" },
    { "Education",   "Education" },
    { "Science",     "Science" },
    { "Graphics",    "Graphics" },
    { "Game",        "Game" },
    { "Office",      "Office" },
    { "Network",     "Network" },
    { "Settings",    "Settings" },
    { "System",      "System" },
    { "Utility",     "Utility" },
}

local function split_list(s)
    local result = {}
    for item in (s or ""):gmatch("[^;]+") do
        result[item] = true
    end
    return result
end

local function get_category(value)
    local categories = split_list(value)
    for _, rule in ipairs(category_rules) do
        for i = 2, #rule do
            if categories[rule[i]] then
                return rule[1]
            end
        end
    end
    return "Misc"
end

-- Decode the general string escapes used by desktop entries.
local function unescape(s)
    local escapes = { s = " ", n = "\n", t = "\t", r = "\r", ["\\"] = "\\" }
    return (s:gsub("\\(.)", function(c)
        return escapes[c] or ("\\" .. c)
    end))
end

local function read_desktop(path)
    local file = io.open(path, "r")
    if not file then return nil end

    local data = {}
    local section
    for line in file:lines() do
        line = line:gsub("\r$", "")
        local header = line:match("^%s*%[([^%]]+)%]%s*$")
        if header then
            if section == "Desktop Entry" then break end
            section = header
        elseif section == "Desktop Entry" then
            local key, value = line:match("^([%w%-]+)=(.*)$")
            if key and data[key] == nil then
                data[key] = unescape(value)
            end
        end
    end
    file:close()
    return data
end

-- Tokenize Exec without invoking a shell. Preserve quoted arguments.
local function split_exec(s)
    local args, current = {}, {}
    local quoted, started = false, false
    local i = 1

    while i <= #s do
        local c = s:sub(i, i)
        if c == '"' then
            quoted, started = not quoted, true
        elseif c == "\\" and i < #s then
            local next_char = s:sub(i + 1, i + 1)
            if not quoted or next_char:match('["`$\\]') then
                current[#current + 1] = next_char
                i = i + 1
            else
                current[#current + 1] = c
            end
            started = true
        elseif c:match("%s") and not quoted then
            if started then
                args[#args + 1] = table.concat(current)
                current, started = {}, false
            end
        else
            current[#current + 1] = c
            started = true
        end
        i = i + 1
    end

    if quoted then return nil end
    if started then args[#args + 1] = table.concat(current) end
    return args
end

local function build_command(data, path)
    local args = split_exec(data.Exec)
    if not args or not args[1] or args[1] == "" then return nil end

    local expanded = {}
    for _, value in ipairs(args) do
        if value == "%i" then
            if data.Icon and data.Icon ~= "" then
                expanded[#expanded + 1] = "--icon"
                expanded[#expanded + 1] = data.Icon
            end
        else
            local valid = true
            local result = value:gsub("%%(.)", function(code)
                if code == "%" then return "%" end
                if code == "c" then return data.Name end
                if code == "k" then return path end
                if code:match("^[fFuUdDnNvm]$") then return "" end
                valid = false
                return ""
            end)
            if not valid then return nil end
            if result ~= "" or value == "" then
                expanded[#expanded + 1] = result
            end
        end
    end
    if #expanded == 0 or expanded[1] == "" then return nil end

    if data.Terminal == "true" then
        local terminal = { "xterm", "-e" }
        for _, value in ipairs(expanded) do
            terminal[#terminal + 1] = value
        end
        expanded = terminal
    end

    for i, value in ipairs(expanded) do
        -- Reject commands containing unsafe control characters.
        if value:find("[%z\r\n]") then return nil end
        expanded[i] = shell_quote(value)
    end

    return table.concat(expanded, " ")
end

local function valid_application(data)
    if not data or data.Type ~= "Application" then return false end
    if data.Hidden == "true" or data.NoDisplay == "true" then
        return false
    end
    if data.OnlyShowIn and not split_list(data.OnlyShowIn).awesome then
        return false
    end
    if split_list(data.NotShowIn).awesome then return false end
    return data.Name and data.Name ~= "" and
           not data.Name:find("[%z\r\n]") and
           data.Exec and data.Exec ~= ""
end

-- Resolve absolute icon names and common installed hicolor/pixmaps paths.
-- Cache lookups; missing icons are allowed in awful.menu entries.
local icon_cache = {}
local function readable(path)
    local f = io.open(path, "rb")
    if f then f:close(); return true end
    return false
end

local icon_roots = { localbase .. "/share", "/usr/local/share", "/usr/share" }
local icon_sizes = {
    "scalable", "48x48", "32x32", "24x24", "22x22", "16x16",
    "64x64", "96x96", "128x128", "256x256", "512x512", "symbolic"
}

local function find_icon(icon)
    if not icon or icon == "" then return nil end
    if icon_cache[icon] ~= nil then
        return icon_cache[icon] or nil
    end

    if icon:sub(1, 1) == "/" then
        icon_cache[icon] = readable(icon) and icon or false
        return icon_cache[icon] or nil
    end

    -- Ignore relative paths; icon names may contain an optional extension.
    if icon:find("/", 1, true) then return nil end
    local candidates = { icon .. ".svg", icon .. ".png", icon .. ".xpm" }
    if icon:match("%.svg$") or icon:match("%.png$") or icon:match("%.xpm$") then
        candidates = { icon }
    end

    local function lookup(dir)
        for _, name in ipairs(candidates) do
            local path = dir .. "/" .. name
            if readable(path) then return path end
        end
    end

    for _, size in ipairs(icon_sizes) do
        for _, root in ipairs(icon_roots) do
            local path = lookup(root .. "/icons/hicolor/" .. size .. "/apps")
            if path then
                icon_cache[icon] = path
                return path
            end
        end
    end
    for _, root in ipairs(icon_roots) do
        local path = lookup(root .. "/pixmaps")
        if path then
            icon_cache[icon] = path
            return path
        end
    end
    icon_cache[icon] = false
    return nil
end

local appmenu = {}
for _, category in ipairs(menu_order) do appmenu[category] = {} end

-- Read the .desktop files without executing any application.
-- A scan failure should not terminate the Awesome WM process.
local files = io.popen(
    "find " .. shell_quote(directory) .. " -name '*.desktop' -print", "r")

if files then
    for path in files:lines() do
        local data = read_desktop(path)
        if valid_application(data) then
            local command = build_command(data, path)
            if command then
                local category = get_category(data.Categories)
                local apps = appmenu[category]
                apps[#apps + 1] = { data.Name, command, find_icon(data.Icon) }
            end
        end
    end

    if not files:close() then
        io.stderr:write("Unable to finish scanning applications: ", directory, "\n")
    end
else
    io.stderr:write("Unable to scan applications: ", directory, "\n")
end

for _, category in ipairs(menu_order) do
    table.sort(appmenu[category], function(a, b)
        local x, y = a[1]:lower(), b[1]:lower()
        if x == y then return a[2] < b[2] end
        return x < y
    end)
end

-- Map XDG categories to the labels displayed in the Awesome menu.
local labels = {
    Utility     = "Accessories",
    Development = "Development",
    Education   = "Education",
    Game        = "Games",
    Graphics    = "Graphics",
    Network     = "Internet",
    AudioVideo  = "Multimedia",
    Office      = "Office",
    Science     = "Science",
    Settings    = "Settings",
    System      = "System",
    Misc        = "Misc",
}

-- Awesome accepts a nested table as a submenu.
-- Only show categories containing at least one application.
appmenu.Appmenu = {}
for _, category in ipairs(menu_order) do
    if #appmenu[category] > 0 then
        appmenu.Appmenu[#appmenu.Appmenu + 1] = {
            labels[category], appmenu[category]
        }
    end
end

return appmenu
