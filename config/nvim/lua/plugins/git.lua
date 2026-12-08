return {
   {
      "lambdalisue/gin.vim",
      dependencies = {
         { "vim-denops/denops.vim" },
      },
      cmd = {
         "Gin",
         "GinBuffer",
         "GinBranch",
         "GinBrowse",
         "GinCd",
         "GinLcd",
         "GinTcd",
         "GinChaperon",
         "GinDiff",
         "GinEdit",
         "GinLog",
         "GinPatch",
         "GinReflog",
         "GinStash",
         "GinStatus",
         "GinTag",
      },
      init = function()
         vim.g.gin_proxy_disable_editor = true
         vim.env.GIT_EDITOR = ("nvr --servername %s --remote-wait -c 'lua require(\"modules.git_editor\").attach()'"):format(
            vim.v.servername
         )
      end,
      config = function()
         require("denops-lazy").load("gin.vim")

         -- Echo git output without raising 'cmdheight'. noice shows the messages.
         -- Source the original file first, so loading it later can't overwrite this function.
         vim.cmd.runtime("autoload/gin/indicator/echo.vim")
         vim.cmd([[
            function! gin#indicator#echo#write(id, chunk) abort
               if len(a:chunk) is# 0
                  return
               endif
               redraw | echo join(a:chunk, "\n")
            endfunction
         ]])
      end,
   },
   {
      "lewis6991/gitsigns.nvim",
      event = { "GitFileOnce", "GitCwdOnce" },
      opts = {},
   },
}
