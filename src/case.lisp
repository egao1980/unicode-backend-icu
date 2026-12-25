(in-package #:unicode-backend-icu)

;;; Root/default case via ICU code-point APIs + u_strTo* for full string case.
;;; Locale-aware case lives in l10n-backend-icu.

(defmethod backend-simple-casefold ((backend icu-backend) code-point)
  (declare (ignore backend))
  (cl-stack-icu:u-fold-case code-point cl-stack-icu:+u-fold-case-default+))

(defmethod backend-simple-downcase ((backend icu-backend) code-point)
  (declare (ignore backend))
  (cl-stack-icu:u-tolower code-point))

(defmethod backend-simple-upcase ((backend icu-backend) code-point)
  (declare (ignore backend))
  (cl-stack-icu:u-toupper code-point))

(defmethod backend-simple-titlecase ((backend icu-backend) code-point)
  (declare (ignore backend))
  ;; No single-code-point title API in our FFI; approximate with toupper for BMP letters.
  (cl-stack-icu:u-toupper code-point))

(defun %map-cps (string mapper)
  (with-output-to-string (out)
    (loop for c across (string string)
          do (write-char (code-char (funcall mapper (char-code c))) out))))

(defmethod backend-casefold ((backend icu-backend) string &key)
  ;; Full Unicode case fold (ß→ss). u_foldCase is simple/1:1; use NFKC_Casefold.
  (backend-normalize backend string :nfkc-casefold))

(defmethod backend-downcase ((backend icu-backend) string &key)
  (declare (ignore backend))
  (cl-stack-icu:with-uchars (src src-len (%checked-string string))
    (cl-stack-icu:call-with-uchar-output
     (lambda (dest capacity err)
       (cl-stack-icu:u-str-to-lower dest capacity src src-len "" err))
     "u-str-to-lower")))

(defmethod backend-upcase ((backend icu-backend) string &key)
  (declare (ignore backend))
  (cl-stack-icu:with-uchars (src src-len (%checked-string string))
    (cl-stack-icu:call-with-uchar-output
     (lambda (dest capacity err)
       (cl-stack-icu:u-str-to-upper dest capacity src src-len "" err))
     "u-str-to-upper")))

(defmethod backend-titlecase ((backend icu-backend) string &key)
  (declare (ignore backend))
  (cl-stack-icu:with-uchars (src src-len (%checked-string string))
    (cl-stack-icu:call-with-uchar-output
     (lambda (dest capacity err)
       (cl-stack-icu:u-str-to-title dest capacity src src-len
                                    (cffi:null-pointer) "" err))
     "u-str-to-title")))
