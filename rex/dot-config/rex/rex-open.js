// "Rex Open" droplet: hands files from Finder or `open -a "Rex Open" FILE...` to
// ~/.config/rex/rex-open.sh, which does the work, so editing that needs no rebuild.
// Built twice; "Rex DuckDB" also passes --duckdb. Rebuild only when this stub changes, with
// ~/.dotfiles/rex/build-apps.sh, then commit the apps (mise links them into ~/Applications).

const app = Application.currentApplication();
app.includeStandardAdditions = true;
const name = app.pathTo(this).toString().replace(/\/$/, "").split("/").pop().replace(/\.app$/, "");
const q = (s) => "'" + s.replace(/'/g, "'\\''") + "'";

function go(paths) {
  const script = app.systemAttribute("HOME") + "/.config/rex/rex-open.sh";
  try {
    const flags = name === "Rex DuckDB" ? ["--duckdb"] : [];
    app.doShellScript(["/bin/sh", script, ...flags, ...paths].map(q).join(" "));
  } catch (e) {
    app.displayAlert(name + " failed", { message: String(e) });
  }
}

function openDocuments(docs) {
  go(docs.map((d) => d.toString()));
}

function run() {
  go([]);
}
