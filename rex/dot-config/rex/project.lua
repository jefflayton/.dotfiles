-- project: pick a project and an optional ticket, and get a session with a tab per repo.
-- The session is named after the ticket, or the project without one. If the host already has a
-- session with that name, this goes to it instead of making another.
-- Projects: local/projects.lua. Repo aliases: ~/.config/gh-dash/local/pr-chain-aliases, shared
-- with PR review (prs.lua) and the fish commands that cd to a repo (config.fish).

local home = os.getenv("HOME")
local shell = "com.superlogical.terminal.shell"

local function repo_aliases()
  local out = {}
  local f = assert(io.open(home .. "/.config/gh-dash/local/pr-chain-aliases"))
  for line in f:lines() do
    local name, owner, repo = line:match("^([%w_-]+)%s*=%s*([%w_.-]+)/([%w_.-]+)%s*$")
    if name then out[name] = { owner = owner, repo = repo } end
  end
  f:close()
  return out
end

-- `run` is typed into a normal shell, so the shell is still there when the program exits.
-- shortcut: assumes the same home path on every host; Rex silently uses ~ for a missing dir.
local function pane(dir, run, label)
  local node = rex.layout.block{
    flavor  = shell,
    options = { cwd = home .. "/" .. dir, initial_input = run and run .. "\n" or nil },
  }
  node.block.label = label
  return node
end

rex.action{
  name  = "project",
  title = "Open Project",
  args  = { name = "string?", ticket = "string?" },
  run   = function(ctx, args)
    local ok, config = pcall(require, "local.projects")
    if not ok then error("no project list: ~/.config/rex/local/projects.lua", 0) end

    local name, ticket = args.name, args.ticket
    if name == nil then
      local items, why = {}, nil
      for _, p in ipairs(config.projects) do
        table.insert(items, { id = p.name, title = p.name, detail = p.host })
      end
      name, why = rex.ui.pick{ title = "Open project", items = items }
      if name == nil then
        if why == "cancelled" or why == "timeout" then return end
        error(why, 0)
      end
      local choice
      choice, why = rex.ui.pick{
        title = "Ticket for " .. name,
        placeholder = "Ticket number, or enter for none",
        items = { { id = "none", title = "No ticket" } },
        allow_other = true,
      }
      if choice == nil then
        if why == "cancelled" or why == "timeout" then return end
        error(why, 0)
      end
      if type(choice) == "table" then ticket = choice.text end
    end

    local project
    for _, p in ipairs(config.projects) do
      if p.name == name then project = p end
    end
    if project == nil then error("unknown project: " .. name, 0) end
    if ticket and ticket:match("^%d+$") then ticket = config.ticket_prefix .. ticket end
    local label = ticket or project.name

    -- Without a host, calls go to the machine the current session is on.
    local server = project.host and rex.server(project.host) or rex
    local list, err = server.call("session.list")
    if err ~= nil then error(err, 0) end
    for _, s in ipairs(list.sessions or {}) do
      if s.label == label then
        rex.client.queue("session.select", { session_id = s.session_id })
        return
      end
    end

    local repos = repo_aliases()
    local windows = { { window_label = project.root.label, layout = pane(project.root.dir, project.root.run) } }
    for _, tab in ipairs(project.tabs) do
      local r = repos[tab[2]] or error("unknown repo alias: " .. tab[2], 0)
      local base = config.dirs[r.owner] or error("no directory for " .. r.owner, 0)
      table.insert(windows, { window_label = tab[1], layout = pane(base .. "/" .. r.repo, tab.run) })
    end
    local session
    session, err = server.call("session.create", { label = label, initial_windows = windows })
    if err ~= nil then error(err, 0) end

    local sid, first = session.session_id, session.initial_windows[1].window_id
    -- an action can only act on sessions its stream is attached to
    _, err = server.call("session.attach", { session_id = sid })
    if err ~= nil then error(err, 0) end
    for _, f in ipairs(project.root.floats or {}) do
      local layer
      layer, err = server.session.new_layer{
        session_id = sid, window_id = first, bounds = { 0.225, 0.2, 0.55, 0.6 },
        layout = pane(project.root.dir, f.run, f.label),
      }
      if err ~= nil then error(err, 0) end
      -- cmd+shift+m (floats_toggle) brings it back
      _, err = server.session.set_layer_state{ session_id = sid, layer_id = layer.layer_id, state = "minimized" }
      if err ~= nil then error(err, 0) end
    end
    rex.client.queue("session.select", { session_id = sid, window_id = first })
  end,
}

rex.bind("leader/w", "project")
