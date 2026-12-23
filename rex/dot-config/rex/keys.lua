rex.bind("cmd+shift+,>cmd+shift+,", "client.config.reload")

rex.bind("ctrl+`", "client.quick_terminal.toggle")
rex.bind("cmd+shift+c", "pane.copy_mode.enter")

-- Pane Focus
rex.bind("cmd+shift+h", "focus_pane", { direction = "left" })
rex.bind("cmd+shift+j", "focus_pane", { direction = "down" })
rex.bind("cmd+shift+k", "focus_pane", { direction = "up" })
rex.bind("cmd+shift+l", "focus_pane", { direction = "right" })

-- Pane Splits
rex.unbind("cmd+shift+s")
rex.unbind("cmd+d")

rex.bind("cmd+shift+s", "client.mode.enter", { name = "split", once = true })
rex.bind("split/h", "pane.split", { direction = "left" })
rex.bind("split/j", "pane.split", { direction = "down" })
rex.bind("split/k", "pane.split", { direction = "up" })
rex.bind("split/l", "pane.split", { direction = "right" })

-- Pane Resize
rex.bind("cmd+shift+r", "client.mode.enter", { name = "resize" })
rex.bind("resize/h", "pane.resize", { direction = "left" })
rex.bind("resize/j", "pane.resize", { direction = "down" })
rex.bind("resize/k", "pane.resize", { direction = "up" })
rex.bind("resize/l", "pane.resize", { direction = "right" })

rex.bind("resize/shift+h", "pane.resize", { direction = "left", amount = 15 })
rex.bind("resize/shift+l", "pane.resize", { direction = "right", amount = 15 })

rex.bind("resize/=", "pane.balance")

-- Pane Move
-- cmd+shift+x ("exchange"); cmd+shift+m is the float toggle in floats.lua
rex.bind("cmd+shift+x", "client.mode.enter", { name = "move" })
rex.bind("move/h", "move_pane", { direction = "left" })
rex.bind("move/j", "move_pane", { direction = "down" })
rex.bind("move/k", "move_pane", { direction = "up" })
rex.bind("move/l", "move_pane", { direction = "right" })

rex.bind("move/f", "pane.float")

-- Floating terminal
rex.bind("cmd+shift+f", "pane.new_floating")

-- Rename (entered with leader r)
rex.bind("rename/t", "client.tab.rename")
rex.bind("rename/s", "session.rename")
rex.bind("rename/p", "pane.rename")

-- Leader: catch-all for misc one-shot binds (like nvim's <leader>)
rex.bind("cmd+shift+space", "client.mode.enter", { name = "leader", once = true })
rex.bind("leader/t", "tunnel")
rex.bind("leader/r", "client.mode.enter", { name = "rename", once = true })
