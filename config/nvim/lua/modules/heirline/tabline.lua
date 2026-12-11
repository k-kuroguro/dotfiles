local lib = require("heirline-components.all")

-- Session restore or scope.nvim may relist neo-tree buffers,
-- so exclude them from the tabline regardless of 'buflisted'.
do
   local buffer = require("heirline-components.buffer")
   local is_valid = buffer.is_valid
   buffer.is_valid = function(bufnr)
      if bufnr and bufnr ~= 0 and vim.api.nvim_buf_is_valid(bufnr) and vim.bo[bufnr].filetype == "neo-tree" then
         return false
      end
      return is_valid(bufnr)
   end
end

local function get_neo_tree_win()
   for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      local buf = vim.api.nvim_win_get_buf(win)
      if vim.bo[buf].filetype == "neo-tree" and vim.api.nvim_win_get_config(win).relative == "" then return win end
   end
end

local function get_diffview_panel_win()
   for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "DiffviewFiles" then return win end
   end
end

local diffview_title = {
   condition = function() return get_neo_tree_win() == nil and get_diffview_panel_win() ~= nil end,
   {
      provider = function()
         local win = get_diffview_panel_win()
         local title = "Source Control"
         local width = vim.api.nvim_win_get_width(win)
         local left = math.floor((width - #title) / 2)
         local hl = win == vim.api.nvim_get_current_win() and "NeoTreeTabActive" or "NeoTreeTabActiveNC"
         return "%#" .. hl .. "#" .. (" "):rep(left) .. title .. (" "):rep(width - #title - left)
      end,
   },
   { provider = "%#TabLineFill# " },
}

local source_selector = {
   condition = function() return get_neo_tree_win() ~= nil and vim.t.neo_tree_selector ~= nil end,
   {
      provider = function()
         local focused = get_neo_tree_win() == vim.api.nvim_get_current_win()
         local hl = focused and "NeoTreeTabActive" or "NeoTreeTabActiveNC"
         return (vim.t.neo_tree_selector:gsub("%%#NeoTreeTabActive#", "%%#" .. hl .. "#"))
      end,
   },
   { provider = "%#TabLineFill# " },
}

local tabpages = {
   condition = function() return #vim.api.nvim_list_tabpages() > 1 end,
   lib.heirline.make_tablist({
      provider = lib.provider.tabnr(),
      hl = function(self) return lib.hl.get_attributes(lib.heirline.tab_type(self, "buffer"), true) end,
   }),
}

local function buffers()
   local core_utils = require("heirline-components.core.utils")
   local surround = core_utils.surround
   core_utils.surround = function(separator, ...) return surround(separator == "tab" and { "", "" } or separator, ...) end
   local ok, component =
      pcall(lib.component.tabline_buffers, { close_button = false, padding = { left = 0, right = 1 } })
   core_utils.surround = surround
   assert(ok, component)
   return component
end

return {
   source_selector,
   diffview_title,
   buffers(),
   lib.component.fill({ hl = { bg = "tabline_bg" } }),
   tabpages,
}
