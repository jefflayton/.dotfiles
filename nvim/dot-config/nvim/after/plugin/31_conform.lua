local utils = require("utils")

local js_formatter = utils.tool_decider({
	{ paths = { "deno.json", "deno.jsonc" }, tools = { "deno_fmt" } },
	{ paths = { ".oxfmtrc.json", ".oxfmtrc.jsonc", "oxfmt.config.ts", "oxfmt.config.mts" }, tools = { "oxfmt" } },
	{
		paths = {
			".prettierrc",
			".prettierrc.json",
			".prettierrc.yml",
			".prettierrc.yaml",
			".prettierrc.json5",
			".prettierrc.js",
			".prettierrc.ts",
			".prettierrc.mjs",
			".prettierrc.cjs",
			".prettierrc.mts",
			".prettierrc.cts",
			".prettier.config.js",
			".prettier.config.ts",
			".prettier.config.mjs",
			".prettier.config.cjs",
			".prettier.config.mts",
			".prettier.config.cts",
			".prettierrc.toml",
		},
		tools = { "prettier" },
	},
})

local sql_formatter = utils.tool_decider({
	{ paths = { "postgres-language-server.jsonc" }, tools = { "postgres-language-server" } },
	{ tools = { "sqlfluff" } },
})

-- Bottom-up so earlier hunks' line numbers stay valid
local function format_hunks(bufnr)
	local hunks = require("gitsigns").get_hunks(bufnr) or {}
	for i = #hunks, 1, -1 do
		local h = hunks[i]
		if h.type ~= "delete" then
			local last = h.added.start + h.added.count - 1
			require("conform").format({
				bufnr = bufnr,
				range = { start = { h.added.start, 0 }, ["end"] = { last, 0 } },
				timeout_ms = 500,
				lsp_format = "fallback",
			})
		end
	end
end

local function detected_indent_args(bufnr)
	for _, line in ipairs(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)) do
		if line:match("^\t") then
			return { "--use-tabs" }
		end
		local ws = line:match("^( +)[^%s*]")
		if ws and #ws >= 2 then
			return { "--indent-width=" .. #ws }
		end
	end
	return {}
end

require("conform").setup({
	format_on_save = function(bufnr)
		if vim.b[bufnr].disable_autoformat or vim.g.disable_autoformat then
			return
		end
		if vim.g.format_changed_lines_only then
			format_hunks(bufnr)
			return
		end
		return { timeout_ms = 500, lsp_format = "fallback" }
	end,
	formatters_by_ft = {
		c = { "clang-format" },
		css = js_formatter,
		go = { "goimports", "gofmt" },
		html = js_formatter,
		javascript = js_formatter,
		javascriptreact = js_formatter,
		json = js_formatter,
		jsonc = js_formatter,
		nix = { "nixfmt" },
		objc = { "clang-format" },
		ocaml = { "ocamlformat", "ocp-indent" },
		odin = { "odinfmt" },
		lua = { "stylua" },
		roc = { "roc" },
		rust = { "rustfmt" },
		sql = sql_formatter,
		svelte = { "prettier" },
		swift = { "swift" },
		toml = { "oxfmt" },
		typescript = js_formatter,
		typescriptreact = js_formatter,
		typst = { "typstyle" },
		xml = { "xmlformatter" },
		yaml = js_formatter,
		zig = { "zigfmt" },
	},
	formatters = {
		deno_fmt = {
			append_args = function(_, ctx)
				local args = vim.deepcopy(vim.g.deno_fmt_args or {})
				if vim.g.format_changed_lines_only then
					vim.list_extend(args, detected_indent_args(ctx.buf))
				end
				return args
			end,
		},
		["clang-format"] = {
			args = { "-assume-filename", "$FILENAME", "--style", "{BasedOnStyle: llvm, IndentWidth: 4}" },
		},
		["postgres-language-server"] = {
			command = "postgres-language-server",
			args = { "format", "--write", "$FILENAME" },
			stdin = false,
		},
	},
})

vim.o.formatexpr = "v:lua.require'conform'.formatexpr()"
