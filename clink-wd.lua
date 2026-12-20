-- Directory bookmarks for Clink (Windows, pure Lua).

-- Set either to false to disable; alignment needs a monospace font.
local ALIGN_COLUMNS = true
local SORT_POINTS = true

local DB = os.getenv("CLINK_WD_DATA")
if not DB or DB == "" then
    DB = path.join(os.getenv("USERPROFILE") or os.getenv("HOME") or ".", ".clink-wd")
end

-- Words each subcommand accepts after its own name; `path` is special-cased.
local MAXARGS = { add = 2, rm = 1, list = 0, show = 1, clean = 0, rename = 2, fzf = 0, help = 0 }

-- Storage
local function sort_points(list)
    table.sort(list, function(a, b)
        local x, y = clink.lower(a.name), clink.lower(b.name)
        if x == y then
            return a.name < b.name
        end
        return x < y
    end)
end

local function load_points()
    local list = {}
    local file = io.open(DB, "r")
    if not file then
        return list
    end
    for line in file:lines() do
        -- Legacy "name|path" lines are read too; normalize_db() migrates them.
        local name, dir = line:match("^([^\t|]+)[\t|](.+)$")
        if name then
            list[#list + 1] = { name = (name:gsub("%s+$", "")), path = dir }
        end
    end
    file:close()
    if SORT_POINTS then
        sort_points(list)
    end
    return list
end

-- #name is also its display width: add() restricts names to [%w_-]+.
local function db_lines(list)
    local width = 0
    if ALIGN_COLUMNS then
        for _, point in ipairs(list) do
            width = math.max(width, #point.name)
        end
    end
    local lines = {}
    for _, point in ipairs(list) do
        lines[#lines + 1] = point.name .. string.rep(" ", width - #point.name) ..
            "\t" .. point.path
    end
    return lines
end

local function ensure_dir(dir)
    if os.isdir(dir) then
        return true
    end
    local parent = dir:match("^(.*)[/\\][^/\\]+$")
    if parent and parent ~= dir and not parent:match("^%a:$") then
        ensure_dir(parent)
    end
    os.mkdir(dir)
    return os.isdir(dir)
end

local function write_db(lines)
    local parent = DB:match("^(.*)[/\\][^/\\]*$")
    if parent and parent ~= "" then
        ensure_dir(parent)
    end
    local file = io.open(DB, "w")
    if not file then
        return false
    end
    for _, line in ipairs(lines) do
        file:write(line, "\n")
    end
    file:close()
    return true
end

local function save_points(list)
    if SORT_POINTS then
        sort_points(list)
    end
    return write_db(db_lines(list))
end

local function normalize_db()
    local file = io.open(DB, "r")
    local current = file and file:read("*a") or ""
    if file then
        file:close()
    end
    local list = load_points()
    local lines = db_lines(list)
    local wanted = table.concat(lines, "\n")
    if wanted ~= "" then
        wanted = wanted .. "\n"
    end
    if current ~= wanted then
        write_db(lines)
    end
    return list
end

local function find_point(list, name)
    for i, point in ipairs(list) do
        if clink.lower(point.name) == clink.lower(name) then
            return point, i
        end
    end
end

local function point_names()
    local names = {}
    for _, point in ipairs(load_points()) do
        names[#names + 1] = point.name
    end
    return names
end

-- Output: every message becomes an `echo` command line
local function echo_line(text)
    if text == "" then
        return "echo."
    end
    return "echo " .. text:gsub("[&|<>^()]", "^%0")
end

local function output(lines)
    local commands = {}
    for i, line in ipairs(lines) do
        commands[i] = echo_line(line)
    end
    -- One chained line: Clink runs each returned line separately, and every
    -- extra round-trip redraws the prompt (which shows up as a blank line).
    return table.concat(commands, "& ")
end

local function fail(message)
    return output({ "[clink-wd] error: " .. message })
end

local function invalid_name(name)
    return fail("invalid point name '" .. name .. "' (allowed: letters, digits, _ -)")
end


-- Subcommands
local HELP = {
    "clink-wd - directory bookmarks",
    "",
    "  wd <point>              jump to a point",
    "  wd add [point] [path]   add cwd (or path) as a point",
    "  wd rm <point>           remove a point",
    "  wd list                 list all points",
    "  wd fzf                  pick a point with fzf and jump to it",
    "  wd show <point>         show a point's path",
    "  wd path <point>         print the path only",
    "  wd clean                drop points whose path no longer exists",
    "  wd rename <old> <new>   rename a point",
    "",
    "  database: " .. DB,
}

local function dispatch(argv)
    local list = normalize_db()
    local sub = clink.lower(argv[1] or "")

    -- `wd path` may be piped or redirected: keep the rest of the line intact.
    if sub == "path" then
        local point = find_point(list, argv[2] or "")
        if not point then
            return fail("unknown point '" .. (argv[2] or "") .. "'")
        end
        local tail = ""
        if argv[3] then
            if not argv[3]:match("^%d*[|&<>]") then
                return fail("too many arguments; usage: wd path <point>")
            end
            tail = " " .. table.concat(argv, " ", 3)
        end
        return echo_line(point.path) .. tail
    end

    if sub == "" then
        return fail("missing point name; try 'wd help'")
    end

    if MAXARGS[sub] then
        if #argv - 1 > MAXARGS[sub] then
            return fail("too many arguments; usage: wd " .. sub .. " ...")
        end
    elseif #argv > 1 then
        return fail("too many arguments; usage: wd <point>")
    end

    if sub == "help" then
        return output(HELP)
    end

    if sub == "fzf" then
        argv[1] = wd_fzf_pick(DB) or ""
        if argv[1] == "" then
            return output({})
        end
    end

    if sub == "list" then
        if #list == 0 then
            return output({ "[clink-wd] no points yet; use 'wd add' to create one" })
        end
        local width = 0
        for _, point in ipairs(list) do
            width = math.max(width, #point.name)
        end
        local lines = {}
        for _, point in ipairs(list) do
            lines[#lines + 1] = point.name .. string.rep(" ", width - #point.name) ..
                "  ->  " .. point.path
        end
        return output(lines)
    end

    if sub == "clean" then
        local alive, removed = {}, 0
        for _, point in ipairs(list) do
            if os.isdir(point.path) then
                alive[#alive + 1] = point
            else
                removed = removed + 1
            end
        end
        if removed > 0 then
            if not save_points(alive) then
                return fail("cannot write " .. DB)
            end
        end
        return output({ "[clink-wd] removed " .. removed .. " stale point" ..
            (removed == 1 and "" or "s") })
    end

    if sub == "add" then
        local name = argv[2]
        local target = argv[3] or os.getcwd()
        local full = os.getfullpathname(target)
        if not full or not os.isdir(full) then
            return fail("not a directory: " .. target)
        end
        if not name then
            name = path.getbasename(full)
            if name == "" then
                name = (path.getdrive(full) or ""):gsub(":", "")
            end
        end
        if not name:match("^[%w_-]+$") then
            return invalid_name(name)
        end
        local point = find_point(list, name)
        if point then
            point.path = full
        else
            list[#list + 1] = { name = name, path = full }
        end
        if not save_points(list) then
            return fail("cannot write " .. DB)
        end
        return output({ "[clink-wd] " .. name .. " -> " .. full })
    end

    if sub == "rm" then
        local point, index = find_point(list, argv[2] or "")
        if not point then
            return fail("unknown point '" .. (argv[2] or "") .. "'")
        end
        table.remove(list, index)
        if not save_points(list) then
            return fail("cannot write " .. DB)
        end
        return output({ "[clink-wd] removed " .. point.name })
    end

    if sub == "show" then
        local point = find_point(list, argv[2] or "")
        if not point then
            return fail("unknown point '" .. (argv[2] or "") .. "'")
        end
        return output({ point.name .. " -> " .. point.path })
    end

    if sub == "rename" then
        local old, new = argv[2], argv[3]
        if not old or not new then
            return fail("usage: wd rename <old> <new>")
        end
        local point = find_point(list, old)
        if not point then
            return fail("unknown point '" .. old .. "'")
        end
        if not new:match("^[%w_-]+$") then
            return invalid_name(new)
        end
        local clash = find_point(list, new)
        if clash and clash ~= point then
            return fail("point '" .. new .. "' already exists")
        end
        point.name = new
        if not save_points(list) then
            return fail("cannot write " .. DB)
        end
        return output({ "[clink-wd] renamed " .. old .. " -> " .. new })
    end

    -- Anything else is a jump: `wd <point>`.
    local point = find_point(list, argv[1])
    if not point then
        return fail("unknown point '" .. argv[1] .. "'; try 'wd list'")
    end
    if not os.isdir(point.path) then
        return fail("'" .. point.name .. "' points to a missing directory (" ..
            point.path .. "); try 'wd clean'")
    end
    return 'cd /d "' .. point.path .. '"'
end

-- Clink wiring
local function onfilterinput(text)
    local command = text:match("^%s*(%S+)")
    if not command or clink.lower(command) ~= "wd" then
        return
    end
    local argv = string.explode(text, " ", '"')
    table.remove(argv, 1)
    -- The second return value stops other input filters from touching the line.
    return dispatch(argv), false
end

clink.onfilterinput(onfilterinput)

clink.argmatcher("wd")
    :addarg({ function()
        local choices = { "path" }
        for sub in pairs(MAXARGS) do
            choices[#choices + 1] = sub
        end
        for _, name in ipairs(point_names()) do
            choices[#choices + 1] = name
        end
        return choices
    end })
    :addarg({ function()
        return point_names()
    end })
    :addarg({ clink.dirmatches })
    :nofiles()
