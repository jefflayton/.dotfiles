set -gx EDITOR nvim

## Aliases (shared with nushell)
source (status dirname)/aliases.fish

# Ripgrep
set -gx RIPGREP_CONFIG_PATH "$HOME/.config/ripgrep/.ripgreprc"

# ngrok has no fish completion (emits zsh) — omitted

# bat, used by delta
set --export BAT_CONFIG_DIR "$HOME/.config/bat"

# Added by OrbStack: command-line tools and integration
# This won't be added again if you remove it.
source ~/.orbstack/shell/init2.fish 2>/dev/null || :

# `fish -c` (nvim :!, fzf previews, scripts) inherits PATH from its parent
status is-interactive; or return

## Vi Key Bindings
set -g fish_key_bindings fish_vi_key_bindings
fish_default_key_bindings -M insert
fish_vi_key_bindings --no-erase insert
bind -M insert -m default 'KJ' cancel repaint-mode
bind -M visual -m default 'KJ' cancel repaint-mode
# Edit the command in nvim, like Claude's ctrl-g (:wq keeps the edit, :cq drops it)
for mode in default insert visual
    bind -M $mode ctrl-g edit_command_buffer
end

# mise is activated by conf.d/mise-activate.fish
# A broken project mise.toml makes hook-env fail; fall back to global tools
if not string match -q "*/mise/installs/*" $PATH
    mise env -C ~ -s fish 2>/dev/null | source
end

# Sources a command's init output, regenerated when the binary or a file argument changes
function __cached_init --argument-names name
    set -l cmd $argv[2..]
    command -q $cmd[1]; or return
    set -l bin (path resolve (command -s $cmd[1])); or return
    set -l key "# $bin $(path filter -f -- $cmd[2..] | path mtime)"
    set -l cache ~/.cache/fish/init-$name.fish
    if not read -l line <$cache 2>/dev/null; or test "$line" != "$key"
        mkdir -p ~/.cache/fish
        begin
            echo $key
            $cmd
        end >$cache
    end
    source $cache
end

## Zoxide
__cached_init zoxide zoxide init fish

## Oh My Posh (a mise tool, so after mise activate); session id stays per shell
__cached_init omp oh-my-posh init fish --config "$HOME/.config/ohmyposh/config.json"
set -gx POSH_SESSION_ID (uuidgen | string lower)

# omp 32 treats a trailing `\` as a syntax error instead of a line continuation
functions -q _omp_enter_key_handler; and begin
    # keep the first copy so re-sourcing this file doesn't fail (or wrap the wrapper)
    functions -q __omp_enter_orig; or functions -c _omp_enter_key_handler __omp_enter_orig
    function _omp_enter_key_handler
        if string match -qr '(?<!\\\\)(\\\\\\\\)*\\\\$' -- (commandline --current-buffer | string collect)
            commandline -i \n
        else
            __omp_enter_orig
        end
    end
end

# Repo aliases: `tma` goes to that repo under ~/dev. Same file as `prc tma#622` and rex/project.lua.
set -l aliases ~/.config/gh-dash/local/pr-chain-aliases
if test -f $aliases
    string match -rg '^([\w-]+)\s*=\s*[\w.-]+/([\w.-]+)\s*$' <$aliases | while read -l name; and read -l repo
        function $name --inherit-variable repo --description "cd to $repo"
            cd ~/dev/*/$repo
        end
    end
end

# Android Studio
set -gx ANDROID_HOME "$HOME/Library/Android/sdk"
fish_add_path -U "$ANDROID_HOME/emulator"
fish_add_path -U "$ANDROID_HOME/platform-tools"


# BEGIN opam configuration
# This is useful if you're using opam as it adds:
#   - the correct directories to the PATH
#   - auto-completion for the opam binary
# This section can be safely removed at any time if needed.
test -r ~/.opam/opam-init/init.fish && source ~/.opam/opam-init/init.fish > /dev/null 2> /dev/null; or true
# END opam configuration

__cached_init rex rex completion fish
__cached_init shifty shifty hook fish
fish_add_path ~/.local/bin
