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
vim.keymap.set("n", "<leader>c", function()
	local l = vim.api.nvim_get_current_line()
	local n = l:find("%[ %]") and l:gsub("%[ %]", "[x]", 1) or l:gsub("%[[xX]%]", "[ ]", 1)
	vim.api.nvim_set_current_line(n)
end, { desc = "Toggle Checkbox" })
