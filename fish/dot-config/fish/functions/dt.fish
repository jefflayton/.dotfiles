function dt --description 'Pick a devtunnel with fzf and host it; extra args go to `devtunnel host` (e.g. dt -a)'
    # Inside rex, host in a floating "tunnel" pane (rex/…/tunnel.lua), which runs dt again with DT_INLINE set.
    if set -q REX_BLOCK; and not set -q DT_INLINE
        rex do tunnel host=(string escape -- $argv | string join ' ')
        return
    end

    if test (devtunnel user show --json 2>/dev/null | jq -r .status) != 'Logged in'
        devtunnel user login -g; or return
    end

    # One `port list` call per tunnel (~1s each), run in parallel.
    set -l pick (begin
            printf 'TUNNEL\tPORTS\tHOSTS\tDESCRIPTION\n'
            devtunnel list --json \
                | jq --raw-output0 '.tunnels[] | .tunnelId, (.hostConnections|tostring), .description' \
                | xargs -0 -n 3 -P 8 sh -c 'printf "%s\t%s\t%s\t%s\n" "$1" \
                    "$(devtunnel port list "$1" --json 2>/dev/null | jq -r "[.ports[].portNumber] | join(\",\")")" "$2" "$3"' _ \
                | sort
        end | column -t -s \t | fzf --header-lines 1 --prompt "host $argv> ")
    or return
    set -l id (string split -f1 ' ' -- $pick)
    echo "devtunnel host $id $argv"
    devtunnel host $id $argv
end
