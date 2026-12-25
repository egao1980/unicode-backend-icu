;;;; IDNA / UTS #46 — ICU UIDNA / classic Punycode examples.

(in-package #:unicode-backend-icu/tests)

(deftest idna-buecher-roundtrip
  (ok (string= (idna-name-to-ascii "bücher.de") "xn--bcher-kva.de"))
  (ok (string= (idna-name-to-unicode "xn--bcher-kva.de") "bücher.de")))

(deftest idna-ascii-identity
  (ok (string= (idna-name-to-ascii "example.com") "example.com"))
  (ok (string= (idna-name-to-unicode "example.com") "example.com")))

(deftest idna-label-apis
  (ok (string= (idna-label-to-ascii "bücher") "xn--bcher-kva"))
  (ok (string= (idna-label-to-unicode "xn--bcher-kva") "bücher")))

(deftest idna-map-options
  ;; Map/normalize path should honor STD3/transitional flags (smoke: non-empty + ASCII-safe).
  (let ((mapped (idna-map "Bücher")))
    (ok (string-equal mapped "bücher")))
  (ok (stringp (idna-map "Bücher" :std3 t)))
  (ok (stringp (idna-map "Bücher" :transitional t))))

(deftest idna-japanese
  ;; 日本語.jp — smoke: ASCII form is xn--…
  (let ((a (idna-name-to-ascii "日本語.jp")))
    (ok (search "xn--" a))
    (ok (search ".jp" a))))

(deftest idna-errors-signal
  ;; ICU reports UTS #46 errors in UIDNAInfo.errors, not in the UErrorCode:
  ;; they must not come back as a string with U+FFFD in it.
  (ok (signals (idna-name-to-ascii (format nil "a~cb.de" (code-char #x2488)))
               'unicode-idna-error)
      "disallowed U+2488")
  (ok (signals (idna-name-to-ascii "-abc.de") 'unicode-idna-error) "leading hyphen")
  (ok (signals (idna-name-to-unicode "xn--a-ecp.ru") 'unicode-idna-error)
      "A-label with a disallowed code point")
  (ok (string= "a..b" (idna-name-to-ascii "a..b" :options '()))
      "empty label: only with :verify-dns-length")
  (ok (signals (idna-name-to-ascii "a..b" :options '(:verify-dns-length))
               'unicode-idna-error))
  (ok (string= (format nil "a~cb.de" (code-char #xFFFD))
               (handler-bind ((unicode-idna-error #'continue))
                 (idna-name-to-unicode (format nil "a~cb.de" (code-char #x2488)))))
      "restart CONTINUE returns ICU's result"))

(deftest idna-map-is-the-map-step-only
  ;; UTS #46 step 1: no NFC, no Punycode (unicode-protocol 0.1.3 contract).
  (ok (string= (format nil "e~c" (code-char #x301))
               (idna-map (format nil "E~c" (code-char #x301))))
      "e + U+0301 is not composed")
  (ok (string= "xn--zca" (idna-map "xn--zca")) "no Punycode decoding")
  (ok (string= "" (idna-map (string (code-char #xAD)))) "ignored U+00AD dropped")
  (ok (string= "a.b" (idna-map (format nil "A~cb" (code-char #x3002))))
      "U+3002 maps to FULL STOP")
  (ok (string= "ß" (idna-map "ß")) "deviation kept")
  (ok (string= "ss" (idna-map "ß" :transitional t)) "transitional: ß -> ss")
  ;; CCL has no character for a surrogate code point.
  (let ((surrogate (code-char #xD800)))
    (if surrogate
        (ok (signals (idna-map (string surrogate)) 'unicode-idna-error)
            "a surrogate is disallowed")
        (skip "no surrogate characters in this Lisp")))
  (ok (signals (idna-map (string (code-char #xA0)) :std3 t) 'unicode-idna-error)
      "STD3: U+00A0 maps to SPACE")
  (ok (string= (format nil "a~c" (code-char #x2488))
               (handler-bind ((unicode-idna-error #'continue))
                 (idna-map (format nil "a~c" (code-char #x2488)))))
      "restart CONTINUE keeps the code point"))

(deftest idna-does-not-stop-at-nul
  (let ((name (map 'string #'code-char '(#x61 #x0 #x62))))
    (ok (string= name (idna-name-to-ascii name)))))

(deftest idna-lone-surrogate
  (if (code-char #xD800)
      (ok (signals (idna-name-to-ascii (map 'string #'code-char '(#x61 #xD800 #x62)))
                   'unicode-idna-error))
      (skip "this Lisp has no surrogate characters")))
