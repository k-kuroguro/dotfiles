local M = {}

local PENDING_VAR = "neo_tree_pending_source"

---@param opts resession.Extension.OnSaveOpts
---@return (string|false)[]?
function M.on_save(opts)
   local tabs = {}
   local found = false

   for i, tabpage in ipairs(vim.api.nvim_list_tabpages()) do
      local ok_pending, pending = pcall(vim.api.nvim_tabpage_get_var, tabpage, PENDING_VAR)
      tabs[i] = ok_pending and pending or false
      found = found or tabs[i] ~= false

      for _, winid in ipairs(vim.api.nvim_tabpage_list_wins(tabpage)) do
         local bufnr = vim.api.nvim_win_get_buf(winid)

         if vim.bo[bufnr].filetype == "neo-tree" then
            local ok, source = pcall(vim.api.nvim_buf_get_var, bufnr, "neo_tree_source")
            if ok then
               tabs[i] = source
               found = true
               break
            end
         end
      end
   end

   if found then return tabs end
end

local function show(source)
   vim.cmd("Neotree " .. source .. " show")
   vim.schedule(function()
      for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
         if vim.bo[bufnr].filetype == "neo-tree" then vim.bo[bufnr].buflisted = false end
      end
   end)
end

local function show_pending()
   local source = vim.t[PENDING_VAR]
   if not source then return end

   vim.t[PENDING_VAR] = nil
   show(source)
end

--- Restore neo-tree only in the current tab and defer the others until TabEnter to avoid switching tabs during session restore.
---@param data (string|false)[]?
function M.on_post_load(data)
   if not data then return end

   local current = vim.api.nvim_get_current_tabpage()
   for i, tabpage in ipairs(vim.api.nvim_list_tabpages()) do
      local source = data[i]
      if source then
         if tabpage == current then
            show(source)
         else
            vim.api.nvim_tabpage_set_var(tabpage, PENDING_VAR, source)
         end
      end
   end

   vim.api.nvim_create_autocmd("TabEnter", {
      group = vim.api.nvim_create_augroup("ResessionNeoTreePending", { clear = true }),
      callback = show_pending,
   })
end

return M
