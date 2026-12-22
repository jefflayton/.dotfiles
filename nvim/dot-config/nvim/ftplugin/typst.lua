require("mini.pairs").map_buf(0, "i", "$", { action = "closeopen", pair = "$$", neigh_pattern = "[^\\]." })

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
