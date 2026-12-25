(in-package #:unicode-backend-icu)

(defun %zero-error ()
  (cffi:foreign-enum-value 'cl-stack-icu:u-error-code :zero-error))

(defun %optionp (options key)
  "True when OPTIONS (keyword list and/or plist) enables KEY."
  (or (find key options :test #'eq)
      (and (listp options)
           (evenp (length options))
           (getf options key))))

;;; ICU UCharCategory → Unicode General_Category short keywords (:lu …).
(defparameter *gc-short*
  #(:cn :lu :ll :lt :lm :lo :mn :me :mc :nd :nl :no
    :zs :zl :zp :cc :cf :co :cs :pd :ps :pe :pc :po
    :sm :sc :sk :so :pi :pf))

(defun %gc-keyword (category-int)
  (when (and (integerp category-int)
             (<= 0 category-int)
             (< category-int (length *gc-short*)))
    (aref *gc-short* category-int)))

(defun %property-enum (property)
  "Protocol keyword → grovelled u-property enum keyword (same names for most)."
  (case property
    (:general-category :general-category)
    (:bidi-class :bidi-class)
    (:canonical-combining-class :canonical-combining-class)
    (:block :block)
    (:script :script)
    (:east-asian-width :east-asian-width)
    (:white-space :white-space)
    (otherwise property)))

;;; Strings go to ICU as UTF-16 written straight from the characters, so a NUL
;;; or a surrogate character does not end or refuse the text. ICU answers UTF-16
;;; offsets; %UTF-16-OFFSETS and the two functions after it convert them from and
;;; to indices of the Lisp string.

(defun %utf-16-length (string)
  (loop for char across string
        sum (if (> (char-code char) #xFFFF) 2 1)))

(defun %write-uchars (string pointer)
  "Write STRING at POINTER as UTF-16 code units and a terminating 0."
  (let ((offset 0))
    (flet ((unit (value)
             (setf (cffi:mem-aref pointer :uint16 offset) value)
             (incf offset)))
      (loop for char across string
            for code = (char-code char)
            do (if (> code #xFFFF)
                   (let ((bits (- code #x10000)))
                     (unit (+ #xD800 (ash bits -10)))
                     (unit (+ #xDC00 (logand bits #x3FF))))
                   (unit code)))
      (unit 0))))

(defun %utf-16-offsets (string)
  "Vector of the UTF-16 offset of each index of STRING, its length included.
NIL when they are the same: no character of STRING takes two code units."
  (when (find-if (lambda (char) (> (char-code char) #xFFFF)) string)
    (let ((offsets (make-array (1+ (length string)) :element-type '(unsigned-byte 32)))
          (offset 0))
      (loop for char across string
            for index from 0
            do (setf (aref offsets index) offset)
               (incf offset (if (> (char-code char) #xFFFF) 2 1)))
      (setf (aref offsets (length string)) offset)
      offsets)))

(defun %index-offset (index offsets)
  "UTF-16 offset of the string INDEX. An INDEX outside the string stays outside
the text."
  (let ((end (and offsets (1- (length offsets)))))
    (cond ((or (null offsets) (minusp index)) index)
          ((> index end) (+ (aref offsets end) (- index end)))
          (t (aref offsets index)))))

(defun %offset-index (offset offsets)
  "String index of the UTF-16 OFFSET ICU answered; the start of the character
when OFFSET is inside one."
  (if (null offsets)
      offset
      (loop with low = 0 and high = (1- (length offsets))
            while (< low high)
            do (let ((middle (ceiling (+ low high) 2)))
                 (if (<= (aref offsets middle) offset)
                     (setf low middle)
                     (setf high (1- middle))))
            finally (return low))))

(defun %check-surrogates (string)
  "Signal UNICODE-INVALID-CODE-POINT for a surrogate in STRING that is not half
of a pair. Where characters are code points every surrogate is one."
  (flet ((surrogatep (index low high)
           (and (< index (length string))
                (<= low (char-code (char string index)) high))))
    (loop with index = 0
          while (< index (length string))
          do (cond ((not (surrogatep index #xD800 #xDFFF)) (incf index))
                   ((and (<= char-code-limit #x10000)
                         (surrogatep index #xD800 #xDBFF)
                         (surrogatep (1+ index) #xDC00 #xDFFF))
                    (incf index 2))
                   (t (error 'unicode-invalid-code-point
                             :code-point (char-code (char string index))
                             :message "lone surrogate in a string"))))))

(defun call-with-uchars (string fn &key check-surrogates)
  "Convert STRING to a temporary UChar buffer; call FN with (pointer uchar-count).
With CHECK-SURROGATES a lone surrogate signals UNICODE-INVALID-CODE-POINT;
otherwise ICU gets it as it is."
  (let ((string (string string)))
    (when check-surrogates (%check-surrogates string))
    (let ((count (%utf-16-length string)))
      (cffi:with-foreign-pointer (buf (* (cffi:foreign-type-size 'cl-stack-icu:u-char)
                                         (1+ count)))
        (%write-uchars string buf)
        (funcall fn buf count)))))

(defun %normalize-instance (form err)
  (ecase form
    (:nfc (cl-stack-icu:unorm2-get-nfc-instance err))
    (:nfd (cl-stack-icu:unorm2-get-nfd-instance err))
    (:nfkc (cl-stack-icu:unorm2-get-nfkc-instance err))
    (:nfkd (cl-stack-icu:unorm2-get-nfkd-instance err))
    (:nfkc-casefold (cl-stack-icu:unorm2-get-nfkc-casefold-instance err))))

(defun %uidna-options (options)
  "Protocol option keywords → ICU UIDNA bitflags."
  (let ((opts cl-stack-icu:+uidna-default+))
    (when (%optionp options :std3)
      (setf opts (logior opts cl-stack-icu:+uidna-use-std3-rules+)))
    (when (%optionp options :check-bidi)
      (setf opts (logior opts cl-stack-icu:+uidna-check-bidi+)))
    (when (%optionp options :check-contextj)
      (setf opts (logior opts cl-stack-icu:+uidna-check-contextj+)))
    (when (%optionp options :check-contexto)
      (setf opts (logior opts cl-stack-icu:+uidna-check-contexto+)))
    ;; UIDNA_DEFAULT already implies nontransitional; transitional clears those bits.
    (when (%optionp options :transitional)
      (setf opts (logandc2 opts
                           (logior cl-stack-icu:+uidna-nontransitional-to-ascii+
                                   cl-stack-icu:+uidna-nontransitional-to-unicode+))))
    opts))
