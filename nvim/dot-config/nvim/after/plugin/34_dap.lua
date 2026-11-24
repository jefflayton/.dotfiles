-- Helpers --
local pickArgs = function()
	local args_string = vim.fn.input("Program arguments: ")
	return vim.split(args_string, " ", { trimempty = true })
end

local pickFiles = function(exe)
	return function()
		return coroutine.create(function(coro)
			-- Get executable files asynchronously
			local title = "Files"
			local command = { "fd" }
			if exe then
				title = "Executables"
				table.insert(command, "--type")
				table.insert(command, "f")
				table.insert(command, "--no-ignore")
				table.insert(command, "--exclude")
				table.insert(command, ".zig-cache")
				table.insert(command, ".")
				table.insert(command, "zig-out/bin")
			else
				table.insert(command, "--ignore")
			end

			local result = vim.system(command, { text = true }):wait()

			if result.code ~= 0 then
				coroutine.resume(coro, nil)
				return
			end

			local items = {}
			for line in result.stdout:gmatch("[^\r\n]+") do
				if line ~= "" then
					table.insert(items, line)
				end
			end

			local pick = require("mini.pick")
			pick.start({
				source = {
					items = items,
					name = title,
				},
				mappings = {
					select = {
						char = "<CR>",
						func = function()
							local selected = pick.get_picker_matches().current
							if selected then
								pick.stop()
								coroutine.resume(coro, selected)
							end
						end,
					},
					esc = {
						char = "<ESC>",
						func = function()
							pick.stop()
							coroutine.resume(coro, nil)
						end,
					},
				},
				options = {
					prompt = "Path to executable: ",
				},
			})
		end)
	end
end

-- Config --
local dm = require("debugmaster")

dm.plugins.ui_auto_toggle.enabled = true
dm.plugins.osv_integration.enabled = true

vim.keymap.set({ "n", "v" }, "<leader>d", dm.mode.toggle, { nowait = true, desc = "DAP: Enter Debug Mode" })
vim.api.nvim_set_hl(0, "dCursor", { bg = "#a6e3a1", fg = "#1e1e2e" })

local dap = require("dap")

-- JavaScript/TypeScript
-- Installed by mise: "github:microsoft/vscode-js-debug"
local js_debug_script =
	vim.fn.expand("~/.local/share/mise/installs/github-microsoft-vscode-js-debug/latest/src/dapDebugServer.js")
dap.adapters["pwa-node"] = {
	type = "server",
	host = "localhost",
	port = "${port}",
	executable = {
		command = "node",
		args = { js_debug_script, "${port}" },
	},
	options = {
		initialize_timeout_sec = 20,
	},
}
dap.adapters.node = dap.adapters["pwa-node"]

dap.configurations.javascript = {
	{
		type = "pwa-node",
		request = "launch",
		name = "Node: Launch file",
		program = "${file}",
		cwd = "${workspaceFolder}",
		skipFiles = {
			"<node_internals>/**",
			"**/node_modules/**",
		},
	},
	{
		type = "pwa-node",
		request = "attach",
		name = "Node: Attach to a Process",
		cwd = "${workspaceFolder}",
		address = "localhost",
		port = 9229,
		processId = require("dap.utils").pick_process,
		skipFiles = {
			"<node_internals>/**",
			"**/node_modules/**",
		},
	},
	{
		name = "Debug with Firefox",
		type = "firefox",
		request = "launch",
		reAttach = true,
		url = "http://localhost:5173",
		webRoot = "${workspaceFolder}/src",
		firefoxExecutable = "/Applications/Zen.app",
	},
	-- Deno
	{
		type = "pwa-node",
		request = "attach",
		name = "Attach: Supabase Edge Runtime",
		address = "127.0.0.1",
		port = 8083,
		attachSimplePort = 8083,
		continueOnAttach = true,
		cwd = "${workspaceFolder}",
		sourceMaps = true,
		smartStep = true,
		skipFiles = {
			"<node_internals>/**",
			"**/node_modules/**",
		},
		-- edge runtime source maps carry paths relative to the compile root,
		-- so the pattern must be relative too
		sourceMapPathOverrides = {
			["functions/*"] = "${workspaceFolder}/supabase/functions/*",
		},
	},
	{
		type = "pwa-node",
		request = "launch",
		name = "Deno: Launch file",
		runtimeExecutable = "deno",
		runtimeArgs = {
			"run",
			"--inspect-wait",
			"--allow-all",
		},
		program = "${file}",
		cwd = "${workspaceFolder}",
		attachSimplePort = 9229,
	},
}

dap.configurations.typescript = dap.configurations.javascript
dap.configurations.svelte = dap.configurations.javascript

-- C/C++/Zig
local codelldb = vim.fn.exepath("codelldb")
dap.adapters.codelldb = {
	type = "executable",
	command = codelldb,
}

dap.configurations.c = {
	{
		name = "Launch file",
		type = "codelldb",
		request = "launch",
		cwd = "${workspaceFolder}",
		program = pickFiles(true),
		args = pickArgs,
		stopOnEntry = false,
	},
	{
		name = "Launch file with stdin redirect",
		type = "codelldb",
		request = "launch",
		cwd = "${workspaceFolder}",
		program = pickFiles(true),
		args = pickArgs,
		stdio = pickFiles(false),
		stopOnEntry = false,
	},
}
dap.configurations.cpp = dap.configurations.c
dap.configurations.zig = {
	{
		name = "Debug Zig",
		type = "codelldb",
		request = "launch",
		cwd = "${workspaceFolder}",
		program = pickFiles(true),
		args = pickArgs,
		stopOnEntry = false,
		runInTerminal = false,
	},
}

-- Go
dap.adapters.delve = {
	type = "server",
	port = "${port}",
	executable = { command = "dlv", args = { "dap", "-l", "127.0.0.1:${port}" } },
}
dap.configurations.go = {
	{ name = "Debug package", type = "delve", request = "launch", program = "${fileDirname}" },
	{ name = "Debug test", type = "delve", request = "launch", mode = "test", program = "${fileDirname}" },
}

-- OCaml
dap.adapters.earlybird = {
	type = "executable",
	command = "earlybird",
}
dap.configurations.ocaml = {
	{
		name = "OCaml Debug",
		type = "earlybird",
		request = "launch",
		stopOnEntry = true,
		onlyDebugGlob = "<${workspaceFolder}/**/*>",
		yieldSteps = 1024,
		cwd = "${workspaceFolder}",
	},
}
