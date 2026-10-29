-- Silicon - Code Screenshot Tool
-- Generate beautiful code screenshots with syntax highlighting
-- Usage: :Silicon (in visual mode to capture selection)
-- Automatically copies to clipboard

return {
  "michaelrommel/nvim-silicon",
  lazy = true,
  cmd = "Silicon",
  main = "nvim-silicon",
  opts = {
    to_clipboard = true,
    -- Built-in Dracula theme to match the editor and kitty.
    theme = "Dracula",
    background = "#282A36",
    line_offset = function(args)
      return args.line1
    end,
  },
}
