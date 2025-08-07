local cfg = require("symtex.config")
local M = {}

local sage = {
    CMD = cfg.opts.sagemath_cmd or {},
    args = {
        VERSION = "-v",
        CMD = "-c",
    },
    VERSION_MATCH = "SageMath",
}

local cmd_checked = false
local function check_sage_cmd()
    local version_cmd = vim.deepcopy(sage.CMD)
    table.insert(version_cmd, sage.args.VERSION)
    local output = vim.system(version_cmd):wait()

    if not output.stdout:match(sage.VERSION_MATCH) then
        vim.notify(
            "Bad sagemath command: " .. table.concat(sage.CMD, " "),
            vim.log.levels.ERROR
        )
        return false
    end

    local cmd_checked = true
    return true
end

function M.setup()
    if cfg.opts.sagemath_cmd == nil then
        return
    end
end

local expr_code = {
    BEFORE = "print(latex(",
    AFTER = "))",
}
---@param expr string
function M.eval_sync(expr)
    if
        not cmd_checked
        and not cfg.opts.sagemath_run_before()
        and not check_sage_cmd()
    then
        return
    end

    local eval_cmd = vim.deepcopy(sage.CMD)
    table.insert(eval_cmd, sage.args.CMD)
    table.insert(eval_cmd, expr_code.BEFORE .. expr .. expr_code.AFTER)
    local output = vim.system(eval_cmd):wait()

    if output.code == 1 then
        vim.notify("Failed to evaluate: " .. (output.stderr or "Unknown error"))
        return
    end

    local trimmed = output.stdout:match("^%s*(.-)%s*$")

    return trimmed
end

return M
