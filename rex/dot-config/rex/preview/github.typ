// Markdown page with GitHub's layout and the terminal's colors, for preview.mjs. 1pt = 1 CSS px.
// Inputs: file and root (absolute), width and slice (pt), colors (JSON: fg, bg, red, green, ... as hex),
// local ("0" when image paths don't point at local files).
#import "@preview/cmarker:0.1.10"
#import "@preview/mitex:0.2.8": mitex

#let file = sys.inputs.file
#let width = float(sys.inputs.width) * 1pt
#let column = calc.min(width, 1012pt) // GitHub caps its reading column too
#let slice = float(sys.inputs.slice) * 1pt

// The terminal's own colors; the greys are its text color faded into its background.
#let term = json(bytes(sys.inputs.colors))
#let fade(amount) = color.mix((rgb(term.fg), amount), (rgb(term.bg), 100% - amount), space: rgb).to-hex()
#let c = (
  bg: term.bg, fg: term.fg, muted: fade(65%), border: fade(25%), subtle: fade(6%), code: fade(13%),
  note: term.blue, tip: term.green, important: term.magenta, warning: term.yellow, caution: term.red,
  comment: fade(55%), keyword: term.red, string: term.green, constant: term.magenta,
  function: term.blue, tag: term.cyan, variable: term.yellow,
)
#let col(k) = rgb(c.at(k))

#let theme = {
  let rule(scope, color) = (
    "<dict><key>scope</key><string>" + scope + "</string><key>settings</key><dict><key>foreground</key><string>"
      + color + "</string></dict></dict>"
  )
  bytes(
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?><plist version=\"1.0\"><dict><key>name</key><string>terminal</string><key>settings</key><array>"
      + "<dict><key>settings</key><dict><key>foreground</key><string>" + c.fg + "</string><key>background</key><string>" + c.subtle + "</string></dict></dict>"
      + rule("comment, punctuation.definition.comment", c.comment)
      + rule("keyword, storage, markup.deleted", c.keyword)
      + rule("string, punctuation.definition.string", c.string)
      + rule("constant, support, variable.language, entity.other.attribute-name, meta.mapping.key string", c.constant)
      + rule("entity.name.function, variable.function", c.function)
      + rule("entity.name.tag, markup.inserted", c.tag)
      + rule("variable.parameter, entity.name.type, entity.name.class", c.variable)
      + "</array></dict></plist>",
  )
}

#set text(font: ("SF NS", "Helvetica", "Arial"), size: 16pt, fill: col("fg"), top-edge: 0.8em, bottom-edge: -0.2em)
#set par(leading: 0.5em, spacing: 16pt)
#set block(spacing: 16pt)
#set list(marker: ([•], [◦], [▪]).map(m => text(size: 1.1em, m)), indent: 12pt, body-indent: 10pt, spacing: 12pt)
#set enum(indent: 8pt, body-indent: 8pt, spacing: 12pt)
#set raw(theme: theme)
#set table(stroke: 1pt + col("border"), inset: (x: 13pt, y: 8pt), fill: (_, y) => if y > 0 and calc.even(y) { col("subtle") })
#show table.cell.where(y: 0): strong
#show raw: set text(font: ("SF NS Mono", "Menlo", "DejaVu Sans Mono"), size: 13.6pt)
#show raw.where(block: false): it => box(fill: col("code"), radius: 6pt, inset: (x: 5pt), outset: (y: 3pt), it)
#show raw.where(block: true): it => block(fill: col("subtle"), radius: 6pt, inset: 16pt, width: 100%, it)
// Imported here so pages without a diagram don't load the 15 MB plugin. One that won't parse stays a code block.
#show raw.where(block: true, lang: "mermaid"): it => {
  import "@preview/merman:0.7.0": mermaid-result
  let result = mermaid-result(it.text, theme: "base", background: "transparent", site-config: (themeVariables: (
    darkMode: luma(col("bg")).components().first() < 50%, background: c.bg, mainBkg: fade(13%), primaryColor: fade(13%),
    primaryTextColor: c.fg, primaryBorderColor: c.muted, lineColor: c.muted, textColor: c.fg, edgeLabelBackground: c.bg,
  )))
  if not result.ok { return it }
  let diagram = image.with(bytes(result.svg), format: "svg")
  // An SVG px is 0.75pt, but here 1pt is a CSS px.
  layout(size => align(center, diagram(width: calc.min(size.width, measure(diagram()).width / 0.75))))
}
#show heading: it => {
  let size = (32pt, 24pt, 20pt, 16pt, 14pt, 13.6pt).at(it.level - 1)
  let ruled = it.level <= 2
  block(
    above: 24pt, below: 16pt, width: 100%,
    inset: (bottom: if ruled { 10pt } else { 0pt }),
    stroke: (bottom: if ruled { 1pt + col("border") }),
    text(size: size, weight: "semibold", fill: if it.level == 6 { col("muted") } else { col("fg") }, it.body),
  )
}

// "> [!NOTE]" becomes an <alert> marker that quote() looks for.
#let source = read(file).replace(
  regex("(?mi)^([ \t]*>[ \t]*)\[!(note|tip|important|warning|caution)\][ \t]*$"),
  m => m.captures.at(0) + "<alert kind=\"" + lower(m.captures.at(1)) + "\"></alert>\n" + m.captures.at(0),
)
// Every metadata value inside some content, in order.
#let metas(it) = {
  if it.func() == metadata { return (it.value,) }
  for child in it.at("children", default: ()) + (it.at("body", default: none), it.at("child", default: none)) {
    if type(child) == content { metas(child) } else { () }
  }
}
#let tagged(it, key) = metas(it).filter(v => type(v) == dictionary and key in v).map(v => v.at(key))

// Footnotes go at the end like on GitHub; numbers follow the order of first use.
#let note-names = source.matches(regex("\[\^([^\]\s]+)\](:?)")).filter(m => m.captures.at(1) == "").map(m => m.captures.at(0)).dedup()
#let label-mark(name) = {
  let i = note-names.position(n => n == name)
  if i == none { metadata((label: name)) } else { super(text(fill: col("note"), str(i + 1))) }
}
#let ref-text(mark, supplement: none) = {
  if supplement != none { supplement } else if mark.func() == metadata { "[@" + mark.value.label + "]" } else { mark }
}

#let quote-block(body, ..) = {
  let kind = tagged(body, "alert").at(0, default: none)
  block(
    width: 100%, inset: (left: 16pt, y: if kind == none { 0pt } else { 8pt }),
    stroke: (left: 4pt + col(if kind == none { "border" } else { kind })),
    if kind == none { text(fill: col("muted"), body) } else {
      text(fill: col(kind), weight: "medium", upper(kind.first()) + kind.slice(1))
      parbreak()
      body
    },
  )
}

#let img(src, alt: none, ..size) = {
  // Typst can't fetch URLs, so remote images show their alt text.
  if type(src) == str and (sys.inputs.local == "0" or src.contains(regex("^([a-z]+:|//)"))) {
    return box(stroke: 1pt + col("border"), radius: 6pt, inset: (x: 6pt), outset: (y: 3pt), text(fill: col("muted"), if alt in (none, "", []) { "image" } else { alt }))
  }
  if type(src) == str {
    src = src.replace(regex("[?#].*$"), "").replace("%20", " ")
    src = if src.starts-with("/") { sys.inputs.root + src } else { file.replace(regex("[^/]*$"), "") + src }
  }
  box(image(src, ..size))
}
#let dim(s) = {
  let m = s.match(regex("^\s*(\d+(?:\.\d+)?)\s*(%?)"))
  if m == none { auto } else { float(m.captures.at(0)) * if m.captures.at(1) == "%" { 1% } else { 1pt } }
}
// The pane isn't clickable, and a real link to a missing anchor would fail the compile.
#let link-text(dest, ..body) = text(fill: col("note"), underline(body.pos().at(0, default: if type(dest) == str { dest } else { [] })))
#let aligned(attrs, body) = {
  let to = (center: center, right: right).at(attrs.at("align", default: ""), default: none)
  if to == none { body } else { block(width: 100%, align(to, body)) }
}

#let (meta, body) = cmarker.render-with-metadata(
  source,
  metadata-block: "frontmatter-raw",
  raw-typst: false,
  smart-punctuation: false,
  math: mitex,
  task-list-marker: done => box(
    width: 13pt, height: 13pt, radius: 2.5pt, baseline: 1pt,
    fill: if done { col("note") }, stroke: 1pt + col(if done { "note" } else { "muted" }),
    if done { place(center + horizon, curve(stroke: 1.8pt + col("bg"), curve.move((0pt, 3.5pt)), curve.line((3pt, 6.5pt)), curve.line((8pt, 0pt)))) },
  ),
  scope: (
    image: img,
    link: link-text,
    label: label-mark,
    ref: ref-text,
    footnote: body => metadata((note: body)),
    quote: (block: false, body, ..) => quote-block(body),
    divider: () => block(above: 24pt, below: 24pt, width: 100%, height: 4pt, fill: col("border")),
  ),
  html: (
    alert: (attrs, _) => metadata((alert: attrs.kind)),
    a: (attrs, body) => if "href" in attrs { link-text(attrs.href, body) } else { body },
    img: ("void", attrs => img(
      attrs.at("src", default: "data:"), alt: attrs.at("alt", default: none),
      width: dim(attrs.at("width", default: "")), height: dim(attrs.at("height", default: "")),
    )),
    good: (_, body) => text(fill: col("tip"), body),
    bad: (_, body) => text(fill: col("caution"), body),
    wait: (_, body) => text(fill: col("warning"), body),
    p: aligned,
    div: aligned,
    kbd: (_, body) => box(fill: col("subtle"), stroke: 1pt + col("border"), radius: 6pt, inset: (x: 5pt), outset: (y: 2pt), text(size: 12pt, body)),
    details: (_, body) => body,
    summary: (_, body) => block[▾ #body],
  ),
)
#let doc = block(width: column, inset: 32pt, {
  if meta != "" { raw(meta, lang: "yaml", block: true) }
  body
  let notes = tagged(body, "note")
  if notes.len() > 0 {
    block(above: 24pt, below: 16pt, width: 100%, height: 1pt, fill: col("border"))
    set text(size: 12pt, fill: col("muted"))
    enum(..notes)
  }
})

// One tall page can exceed the terminal's image size limit, so cut it into seamless slices.
#set page(width: width, margin: 0pt, fill: col("bg"))
#context {
  let total = measure(doc).height
  for i in range(calc.max(1, calc.ceil(total / slice))) {
    page(height: calc.max(1pt, calc.min(slice, total - i * slice)), place(top + left, dx: (width - column) / 2, dy: -i * slice, box(width: column, height: total, doc)))
  }
}
