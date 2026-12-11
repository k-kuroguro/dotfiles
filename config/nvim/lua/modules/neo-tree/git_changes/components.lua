local highlights = require("neo-tree.ui.highlights")
local common = require("neo-tree.sources.common.components")

local M = {}

local status_highlights = {
   M = highlights.GIT_MODIFIED,
   T = highlights.GIT_MODIFIED,
   A = highlights.GIT_ADDED,
   D = highlights.GIT_DELETED,
   R = highlights.GIT_RENAMED,
   C = highlights.GIT_CONFLICT,
   U = highlights.GIT_UNTRACKED,
}

local function status_highlight(node)
   local status = node.extra and node.extra.status
   return status_highlights[status] or highlights.FILE_NAME
end

local FOLD_OPENED, FOLD_CLOSED = "\u{f47c}", "\u{f460}"

local SPACE_BEFORE_DIR = 1
local STATUS_WIDTH = 3 -- Width of a status such as "M " plus a one-column gap.

local function is_section(node) return node.type == "directory" and not (node.extra and node.extra.is_group) end

local function text_width(result)
   if result.text then return vim.fn.strdisplaywidth(result.text) end
   local w = 0
   for _, part in ipairs(result) do
      w = w + vim.fn.strdisplaywidth(part.text or "")
   end
   return w
end

local function add_prefix_width(node, result, reset)
   node.extra = node.extra or {}
   node.extra.prefix_width = (reset and 0 or node.extra.prefix_width or 0) + text_width(result)
   return result
end

local function space_left(node, state, used)
   local win_width = state.winid and vim.api.nvim_win_is_valid(state.winid) and vim.api.nvim_win_get_width(state.winid)
      or 40
   return win_width - (node.extra.prefix_width or 0) - used
end

local function shorten(path, max_len) return (require("utils.path").shorten_path(path, math.max(max_len, 1))) end

M.indent = function(config, node, state)
   if is_section(node) then return {} end
   return add_prefix_width(node, common.indent(config, node, state), true)
end

M.icon = function(config, node, state)
   if is_section(node) then return {} end
   return add_prefix_width(node, common.icon(config, node, state))
end

M.name = function(config, node, state)
   if is_section(node) then
      return {
         { text = (node:is_expanded() and FOLD_OPENED or FOLD_CLOSED) .. " ", highlight = highlights.EXPANDER },
         { text = node.name, highlight = highlights.ROOT_NAME },
         { text = " " .. #node.extra.entries, highlight = highlights.DIM_TEXT },
      }
   end
   if node.type == "directory" then
      return { text = shorten(node.name, space_left(node, state, 1)), highlight = highlights.DIRECTORY_NAME }
   end
   if node.type ~= "file" then return common.name(config, node, state) end
   return { text = node.name, highlight = status_highlight(node) }
end

M.parent_dir = function(_, node, state)
   local dir = vim.fs.dirname(node.extra.rel)
   if dir == "." or node.extra.grouped then return {} end
   local used = vim.fn.strdisplaywidth(node.name) + SPACE_BEFORE_DIR + STATUS_WIDTH
   return { text = " " .. shorten(dir, space_left(node, state, used)), highlight = highlights.DIM_TEXT }
end

M.change_status = function(_, node) return { text = node.extra.status .. " ", highlight = status_highlight(node) } end

return vim.tbl_deep_extend("force", common, M)
