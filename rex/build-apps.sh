#!/bin/sh
# Rebuild the Rex Open and Rex DuckDB droplets from rex-open.js. Commit both apps after.
# LaunchServices keys default apps on bundle IDs, which osacompile doesn't set.
set -eu
cd "$(dirname "$0")"
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
for pair in "Rex Open:rex-open" "Rex DuckDB:rex-duckdb"; do
  app="${pair%%:*}.app"
  osacompile -l JavaScript -o "$app" dot-config/rex/rex-open.js
  plutil -replace CFBundleIdentifier -string "local.dotfiles.${pair#*:}" "$app/Contents/Info.plist"
  codesign --force --sign - "$app"
  "$lsregister" -f "$app"
done
