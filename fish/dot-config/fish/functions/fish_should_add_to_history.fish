function fish_should_add_to_history --description 'Keep secrets typed into `fnox set KEY VALUE` out of history'
    # Defining this replaces fish's own rule, so keep skipping commands that start with a space.
    string match -qr '^\s' -- "$argv"; and return 1
    string match -qr '\bfnox\b.*\s(set|s)\s' -- "$argv"; and return 1
    return 0
end
