vim.opt_local.conceallevel = 0

-- `C` surrounding: fenced code block, prompts for the language.
vim.b.minisurround_config = {
	custom_surroundings = {
		C = {
			input = { "```[^\n]*\n().-()\n```" },
			output = function()
				local lang = require("mini.surround").user_input("Language")
				if lang then
					return { left = "```" .. lang .. "\n", right = "\n```" }
				end
			end,
		},
	},
}
