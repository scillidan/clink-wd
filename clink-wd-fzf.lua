-- fzf picker for clink-wd.

-- fzf reads UTF-8; cmd's default code page garbles non-ASCII point names.
-- luacheck: globals wd_fzf_pick
function wd_fzf_pick(db)
    db = db:gsub("/", "\\") -- CMD's type does not accept forward slashes in paths.
    local r = io.popen("2>nul chcp")
    local line = r and r:read()
    local prev = line and line:match("%d+")
    if r then
        r:close()
    end
    os.execute(">nul 2>nul chcp 65001")

    local exe = settings.get("fzf.exe_location")
    if not exe or exe == "" then
        exe = "fzf.exe"
    end
    r = io.popen('2>nul type "' .. db .. '" | "' .. exe:gsub('"', "") .. '"' ..
        " --height " .. (settings.get("fzf.height") or "40%") ..
        ' --reverse --delimiter="\\t" --prompt="wd> "')
    local picked = r and r:read("*all") or ""
    if r then
        r:close()
    end
    if prev then
        os.execute(">nul 2>nul chcp " .. prev)
    end

    local name = picked:match("^([^\t]+)\t")
    return name and name:gsub("%s+$", "")
end
