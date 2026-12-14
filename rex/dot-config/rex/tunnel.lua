-- Dev Tunnel: run `dt` (fish function) in a floating pane labelled "tunnel".
-- From the palette it takes no host args; `dt -a` in a rex shell calls this with host="-a".

rex.action{
  name  = "tunnel",
  title = "Dev Tunnel",
  args  = { host = "string?" },
  run   = function(ctx, args)
    -- host is already fish-escaped by dt; pause on failure so the error stays readable.
    local script = "dt " .. (args.host or "") .. "; or test $status -eq 130; or read -P 'press enter to close '"
    local node = rex.layout.block{
      flavor  = "com.superlogical.terminal.shell",
      options = { command = { "fish", "-c", script }, env = { DT_INLINE = "1" } },
    }
    node.block.label = "tunnel"
    local _, err = rex.session.new_layer{ bounds = { 0.1, 0.1, 0.8, 0.8 }, focus = true, layout = node }
    if err ~= nil then error(err, 0) end
  end,
}
