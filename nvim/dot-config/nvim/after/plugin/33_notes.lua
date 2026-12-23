vim.g["pencil#conceallevel"] = 0

vim.api.nvim_create_autocmd("FileType", {
	pattern = { "text", "markdown", "typst" },
	callback = function()
		vim.cmd("PencilSoft")
	end,
})

-- Keep bullets at their source indent instead of markview's extra padding.
local flush = { add_padding = false }
local list_items = {
	marker_minus = flush,
	marker_plus = flush,
	marker_star = flush,
	marker_dot = flush,
	marker_parenthesis = flush,
}
require("markview").setup({
	experimental = { check_rtp = false },
	preview = { enable = false, enable_hybrid_mode = false, icon_provider = "mini" },
	markdown = { list_items = list_items },
	typst = { list_items = list_items },
})
vim.keymap.set("n", "<leader>r", "<cmd>Markview Toggle<cr>", { desc = "Toggle Markdown/Typst Render" })
vim.keymap.set("n", "<leader>R", "<cmd>Markview toggle<cr>", { desc = "Toggle Render (Buffer)" })

-- Rendered preview (GitHub style for markdown) in a Rex split. Updates on save; see rex/preview/preview.mjs.
local preview -- { block, file }
local function close_preview()
	if preview == nil then
		return false
	end
	local r = vim.system({ "rex", "block", "close", preview.block }):wait()
	preview = nil
	return r.code == 0
end
vim.keymap.set("n", "<leader>v", function()
	local file = vim.api.nvim_buf_get_name(0)
	local same = preview ~= nil and preview.file == file
	if close_preview() and same then
		return
	end
	if vim.env.REX_BLOCK == nil then
		return vim.notify("Preview needs a Rex pane", vim.log.levels.WARN)
	end
	if not vim.list_contains({ "markdown", "typst" }, vim.bo.filetype) or vim.fn.filereadable(file) == 0 then
		return vim.notify("Preview needs a saved markdown or typst file", vim.log.levels.WARN)
	end
	local script = vim.fn.expand("~/.config/rex/preview/preview.mjs")
	-- stylua: ignore
	local r = vim.system({
		"rex", "split", "-b", vim.env.REX_BLOCK, "--focus=false", "--label", "preview", "--json",
		"--", "node", script, file,
	}, { text = true }):wait()
	if r.code ~= 0 then
		return vim.notify(r.stderr, vim.log.levels.ERROR)
	end
	preview = { block = vim.json.decode(r.stdout).block_ids[1], file = file }
end, { desc = "Toggle Preview (Rex split)" })
vim.api.nvim_create_autocmd("VimLeavePre", { callback = close_preview })

vim.keymap.set("n", "<leader>c", function()
	local l = vim.api.nvim_get_current_line()
	local n = l:find("%[ %]") and l:gsub("%[ %]", "[x]", 1) or l:gsub("%[[xX]%]", "[ ]", 1)
	vim.api.nvim_set_current_line(n)
end, { desc = "Toggle Checkbox" })
