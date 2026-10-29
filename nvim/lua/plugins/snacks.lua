-- Snacks plugin configuration
-- Smooth scrolling is disabled for better performance
local constants = require("config.constants")

-- Snacks centers each header line on its own, which breaks multi-line art.
-- Pad every line to the same display width so the art stays aligned.
local function pad_lines(text)
  local lines = vim.split(text, "\n")
  local width = 0
  for _, line in ipairs(lines) do
    width = math.max(width, vim.fn.strdisplaywidth(line))
  end
  for i, line in ipairs(lines) do
    lines[i] = line .. string.rep(" ", width - vim.fn.strdisplaywidth(line))
  end
  return table.concat(lines, "\n")
end

return {
  -- Disable noice.nvim (replaced by snacks notifier/input)
  { "folke/noice.nvim", enabled = false },
  { "MunifTanjim/nui.nvim", enabled = false },

  -- Disable bufferline (use <leader>, for buffer picker instead)
  { "akinsho/bufferline.nvim", enabled = false },

  -- Disable unused plugins
  { "nvim-lua/plenary.nvim", enabled = false },
  -- tokyonight is the LazyVim default theme; we use dracula, so drop it entirely.
  -- Must set LazyVim's colorscheme first (below) or startup errors loading tokyonight.
  { "folke/tokyonight.nvim", enabled = false },
  -- catppuccin ships with LazyVim as an alternate theme; unused here.
  { "catppuccin/nvim", enabled = false },

  -- Tell LazyVim the active colorscheme so it stops requiring tokyonight at startup
  { "LazyVim/LazyVim", opts = { colorscheme = "dracula" } },

  {
    "folke/snacks.nvim",
    opts = {
      scroll = { enabled = false },
      indent = {
        enabled = true,
        char = "│",
        scope = { enabled = true },
      },
      notifier = { enabled = true },
      input = { enabled = true },
      styles = {
        notification = { border = "rounded" },
        notification_history = { border = "rounded" },
        input = { border = "rounded" },
      },
      picker = {
        sources = {
          explorer = {
            ignored = true,
            exclude = constants.exclude_patterns,
          },
          files = {
            ignored = true,
            exclude = constants.exclude_patterns,
          },
          -- <leader><leader> uses the smart source (buffers + MRU + files).
          -- It's a separate source, so the files excludes above don't apply;
          -- repeat them here or node_modules/dist/etc. leak into results.
          -- filter.cwd scopes the MRU/recent list to the project, otherwise
          -- vim.v.oldfiles floods results with files from every other repo.
          smart = {
            ignored = true,
            exclude = constants.exclude_patterns,
            filter = { cwd = true },
            -- Show MOST-RECENT files first, not lifetime favorites.
            -- The multi finder emits items already MRU-ordered (open buffers by
            -- lastused, then vim.v.oldfiles), exposed as `idx` ascending.
            -- On an empty query every item gets the same base score (1000), so
            -- with frecency OFF the `idx` tiebreak decides == pure recency.
            -- With frecency ON (snacks' default) each item gets a per-file
            -- bonus of up to ~7.6 that NEVER ties, so a long-time favorite like
            -- package.json pins to the top and the list looks frozen regardless
            -- of what you just opened. Turning frecency off is what makes this a
            -- real MRU list. sort_empty keeps the list ordered on empty query.
            sort = { fields = { "score:desc", "idx" } },
            matcher = {
              frecency = false, -- empty-query order = recency (idx), not frequency
              sort_empty = true, -- rank even on empty query
            },
          },
        },
      },
      dashboard = {
        preset = {
          header = pad_lines([[

           ⣸                        ⣇
          ⣠⣿⣄         ⣾  ⣷         ⣠⣿⣄
        ⣠⣾⣿⣿⣿⣷⡀       ⣿⣆⣰⣿       ⢀⣾⣿⣿⣿⣷⣄
     ⢀⣤⣾⣿⣿⣿⣿⣿⣿⣿⣦⣄⡀  ⢀⣸⣿⣿⣿⣿⣇⡀  ⢀⣠⣴⣿⣿⣿⣿⣿⣿⣿⣷⣤⡀
   ⣀⣴⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣦⣀
 ⠒⠘⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⠃⠒
   ⢹⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡏
    ⣿⣿⡿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡿⢿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡿⢿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⢿⣿⣿
    ⢹⠏ ⠈⣿⣿⣿⡿⢿⣿⣿⣿⠏  ⠹⣿⣿⣿⣿⣿⣿⣿⣿⠏  ⠹⣿⣿⣿⡿⢿⣿⣿⣿⠁ ⠹⡏
    ⠈   ⠸⣿⠏  ⢻⣿⡏    ⠸⣿⣿⣿⣿⣿⣿⠇    ⢹⣿⡟  ⠹⣿⠇   ⠁
         ⠛    ⠻      ⠹⣿⣿⣿⣿⠏      ⠟    ⠛
                      ⢻⣿⣿⡟
                       ⠃⠘

           ╭─────────────────────────╮
           │      D R A C U L A      │
           ╰─────────────────────────╯
               a dark theme for vim]]),
          pick = function(cmd, opts)
            return LazyVim.pick(cmd, opts)()
          end,
          -- stylua: ignore
          ---@type snacks.dashboard.Item[]
          keys = {
            { icon = " ", key = "f", desc = "Find File", action = ":lua Snacks.dashboard.pick('files')" },
            { icon = " ", key = "n", desc = "New File", action = ":ene | startinsert" },
            { icon = " ", key = "g", desc = "Find Text", action = ":lua Snacks.dashboard.pick('live_grep')" },
            { icon = " ", key = "r", desc = "Recent Files", action = ":lua Snacks.dashboard.pick('oldfiles')" },
            { icon = " ", key = "c", desc = "Config", action = ":lua Snacks.dashboard.pick('files', {cwd = vim.fn.stdpath('config')})" },
            { icon = " ", key = "s", desc = "Restore Session", section = "session" },
            { icon = " ", key = "x", desc = "Lazy Extras", action = ":LazyExtras" },
            { icon = "󰒲 ", key = "l", desc = "Lazy", action = ":Lazy" },
            { icon = " ", key = "q", desc = "Quit", action = ":qa" },
          },
        },
      },
    },
  },
}
