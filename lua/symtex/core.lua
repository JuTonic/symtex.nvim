local evaluator = require("symtex.evaluator")
local M = {}

---@param expr string
function M.evaluate_latex(expr)
    local result = evaluator.eval_async("latex: " .. expr .. "\n")
    return result
end

return M
