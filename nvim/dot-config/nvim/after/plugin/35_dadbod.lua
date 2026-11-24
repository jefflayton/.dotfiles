-- Per-project dadbod-ui: connections come from the project's .nvim.lua (vim.g.dbs, see lua/db.lua),
-- and connections added in the UI plus saved queries are stored per project.
-- A plain .env DATABASE_URL / DB_UI_* still comes from dadbod-ui's own dotenv support.
local local_config = require("local_config")

-- Project = the .nvim.lua's directory, else the repo root, else cwd. Returns true if it changed.
local function set_project()
	local config = local_config.lookup()
	local cwd = vim.fn.getcwd()
	local root = config and vim.fs.dirname(config) or vim.fs.root(cwd, { ".git", ".jj" }) or cwd
	local location = vim.fn.stdpath("data") .. "/db_ui/" .. root:gsub("/", "%%")
	local changed = vim.g.db_ui_save_location ~= location
	vim.g.db_ui_save_location = location
	return changed
end

-- Scratch in-memory DuckDB in every project, for :DuckQuery. Vimscript, so Lua-function URLs in g:dbs aren't round-tripped.
local function add_duckdb()
	vim.cmd([[
		if !exists('g:dbs') | let g:dbs = [] | endif
		if type(g:dbs) == v:t_list | call add(g:dbs, {'name': 'duckdb', 'url': 'duckdb:'}) | else | let g:dbs.duckdb = 'duckdb:' | endif
	]])
end

-- init.lua already sourced this project's .nvim.lua.
set_project()
add_duckdb()

-- New dadbod-ui query on the duckdb connection that selects the current file (csv, parquet, json...), and run it.
vim.api.nvim_create_user_command("DuckQuery", function()
	local file = vim.fn.expand("%:p")
	if file == "" then
		return vim.notify("DuckQuery: buffer has no file", vim.log.levels.WARN)
	end
	local key = "duckdb_g:dbs"
	vim.fn["db_ui#connections_list"]()
	if vim.tbl_isempty(vim.fn["db_ui#get_conn_info"](key)) then
		return vim.notify("DuckQuery: no duckdb connection in dadbod-ui", vim.log.levels.WARN)
	end
	vim.cmd.edit(vim.fn.tempname() .. "-" .. vim.fn.fnamemodify(file, ":t:r") .. ".sql")
	vim.b.dbui_db_key_name = key
	vim.api.nvim_buf_set_lines(0, 0, -1, false, { ("SELECT * FROM '%s';"):format((file:gsub("'", "''"))) })
	vim.fn["db_ui#find_buffer"]()
	vim.cmd.write() -- dadbod-ui runs the query on save
end, { desc = "Query current file with DuckDB in dadbod-ui" })

vim.api.nvim_create_autocmd("DirChanged", {
	callback = function()
		if not set_project() then
			return
		end
		vim.g.dbs = nil
		local_config.source()
		add_duckdb()
		-- Close and drop the old project's drawer so the next :DBUI shows this project only.
		-- (These functions exist only once dadbod-ui has been opened.)
		if vim.fn.exists("*db_ui#reset_state") == 1 then
			vim.fn["db_ui#close"]()
			vim.fn["db_ui#reset_state"]()
		end
	end,
})
