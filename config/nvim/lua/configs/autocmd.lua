do
   local id
   local done = false
   id = vim.api.nvim_create_autocmd({
      "BufReadPost",
      "BufNewFile",
      "BufWritePost",
   }, {
      callback = function(args)
         vim.schedule(function()
            if done then return end
            if not vim.api.nvim_buf_is_valid(args.buf) then return end

            local file = vim.api.nvim_buf_get_name(args.buf)
            if file == "" or vim.bo[args.buf].buftype == "nofile" then return end

            if vim.fn.executable("git") ~= 1 then
               done = true
               vim.api.nvim_del_autocmd(id)
               return
            end

            vim.fn.system({
               "git",
               "-C",
               vim.fs.dirname(file),
               "rev-parse",
               "--is-inside-work-tree",
            })

            if vim.v.shell_error ~= 0 then return end

            done = true
            vim.api.nvim_exec_autocmds("User", {
               pattern = "GitFileOnce",
               modeline = false,
            })
            vim.api.nvim_del_autocmd(id)
         end)
      end,
   })
end

do
   local id
   local done = false
   id = vim.api.nvim_create_autocmd({
      "VimEnter",
      "DirChanged",
   }, {
      callback = function()
         vim.schedule(function()
            if done then return end
            if vim.fn.executable("git") ~= 1 then
               done = true
               vim.api.nvim_del_autocmd(id)
               return
            end

            vim.fn.system({
               "git",
               "-C",
               vim.fn.getcwd(),
               "rev-parse",
               "--is-inside-work-tree",
            })

            if vim.v.shell_error ~= 0 then return end

            done = true
            vim.api.nvim_exec_autocmds("User", {
               pattern = "GitCwdOnce",
               modeline = false,
            })
            vim.api.nvim_del_autocmd(id)
         end)
      end,
   })
end

vim.api.nvim_create_autocmd({ "VimEnter", "DirChanged" }, {
   callback = function()
      vim.fn.system({
         "git",
         "-C",
         vim.fn.getcwd(),
         "rev-parse",
         "--is-inside-work-tree",
      })

      vim.g.is_in_git_repo = vim.v.shell_error == 0

      -- The statusline uses this name only when gitsigns_head is empty, as in a repository with no commits.
      -- Unlike gitsigns_head, it updates only on startup and cwd change, and is nil on a detached HEAD.
      local ref = vim.fn.systemlist({ "git", "-C", vim.fn.getcwd(), "symbolic-ref", "--quiet", "--short", "HEAD" })
      vim.g.git_symbolic_head = vim.v.shell_error == 0 and ref[1] or nil
   end,
})
