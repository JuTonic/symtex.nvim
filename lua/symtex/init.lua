local M = {}

---@param opts SymtexOptionsInput
function M.setup(opts)
    local config = require("symtex.config")
    config.setup(opts)
    if not config then
        return
    end

    local evaluator = require("symtex.evaluator")
    evaluator.setup()

    local sagemath = require("symtex.sagemath")
    if not sagemath.setup() then
        return
    end
end

return M
