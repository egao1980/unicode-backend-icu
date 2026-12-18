(in-package #:unicode-backend-icu)

;;; UTS #46 via ICU uidna_* (cl-stack-icu).

(cffi:defcstruct uidna-info
  (size :int16)
  (is-transitional-different :uint8)
  (reserved-b3 :uint8)
  (errors :uint32)
  (reserved-i2 :int32)
  (reserved-i3 :int32))

;;; UIDNA_ERROR_* bits of UIDNAInfo.errors (unicode/uidna.h, stable since
;;; ICU 4.6). ICU reports UTS #46 errors there, not in the UErrorCode.
(defconstant +uidna-error-empty-label+ #x1)
(defconstant +uidna-error-label-too-long+ #x2)
(defconstant +uidna-error-domain-name-too-long+ #x4)
(defconstant +uidna-error-disallowed+ #x80)

(defparameter *uidna-error-names*
  '((#x1 . "empty label") (#x2 . "label too long") (#x4 . "domain name too long")
    (#x8 . "leading hyphen") (#x10 . "trailing hyphen") (#x20 . "hyphens in positions 3 and 4")
    (#x40 . "leading combining mark") (#x80 . "disallowed code point")
    (#x100 . "invalid Punycode") (#x200 . "label has a dot") (#x400 . "invalid ACE label")
    (#x800 . "Bidi rule") (#x1000 . "CONTEXTJ rule") (#x2000 . "CONTEXTO punctuation")
    (#x4000 . "CONTEXTO digits")))

(defun %uidna-error-text (bits)
  (format nil "~{~a~^, ~}"
          (loop for (bit . name) in *uidna-error-names*
                when (logtest bit bits) collect name)))

(defun %relevant-errors (bits options)
  "BITS without the VerifyDnsLength ones (empty label, lengths), unless OPTIONS
has :verify-dns-length, as the cl-unicode backend does."
  (if (%optionp options :verify-dns-length)
      bits
      (logandc2 bits (logior +uidna-error-empty-label+
                             +uidna-error-label-too-long+
                             +uidna-error-domain-name-too-long+))))

(defun call-with-uts46 (options fn)
  "Open an ICU UTS46 object for the protocol OPTIONS, call FN with it, close it."
  (cffi:with-foreign-object (err :int)
    (setf (cffi:mem-ref err :int) (%zero-error))
    (let ((idna (cl-stack-icu:uidna-open-uts46 (%uidna-options options) err)))
      (cl-stack-icu:check-icu (cffi:mem-ref err :int) "uidna-open-uts46")
      (unwind-protect (funcall fn idna)
        (cl-stack-icu:uidna-close idna)))))

(defun %uidna-run (idna name direction)
  "Run the UTS46 object IDNA over NAME. DIRECTION is :name-ascii | :name-unicode |
:label-ascii | :label-unicode. → (values result-string uidna-error-bits)."
  (let ((fn (ecase direction
              (:name-ascii #'cl-stack-icu:uidna-name-to-ascii)
              (:name-unicode #'cl-stack-icu:uidna-name-to-unicode)
              (:label-ascii #'cl-stack-icu:uidna-label-to-ascii)
              (:label-unicode #'cl-stack-icu:uidna-label-to-unicode))))
    (cffi:with-foreign-objects ((err :int) (info '(:struct uidna-info)))
      (flet ((run (dest capacity src src-len)
               (setf (cffi:foreign-slot-value info '(:struct uidna-info) 'size)
                     (cffi:foreign-type-size '(:struct uidna-info))
                     (cffi:foreign-slot-value info '(:struct uidna-info)
                                              'is-transitional-different)
                     0
                     (cffi:foreign-slot-value info '(:struct uidna-info) 'errors) 0
                     (cffi:mem-ref err :int) (%zero-error))
               (funcall fn idna src src-len dest capacity info err))
             (check ()
               (handler-case
                   (cl-stack-icu:check-icu (cffi:mem-ref err :int) "uidna")
                 (cl-stack-icu:icu-error (c)
                   (error 'unicode-idna-error
                          :message (cl-stack-icu:icu-error-message c)))))
             (errors ()
               (cffi:foreign-slot-value info '(:struct uidna-info) 'errors)))
        (call-with-uchars
         name
         (lambda (src src-len)
           (let ((cap (max 64 (* src-len 4)))
                 (unit (cffi:foreign-type-size 'cl-stack-icu:u-char)))
             (cffi:with-foreign-pointer (dest (* unit (1+ cap)))
               (let ((n (run dest cap src src-len)))
                 (if (= (cffi:mem-ref err :int)
                        (cffi:foreign-enum-value 'cl-stack-icu:u-error-code
                                                 :buffer-overflow-error))
                     (let ((need (1+ n)))
                       (cffi:with-foreign-pointer (dest2 (* unit need))
                         (setf n (run dest2 need src src-len))
                         (check)
                         (values (cl-stack-icu:u-chars-to-lisp dest2 n) (errors))))
                     (progn
                       (check)
                       (values (cl-stack-icu:u-chars-to-lisp dest n) (errors)))))))))))))

(defun %uidna-convert (name options direction)
  "UTS #46 processing of NAME by ICU. Errors ICU reports signal
UNICODE-IDNA-ERROR. Restarts: CONTINUE returns ICU's result anyway (U+FFFD
for what it rejected), USE-VALUE returns a value of your choice."
  (multiple-value-bind (result bits)
      (call-with-uts46 options (lambda (idna) (%uidna-run idna (string name) direction)))
    (let ((bits (%relevant-errors bits options)))
      (if (zerop bits)
          result
          (restart-case
              (error 'unicode-idna-error
                     :message (format nil "~a in ~s" (%uidna-error-text bits) name))
            (continue ()
              :report "Return ICU's result despite the errors."
              result)
            (use-value (value)
              :report "Return a value of your choice."
              value))))))

(defmethod backend-idna-name-to-ascii ((backend icu-backend) name &key options)
  (declare (ignore backend))
  (%uidna-convert name options :name-ascii))

(defmethod backend-idna-name-to-unicode ((backend icu-backend) name &key options)
  (declare (ignore backend))
  (%uidna-convert name options :name-unicode))

(defmethod backend-idna-label-to-ascii ((backend icu-backend) label &key options)
  (declare (ignore backend))
  (%uidna-convert label options :label-ascii))

(defmethod backend-idna-label-to-unicode ((backend icu-backend) label &key options)
  (declare (ignore backend))
  (%uidna-convert label options :label-unicode))

(defun %map-one (idna char)
  "UTS #46 mapping of CHAR by ICU → (values string uidna-error-bits). CHAR goes
in after a hyphen-minus, which composes with nothing, so a combining mark is
not a label's leading mark (ICU would replace it by U+FFFD); the hyphen is
cut from the result."
  (multiple-value-bind (mapped bits)
      (%uidna-run idna (format nil "-~c" char) :name-unicode)
    (values (subseq mapped 1) bits)))

(defmethod backend-idna-map ((backend icu-backend) string &key std3 transitional)
  "UTS #46 step 1 (Map) only. Each code point goes through ICU's UTS46 on its
own, so nothing is normalized across code points and no label is decoded. A
disallowed code point (ICU's UIDNA_ERROR_DISALLOWED), and with STD3 ASCII
other than a-z, 0-9, hyphen and full stop in the result, signal
UNICODE-IDNA-ERROR. Restart CONTINUE keeps the code point and goes on."
  (declare (ignore backend))
  (flet ((fail (code-point text)
           (restart-case
               (error 'unicode-idna-error
                      :code-point code-point
                      :message (format nil "~a U+~4,'0X in ~s" text code-point string))
             (continue ()
               :report "Keep the code point and go on."
               nil)))
         (std3-char-p (char)
           (or (char<= #\a char #\z) (char<= #\0 char #\9)
               (char= char #\-) (char= char #\.) (>= (char-code char) 128))))
    (call-with-uts46
     (if transitional '(:transitional) '())
     (lambda (idna)
       (with-output-to-string (out)
         (loop for char across (string string)
               for code-point = (char-code char)
               do (multiple-value-bind (mapped bits)
                      (if (<= #xD800 code-point #xDFFF) ; not UTF-16 encodable alone
                          (values nil +uidna-error-disallowed+)
                          (%map-one idna char))
                    (cond ((logtest bits +uidna-error-disallowed+)
                           (fail code-point "disallowed code point")
                           (write-char char out))
                          ((and std3 (notevery #'std3-char-p mapped))
                           (fail code-point "STD3 rules forbid the mapping of")
                           (write-string mapped out))
                          (t (write-string mapped out))))))))))
