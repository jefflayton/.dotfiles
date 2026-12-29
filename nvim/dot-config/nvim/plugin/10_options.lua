vim.g.mapleader = " "
vim.g.maplocalleader = ";"

-- Formatting
vim.o.number = true
vim.o.relativenumber = true
vim.o.tabstop = 4
vim.o.softtabstop = 4
vim.o.shiftwidth = 4
vim.o.expandtab = true
vim.o.smartindent = true
vim.o.scrolloff = 8

vim.o.swapfile = false

vim.o.mouse = "a"

-- Over ssh (e.g. rex remotes), sync clipboard to the local machine via OSC 52.
-- Paste reads from the unnamed register since terminals rarely answer OSC 52 queries.
-- Locally, leave vim.g.clipboard unset so nvim uses pbcopy/pbpaste.
-- Rex remotes set no SSH_* vars, and their pbpaste fails (no GUI pasteboard), so detect that too.
-- NVIM_REMOTE=1 forces it. ponytail: ~ms probe at startup, cache it if it ever matters.
local function pasteboard_broken()
  return vim.fn.executable("pbpaste") == 1 and vim.system({ "pbpaste" }):wait().code ~= 0
end
if vim.env.SSH_CONNECTION or vim.env.SSH_TTY or vim.env.NVIM_REMOTE or pasteboard_broken() then
  -- Ask the terminal for the real clipboard (OSC 52 query). If it never answers, fall back to
  -- the unnamed register, and stop asking so later pastes aren't delayed.
  local no_reply = false
  local function paste()
    if not no_reply then
      local got
      local id = vim.api.nvim_create_autocmd("TermResponse", {
        callback = function(ev)
          local enc = ev.data.sequence:match("\027%]52;%w*;([A-Za-z0-9+/=]*)")
          if enc then
            got = vim.base64.decode(enc)
            return true
          end
        end,
      })
      vim.api.nvim_ui_send("\027]52;c;?\027\\")
      vim.wait(500, function() return got ~= nil end)
      pcall(vim.api.nvim_del_autocmd, id)
      if got then return { vim.split(got, "\n"), "v" } end
      no_reply = true
    end
    return { vim.fn.split(vim.fn.getreg(""), "\n"), vim.fn.getregtype("") }
  end
  vim.g.clipboard = {
    name = "OSC 52",
    copy = {
      ["+"] = require("vim.ui.clipboard.osc52").copy("+"),
      ["*"] = require("vim.ui.clipboard.osc52").copy("*"),
    },
    paste = { ["+"] = paste, ["*"] = paste },
  }
end
vim.o.clipboard = "unnamedplus"

-- Case insensitive searching
vim.o.ignorecase = true
vim.o.hlsearch = false
vim.o.smartcase = true

-- Terminal Colors
vim.o.termguicolors = true

vim.o.conceallevel = 0
vim.g.vim_json_conceal = 0

-- For Deno
vim.g.markdown_fenced_languages = {
	"ts=typescript",
}

-- Diable auto comment on newlines after a comment
vim.o.formatoptions = "rqnl1j"
-- Don't auto-wrap comments and don't insert comment leader after hitting 'o'.
-- Do on `FileType` to always override these changes from filetype plugins.
vim.api.nvim_create_autocmd("FileType", {
	pattern = "*",
	callback = function()
		vim.opt.formatoptions:remove({ "c", "r", "o" })
	end,
})

vim.o.spelloptions = "camel"

vim.diagnostic.config({
	-- Show signs on top of any other sign, but only for warnings and errors
	signs = { priority = 9999, severity = { min = "WARN", max = "ERROR" } },

	-- Show all diagnostics as underline
	underline = { severity = { min = "HINT", max = "ERROR" } },

	virtual_lines = false,
	virtual_text = {
		current_line = true,
		severity = { min = "ERROR", max = "ERROR" },
	},

	update_in_insert = false,

	float = { border = "single" },
})

require("vim._core.ui2").enable({
	enable = true,
	msg = {
		---@type 'cmd'|'msg' Where to place regular messages, either in the
		---cmdline or in a separate ephemeral message window.
		target = "cmd",
		timeout = 4000,
	},
})
