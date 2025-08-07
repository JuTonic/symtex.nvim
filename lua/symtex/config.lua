---@diagnostic disable: unused-function
local utils = require("neotil.misc")
local M = {}
M.var = {}
M.var.PLUGIN_NAME = "symtex"
M.var.PLUGIN_ROOT = utils.get_plugin_root_path(debug.getinfo(1, "S"))
M.var.DATA_DIR = utils.get_data_dir(M.var.PLUGIN_NAME)
M.var.TEMP_DIR = vim.fn.tempname()
M.var.EVAL_SYNC_PATH = vim.fs.joinpath(M.var.PLUGIN_ROOT, "bin", "eval-sync")

local DEFAULT_VENV_PATH =
    vim.fs.abspath(vim.fs.joinpath(M.var.DATA_DIR, "venv"))

---@type SymtexOptions
local DEFAULT_OPTS = {
    python_path = vim.fs.joinpath(DEFAULT_VENV_PATH, "bin", "python3"),
    evaluator_path = vim.fs.joinpath(M.var.PLUGIN_ROOT, "python", "main.py"),
    start_at_attach = true,
}

local REQUIRED_MODULES = { "sympy", "antlr4-python3-runtime==4.11" }

local python_args = {
    MODULE = "-m",
}
local pip = {
    NAME = "pip",
    args = {
        VERSION = "--version",
        INSTALL = "install",
    },
}
local venv = {
    NAME = "virtualenv",
    args = {
        HELP = "--help",
    },
}
local compileall = {
    NAME = "compileall",
}

local function verify_sync_bin_path()
    if not vim.fn.executable(M.var.EVAL_SYNC_PATH) then
        vim.notify(
            "'eval-sync' binary is not executable or does not exist: "
                .. M.var.EVAL_SYNC_PATH,
            vim.log.levels.ERROR
        )
        return false
    end

    return true
end

---@param path string
local function verify_evaluator_path(path)
    if vim.fn.filereadable(path) ~= 1 then
        vim.notify(
            "evaluator script is not readable: " .. path,
            vim.log.levels.ERROR
        )
        return
    end
    return path
end

---@param path string
local function verify_python_path(path)
    if vim.fn.executable(path) ~= 1 then
        vim.notify(
            "Python path does not exist or is not executable: " .. path,
            vim.log.levels.ERROR
        )
        return
    end
    return path
end

local function is_venv_present()
    return vim.fn.executable(DEFAULT_OPTS.python_path) == 1
end

---@param python3 string
local function is_pip_installed(python3)
    local output =
        vim.system({ python3, python_args.MODULE, pip.NAME, pip.args.VERSION })
            :wait()
    return output.code == 0
end

---@param python3 string
local function is_virtualenv_installed(python3)
    local output =
        vim.system({ python3, python_args.MODULE, venv.NAME, venv.args.HELP })
            :wait()
    return output.code == 0
end

local function create_default_python_venv()
    local answer =
        vim.fn.input("Create Python venv for symtex? (Y/n): "):lower()
    vim.cmd("redraw!")

    if answer == "n" then
        vim.notify("Aborted. Symtex is disabled", vim.log.levels.INFO)
        return false
    end

    if answer ~= "y" and answer ~= "" then
        vim.notify("Aborted. Symtex is disabled", vim.log.levels.INFO)
        return false
    end

    vim.cmd("redraw!")
    vim.notify("Checking dependencies...", vim.log.levels.INFO)

    local python = vim.fn.exepath("python3")

    if python == "" then
        vim.notify(
            "'python3' is not in the $PATH. Install python or provide a path using 'python_path' option",
            vim.log.levels.ERROR
        )
        return false
    end

    if not is_pip_installed(python) then
        vim.notify("python module 'pip' is not installed", vim.log.levels.ERROR)
        return false
    end

    if not is_virtualenv_installed(python) then
        vim.notify(
            "python module 'virtualenv' is not installed",
            vim.log.levels.ERROR
        )
        return false
    end

    vim.cmd("redraw!")
    vim.notify(
        "Installing required modules. It takes some time...",
        vim.log.levels.INFO
    )

    local output = vim.system({
        python,
        python_args.MODULE,
        venv.NAME,
        DEFAULT_VENV_PATH,
    }):wait()
    if output.code ~= 0 then
        vim.notify(
            "Failed to create python virtual enviroment: "
                .. (output.stderr or "Uknown error"),
            vim.log.levels.ERROR
        )
        return false
    end

    local install_cmd = {
        DEFAULT_OPTS.python_path,
        python_args.MODULE,
        pip.NAME,
        pip.args.INSTALL,
    }

    for _, module in ipairs(REQUIRED_MODULES) do
        table.insert(install_cmd, module)
    end

    output = vim.system(install_cmd):wait()
    if output.code ~= 0 then
        vim.notify(
            "Failed to install required modules: "
                .. (output.stderr or "Uknown error"),
            vim.log.levels.ERROR
        )
        return false
    end

    vim.cmd("redraw!")
    vim.notify("Compiling to bytecode...", vim.log.levels.INFO)

    local compile_cmd = {
        DEFAULT_OPTS.python_path,
        python_args.MODULE,
        compileall.NAME,
        DEFAULT_OPTS.evaluator_path,
    }
    output = vim.system(compile_cmd):wait()
    if output.code ~= 0 then
        vim.notify(
            "Failed to compile to bytecode" .. (output.stderr or "Uknown error"),
            vim.log.levels.WARN
        )
        vim.loop.sleep(300)
    end

    vim.cmd("redraw!")
    vim.notify("Virtual enviroment created successfully!", vim.log.levels.INFO)

    return true
end

---@type SymtexOptions
---@diagnostic disable-next-line: missing-fields
M.opts = {}

---@param opts? SymtexOptionsInput
---@return boolean
function M.setup(opts)
    opts = opts or {}

    if not verify_sync_bin_path() then
        return false
    end

    local python_path
    if not opts.python_path then
        if not is_venv_present() and not create_default_python_venv() then
            return false
        end
        python_path = DEFAULT_OPTS.python_path
    else
        python_path = verify_python_path(opts.python_path)
        if not python_path then
            return false
        end
    end

    local evaluator_path = verify_evaluator_path(
        opts.evaluator_path or DEFAULT_OPTS.evaluator_path
    )
    if not evaluator_path then
        return false
    end

    M.opts = vim.tbl_deep_extend("force", DEFAULT_OPTS, opts)
    M.opts.python_path = python_path
    M.opts.evaluator_path = evaluator_path

    return true
end

return M
