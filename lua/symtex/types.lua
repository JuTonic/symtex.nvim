-- ╭─────────────────────────────────────────────────────────╮
-- │ CONFIG                                                  │
-- ╰─────────────────────────────────────────────────────────╯

--- @class SymtexOptionsInput
--- @field python_path? string
--- @field evaluator_path? string
--- @field start_at_attach? boolean
--- @field sagemath_cmd? string[]
--- @field sagemath_run_before? fun(): boolean

--- @class SymtexOptions : SymtexOptionsInput
--- @field python_path string
--- @field evaluator_path string
--- @field start_at_attach boolean
--- @field sagemath_run_before? fun(): boolean
