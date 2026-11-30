vim.loader.enable()

local path_package = vim.fn.stdpath("data") .. "/site"
local mini_path = path_package .. "/pack/deps/start/mini.nvim"
if not vim.uv.fs_stat(mini_path) then
	vim.cmd('echo "Installing `mini.nvim`" | redraw')
	local clone_cmd = {
		"git",
		"clone",
		"--filter=blob:none",
		-- Uncomment next line to use 'stable' branch
		-- '--branch', 'stable',
		"https://github.com/nvim-mini/mini.nvim",
		mini_path,
	}
	vim.fn.system(clone_cmd)
	vim.cmd("packadd mini.nvim | helptags ALL")
	vim.cmd('echo "Installed `mini.nvim`" | redraw')
end

require("utils")
require("local_config").source()

-- Implement OSC7577 for session resuming
local token = vim.env.OSC7577_TOKEN
vim.env.OSC7577_TOKEN = nil

local session_dir = vim.fn.stdpath("state") .. "/sessions"

local function session_file()
	local file = vim.v.this_session
	if vim.startswith(file, session_dir .. "/") then
		return file
	end
	return ("%s/%d.vim"):format(session_dir, vim.uv.os_getpid())
end

local function save_session()
	if vim.g.SessionLoad then
		return
	end
	vim.fn.mkdir(session_dir, "p")
	pcall(vim.cmd.mksession, { vim.fn.fnameescape(session_file()), bang = true })
end

if token then
	vim.api.nvim_create_autocmd("VimEnter", {
		nested = true,
		callback = function()
			save_session()
			vim.api.nvim_create_autocmd("BufEnter", { nested = true, callback = save_session })
		end,
	})
	vim.api.nvim_create_autocmd("VimLeavePre", {
		nested = true,
		callback = function()
			-- Rex closing the pty exits with 1; :q exits with 0.
			if vim.v.exiting == 0 then
				os.remove(session_file())
			else
				save_session()
			end
		end,
	})
end

vim.api.nvim_create_autocmd("SessionWritePost", {
	callback = function()
		if not token then
			return
		end
		local argv = { "nvim", "-S", vim.v.this_session }
		for i, arg in ipairs(argv) do
			argv[i] = vim.base64.encode(arg)
		end
		-- This process is Neovim's server. The terminal runs its parent, the TUI.
		local body = ("pid=%d:time=%d:argv=%s"):format(vim.uv.os_getppid(), os.time(), table.concat(argv, ","))
		local mac = vim.fn.sha256(body .. ":" .. token)
		io.stderr:write("\27]7577;", body, ":mac=", mac, "\27\\")
	end,
})
