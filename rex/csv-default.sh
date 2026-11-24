#!/bin/sh
# Make Rex DuckDB open .csv files. Rerun when Excel takes them back.
exec swift - <<'EOF'
import AppKit
import UniformTypeIdentifiers

let ws = NSWorkspace.shared
guard let app = ws.urlForApplication(withBundleIdentifier: "local.dotfiles.rex-duckdb") else {
    fatalError("Rex DuckDB isn't registered; run rex/build-apps.sh")
}
ws.setDefaultApplication(at: app, toOpen: .commaSeparatedText) { error in
    if let error { print(error); exit(1) }
    exit(0)
}
dispatchMain()
EOF
