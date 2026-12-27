# unicode-backend-icu

[`unicode-protocol`](https://github.com/egao1980/unicode-protocol) backend over **ICU4C** via [`cl-stack-icu`](https://github.com/egao1980/cl-stack-icu).

## Capabilities

`:properties` `:normalize` `:nfkc-casefold` `:casefold` `:idna` `:script` `:emoji`
`:char-name` `:joining-type` `:breaks` `:uset`

```lisp
(asdf:load-system "unicode-backend-icu")  ; registers it: tier :cl-stack, chosen first
(normalize "café" :form :nfc)
(unicode-name #\A)                        ; "LATIN CAPITAL LETTER A"
(idna-name-to-ascii "bücher.de")
(make-unicode-set :pattern "[:Letter:]")
(make-break-iterator :grapheme)
```

## New in 0.3.0

- Joining_Type: `(joining-type #x628)` → `:d` (unicode-protocol 0.3.0). `int-property` answered the long alias `:dual-joining` before.

## Fixed in 0.2.2

- A break iterator frees its last text buffer when it is collected (each `map-breaks` call leaked one).
- Uses the cl-stack-icu 79.1.5 call helpers and `uidna-error` instead of local copies. Case mapping is about a third faster.

## Fixed in 0.2.1

- Break positions and `uset-span` / `uset-span-back` answer indices of the Lisp string, not ICU's UTF-16 offsets, and cover the text after a character outside the BMP. The spans honour `:start` and `:end`.
- A NUL no longer ends the text: `(normalize …)`, case mapping, breaks and IDNA see the whole string. `idna-name-to-ascii` of `a`, NUL, `b` answered `"a"`.
- A lone surrogate signals `unicode-invalid-code-point` in normalization and case mapping and `unicode-idna-error` in IDNA, not `cl-stack-icu:icu-error`. Breaks and sets take it as a code point.

## Notes (0.2.0)

- Tier 1 of the stack's order (cl-stack backend → native Lisp → pure Lisp). Loading registers it; `unicode-protocol` picks it over `unicode-backend-sbcl` and `unicode-backend-cl-unicode` whatever the load order. `(use-icu-backend)` sets it explicitly. Consumers depend on `cl-stack-unicode`, which brings this backend where cl-stack-icu has natives.
- Passes the shared `unicode-protocol/conformance` suite (run by this repo's test-op).
- IDNA: ICU's UTS #46 errors (`UIDNAInfo.errors`) signal `unicode-idna-error` with restarts `continue` (ICU's result) and `use-value`. Empty label and length errors only with the option `:verify-dns-length`. `idna-map` is the Map step alone, code point by code point.
- Unicode data is ICU's (cl-stack-icu 79.1).

## License

MIT
