; extends

(invocation
  parameter: (term
    value: (literal) @injection.content)
  (#offset! @injection.content 0 1 0 -1)
  (#set! injection.language "sql")
  (#set! injection.include-children true))
