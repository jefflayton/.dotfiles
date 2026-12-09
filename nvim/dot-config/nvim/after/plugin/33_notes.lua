vim.g["pencil#conceallevel"] = 0

vim.api.nvim_create_autocmd("FileType", {
	pattern = { "text", "markdown", "typst" },
	callback = function()
		vim.cmd("PencilSoft")
	end,
})

require("render-markdown").setup({ enabled = false })
vim.keymap.set("n", "<leader>r", "<cmd>RenderMarkdown toggle<cr>", { desc = "Toggle Markdown Render" })
vim.keymap.set("n", "<leader>ct", function()
	local l = vim.api.nvim_get_current_line()
	local n = l:find("%[ %]") and l:gsub("%[ %]", "[x]", 1) or l:gsub("%[[xX]%]", "[ ]", 1)
	vim.api.nvim_set_current_line(n)
end, { desc = "Toggle Checkbox" })
