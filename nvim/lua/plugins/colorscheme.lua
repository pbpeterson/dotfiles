-- Dracula color scheme (https://github.com/Mofiqul/dracula.nvim)
-- Kitty uses the official Dracula palette too (kitty/kitty.conf).
return {
  "Mofiqul/dracula.nvim",
  name = "dracula",
  lazy = false,
  priority = 1000,
  opts = {
    italic_comment = true,
    transparent_bg = false,
    show_end_of_buffer = false,
  },
  config = function(_, opts)
    require("dracula").setup(opts)
    vim.cmd.colorscheme("dracula")
  end,
}
