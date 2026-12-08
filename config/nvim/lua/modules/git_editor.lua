local M = {}

function M.attach()
   local buf = vim.api.nvim_get_current_buf()
   vim.bo[buf].bufhidden = "delete"

   -- Reuse noice's LSP progress style to show a spinner while git waits.
   local config = require("noice.config").options.lsp.progress
   local format = require("noice.text.format").format
   local manager = require("noice.message.manager")
   local message = require("noice.message")("lsp", "progress")
   message.opts.progress = { title = "Waiting for " .. vim.fn.expand("%:t") }

   local timer = assert(vim.uv.new_timer())
   timer:start(0, config.throttle, vim.schedule_wrap(function() manager.add(format(message, config.format)) end))
   vim.api.nvim_create_autocmd("BufDelete", {
      buffer = buf,
      once = true,
      callback = function()
         timer:close()
         manager.remove(message)
      end,
   })
end

return M
