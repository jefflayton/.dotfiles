-- Open PRs (gh-dash, sections per org) in a floating pane.
-- cmd+shift+o opens it, or focuses it if already open (hide with cmd+shift+m).

local function prs_layer()
  local v = rex.session.view{}
  for _, w in ipairs(v.windows or {}) do
    if w.window_id == v.active_window_id then
      for _, l in ipairs(w.layers or {}) do
        for _, b in ipairs(l.blocks or {}) do
          if b.label == "prs" and l.kind ~= "tiled" then return l end
        end
      end
    end
  end
end

rex.action{
  name  = "prs",
  title = "Pull Requests",
  run   = function(ctx, args)
    local layer = prs_layer()
    if layer ~= nil then
      rex.session.set_layer_state{ layer_id = layer.layer_id, state = "normal", focus = true }
      return
    end
    local node = rex.layout.block{
      flavor  = "com.superlogical.terminal.shell",
      options = { command = { "/bin/sh", "-c", "gh dash" } },
    }
    node.block.label = "prs"
    local _, err = rex.session.new_layer{ bounds = { 0.05, 0.05, 0.9, 0.9 }, focus = true, layout = node }
    if err ~= nil then error(err, 0) end
  end,
}

rex.bind("cmd+shift+o", "prs")

-- pr_open: type org/repo#123 or paste a PR URL, gh dash opens filtered to that PR (any state) in a float.
-- gh dash has no PR argument, so this runs it on a temp config whose only PR section is a search
-- (the exact number ranks first, but the search is fuzzy, so a few neighbours may follow).
local PR_SCRIPT = [[
cfg=$(mktemp -t gh-dash.XXXXXX) || exit 1
awk -v f="$1" '/^prSections:/{print "prSections:\n  - title: PR\n    filters: \"" f "\""; skip=1; next} /^[A-Za-z]/{skip=0} !skip' \
  "${XDG_CONFIG_HOME:-$HOME/.config}/gh-dash/config.yml" > "$cfg"
gh dash --config "$cfg"
rm -f "$cfg"
]]

rex.action{
  name  = "pr_open",
  title = "Open PR in GH Dash",
  run   = function(ctx, args)
    local text, why = rex.ui.input{
      title = "Open PR",
      placeholder = "org/repo#123 or PR URL",
      confirm = "Open",
    }
    if text == nil then
      if why == "cancelled" or why == "timeout" then return end
      error(why, 0)
    end
    local repo, num = text:match("^%s*([%w_.-]+/[%w_.-]+)#(%d+)%s*$")
    if not repo then repo, num = text:match("^%s*https?://[%w.-]+/([%w_.-]+/[%w_.-]+)/pull/(%d+)") end
    if not repo then error("expected org/repo#123 or a PR URL, got: " .. text, 0) end

    local node = rex.layout.block{
      flavor  = "com.superlogical.terminal.shell",
      options = { command = { "/bin/sh", "-c", PR_SCRIPT, "sh", ("repo:%s is:pr %s"):format(repo, num) } },
    }
    node.block.label = "pr " .. repo .. "#" .. num
    local r, err = rex.session.new_layer{ bounds = { 0.05, 0.05, 0.9, 0.9 }, focus = true, layout = node }
    if err ~= nil then error(err, 0) end
    -- The input dialog hands focus back to the old pane as it closes; reassert once it has.
    rex.exec({ "sleep", "0.2" })
    rex.session.set_layer_state{ layer_id = r.layer_id, state = "normal", focus = true }
  end,
}

-- pr_open is palette-only now; leader/p is pr_chain below.

-- pr_chain: type refs (alias#N, org/repo#N, PR URL or stack URL, space separated) and review them back-to-back in tuicr.
-- Aliases: ~/.config/gh-dash/local/pr-chain-aliases (see gh-dash/pr-chain.sh).
-- Pass refs to skip the prompt (gh-dash V does).
rex.action{
  name  = "pr_chain",
  title = "Review PR Chain",
  args  = { refs = "string?" },
  run   = function(ctx, args)
    local text, why = args.refs, nil
    if text == nil then
      text, why = rex.ui.input{
        title = "Review PRs",
        placeholder = "tma#622 tmw#154 org/repo/stack/573 ...",
        confirm = "Review",
      }
    end
    if text == nil then
      if why == "cancelled" or why == "timeout" then return end
      error(why, 0)
    end
    local cmd = { "/bin/sh", "-c", '"$HOME/.config/gh-dash/pr-chain.sh" "$@"; s=$?; [ $s -eq 0 ] || read -r _', "sh" }
    for ref in text:gmatch("%S+") do cmd[#cmd + 1] = ref end
    if #cmd == 4 then return end

    -- Side pane (pr-card.sh) follows the chain through a state file that pr-chain.sh updates.
    local state = (os.getenv("TMPDIR") or "/tmp/") .. "pr-chain-" .. os.time()
    local env = { PR_CHAIN_STATE = state }
    local node = rex.layout.block{
      flavor  = "com.superlogical.terminal.shell",
      options = { command = cmd, env = env },
    }
    node.block.label = "pr chain"
    local r, err = rex.session.new_layer{ bounds = { 0.05, 0.05, 0.9, 0.9 }, focus = true, layout = node }
    if err ~= nil then error(err, 0) end
    local card = rex.layout.block{
      flavor  = "com.superlogical.terminal.shell",
      options = { command = { "/bin/sh", "-c", 'exec "$HOME/.config/gh-dash/pr-card.sh"' }, env = env },
    }
    card.block.label = "pr card"
    local _, serr = rex.session.new_split{
      anchor_id = r.block_ids[1], direction = "horizontal", side = "after", ratio = 0.72, layout = card,
    }
    if serr ~= nil then error(serr, 0) end
    rex.exec({ "sleep", "0.2" })
    rex.session.set_layer_state{ layer_id = r.layer_id, state = "normal", focus = true }
  end,
}

rex.bind("leader/p", "pr_chain")
