;;;; BreakIterator — grapheme/word themes from ICU ubrk / PyICU BreakIterator.

(in-package #:unicode-backend-icu/tests)

(defun %grapheme-ends (text)
  (let ((ends '()))
    (map-breaks (lambda (start end)
                  (declare (ignore start))
                  (push end ends))
                text :kind :grapheme)
    (nreverse ends)))

(deftest grapheme-ascii
  (ok (equal (%grapheme-ends "ab") '(1 2)))
  (let ((it (make-break-iterator :grapheme)))
    (break-set-text it "ab")
    (ok (= (break-first it) 0))
    (ok (= (break-next it) 1))
    (ok (break-is-boundary-p it 0))
    (ok (break-is-boundary-p it 1))))

(deftest grapheme-combining-mark
  ;; e + combining acute = one extended grapheme cluster
  (let ((s (%s #x65 #x301)))
    (ok (equal (%grapheme-ends s) (list (length s))))))

(deftest word-breaks-en
  (let ((ends '()))
    (map-breaks (lambda (s e) (declare (ignore s)) (push e ends))
                "Hello, world" :kind :word :locale "en")
    (ok (plusp (length ends)))
    (ok (= (car (last (nreverse ends))) (length "Hello, world")))))

(deftest break-navigation
  (let ((it (make-break-iterator :grapheme)))
    (break-set-text it "xyz")
    (ok (= (break-first it) 0))
    (ok (= (break-following it 1) 2))
    (ok (= (break-preceding it 2) 1))
    (ok (= (break-last it) 3))))

(defun %gone-iterator-raw ()
  "Raw state of a break iterator with text that nothing refers to on return."
  (let ((it (make-break-iterator :grapheme)))
    (break-set-text it "some text")
    (break-set-text it "more text")
    (break-raw it)))

(deftest break-iterator-frees-its-last-text
  ;; #10: the last text buffer goes with the iterator, not only earlier ones.
  (let ((raw (%gone-iterator-raw)))
    (ok (getf raw :buf))
    (loop repeat 100
          while (getf raw :buf)
          do (tg:gc :full t)
             (sleep 0.02))
    (ok (null (getf raw :buf)) "the finalizer freed the text buffer")))

;; On a Lisp with 32-bit characters these are two characters, in UTF-16 one
;; code point: the answer is an index of the string either way.
(deftest grapheme-surrogate-pair-as-characters
  (if (code-char #xD800)
      (let ((text (map 'string #'code-char '(#xD83D #xDE00 #x61))))
        (ok (equal '(2 3) (%grapheme-ends text))))
      (skip "this Lisp has no surrogate characters")))
