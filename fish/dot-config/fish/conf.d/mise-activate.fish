# Replaces Homebrew's vendor_conf.d/mise-activate.fish (same name wins).
# Only interactive shells pay for hook-env; `fish -c` keeps an inherited activated PATH.
if status is-interactive
    mise activate fish | source
else if not string match -q "*/mise/installs/*" $PATH
    mise activate fish --shims | source
end
