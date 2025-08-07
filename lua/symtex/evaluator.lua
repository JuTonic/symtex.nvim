local M = {}

---@class EvalCallback
---@field on_success fun(result: string)
---@field on_error? fun(error: string)

---@param error string
local function default_on_error(error)
    vim.notify("Evaluation error: " .. error, vim.log.levels.ERROR)
end

---@type EvalCallback[]
M.pending_callbacks = {}

---@type integer | nil
M.job_id = nil
local cfg = require("symtex.config")
function M.setup()
    if cfg.opts.start_at_attach then
        M.start()
    end

    vim.api.nvim_create_user_command("SymTexStart", function()
        if M.job_id ~= nil then
            vim.notify("SymTexD already started", vim.log.levels.WARN)
        end
        M.start()
    end, {})

    vim.api.nvim_create_user_command("SymTexStop", function()
        if M.job_id == nil then
            vim.notify("SymTexD is not started", vim.log.levels.WARN)
        end
        M.stop()
    end, {})
end

---@type integer | nil
M.port = nil

function M.ready()
    return M.job_id ~= nil and M.port ~= nil
end

local SEPARATOR = ":"
local PORT_PREFIX = "Port"
local ERROR_PREFIX = "Err"
local PORT_TIMEOUT = 5000

local MATCH_ERR = "^" .. ERROR_PREFIX .. SEPARATOR .. "(.*)"

function M.start()
    if M.job_id ~= nil then
        return
    end

    local cmd = { cfg.opts.python_path, cfg.opts.evaluator_path }
    M.job_id = vim.fn.jobstart(cmd, {
        stdin = "pipe",
        stderr_buffered = false,
        stdout_buffered = false,

        on_stdout = function(_, data, _)
            if not data then
                return
            end

            for _, line in ipairs(data) do
                if line ~= "" then
                    local cb = table.remove(M.pending_callbacks, 1)
                    if cb then
                        local err = line:match(MATCH_ERR)
                        if err then
                            if cb.on_error then
                                cb.on_error(err)
                            end
                        else
                            cb.on_success(line)
                        end
                    end
                end
            end
        end,

        on_stderr = function(_, data, _)
            if not data then
                return
            end
            local lines = {}
            for _, line in ipairs(data) do
                table.insert(lines, line)
            end

            if not M.port then
                local port =
                    lines[1]:match("^" .. PORT_PREFIX .. SEPARATOR .. "(%d+)")
                if port then
                    M.port = tonumber(port)
                    return
                end
            end

            vim.notify(
                "[symtex.evaluator error] " .. table.concat(lines, "\n"),
                vim.log.levels.WARN
            )
        end,

        on_exit = function(_, code, _)
            M.job_id = nil
        end,
    })

    vim.defer_fn(function()
        if not M.port then
            vim.notify("Tcp port receiving timeout", vim.log.levels.ERROR)
            M.stop()
        end
    end, PORT_TIMEOUT)
end

function M.stop()
    if M.job_id == nil then
        return
    end

    vim.fn.jobstop(M.job_id)
end

---@param expr string
---@param cb EvalCallback
---@param type? '"sympy"' | '"latex"' # default = "latex"
function M.eval_async(expr, cb, type)
    if not type then
        type = "latex"
    end
    if not cb.on_error then
        cb.on_error = default_on_error
    end

    if not M.ready() then
        vim.notify(
            "Trying to send message to symtexd while it is not running or not ready yet",
            vim.log.levels.WARN
        )
        return
    end

    if expr:sub(-1) ~= "\n" then
        expr = expr .. "\n"
    end

    table.insert(M.pending_callbacks, cb)
    vim.fn.chansend(M.job_id, type .. SEPARATOR .. expr)
end

---@param expr string
---@param type? '"sympy"' | '"latex"' # default = "latex"
---@param on_error? fun(error: string): any
function M.eval_sync(expr, type, on_error)
    if not type then
        type = "latex"
    end

    if not M.ready() then
        vim.notify(
            "Trying to send message to symtexd while it is not running or not ready yet",
            vim.log.levels.WARN
        )
        return
    end

    local cmd = { cfg.var.EVAL_SYNC_PATH, M.port, type .. SEPARATOR .. expr }

    local output = vim.system(cmd):wait()

    on_error = on_error or default_on_error

    if output.code ~= 0 then
        return on_error(output.stderr or "Unknown error")
    end

    local trimmed = output.stdout:match("^%s*(.-)%s*$")

    local error = trimmed:match(MATCH_ERR)

    if error then
        return on_error(error)
    end

    return trimmed
end

return M
