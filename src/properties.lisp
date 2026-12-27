(in-package #:unicode-backend-icu)

(defconstant +uchar-int-start+ #x1000
  "UCHAR_INT_START: binary properties come before it, enumerated ones from it.")

(defun %property-int (property)
  "ICU UProperty for the protocol keyword PROPERTY. One cl-stack-icu does not
bind signals UNICODE-UNSUPPORTED with capability :PROPERTIES."
  (or (cffi:foreign-enum-value 'cl-stack-icu:u-property (%property-enum property)
                               :errorp nil)
      (error 'unicode-unsupported
             :capability :properties
             :message (format nil "ICU backend: unknown property ~s" property))))

(defun %name-choice (choice)
  (cffi:foreign-enum-value 'cl-stack-icu:u-char-name-choice
                           (ecase (or choice :unicode)
                             (:unicode :unicode)
                             (:extended :extended)
                             (:alias :alias))))

(defun %prop-name-choice (short)
  (cffi:foreign-enum-value 'cl-stack-icu:u-property-name-choice
                           (if short :short :long)))

(defun %icu-name→keyword (name)
  (when (and name (plusp (length name)))
    (intern (string-upcase (substitute #\- #\_ name :test #'char=)) :keyword)))

(defun %property-value-keyword (property value &key short)
  "VALUE of the enumerated PROPERTY as the keyword of its long (or SHORT) alias,
_ → -; VALUE itself when ICU has no name for it."
  (let ((s (cl-stack-icu:u-get-property-value-name
            (%property-int property) value (%prop-name-choice short))))
    (or (%icu-name→keyword s) value)))

(defmethod backend-binary-property-p ((backend icu-backend) code-point property)
  (declare (ignore backend))
  (let ((prop (%property-int property)))
    (unless (< prop +uchar-int-start+)
      (error 'unicode-unsupported
             :capability :properties
             :message (format nil "ICU backend: ~s is not a binary property" property)))
    (plusp (cl-stack-icu:u-has-binary-property code-point prop))))

(defmethod backend-int-property ((backend icu-backend) code-point property)
  "unicode-protocol value spelling: General_Category, Bidi_Class,
East_Asian_Width and Joining_Type as the short alias, Canonical_Combining_Class
as an integer, every other enumerated property as the long alias
(PropertyValueAliases.txt)."
  (declare (ignore backend))
  (let* ((prop (%property-enum property))
         (prop-int (%property-int prop))
         (v (cl-stack-icu:u-get-int-property-value code-point prop-int)))
    (cond ((eq prop :general-category)
           (or (%gc-keyword (cl-stack-icu:u-char-type code-point))
               (%gc-keyword v)))
          ((< prop-int +uchar-int-start+) v) ; a binary property: 0 or 1
          ((member prop '(:canonical-combining-class
                          :lead-canonical-combining-class
                          :trail-canonical-combining-class))
           v)
          ((member prop '(:bidi-class :east-asian-width :joining-type))
           (%property-value-keyword prop v :short t))
          (t (%property-value-keyword prop v)))))

(defmethod backend-script-extensions ((backend icu-backend) code-point)
  (declare (ignore backend))
  ;; Room for 16 scripts first; a code point with more (U+0965 has 20-odd)
  ;; overflows and goes again with the count ICU answered.
  (let ((needed 16))
    (flet ((extensions (capacity)
             (cffi:with-foreign-object (scripts :int32 capacity)
               (cl-stack-icu:with-icu-error (err "uscript-get-script-extensions")
                 (setf needed (cl-stack-icu:uscript-get-script-extensions
                               code-point scripts capacity err))
                 (when (<= needed capacity)
                   (loop for i below needed
                         collect (%property-value-keyword
                                  :script (cffi:mem-aref scripts :int32 i))))))))
      (handler-case (extensions needed)
        (cl-stack-icu:icu-error (condition)
          (if (= (cl-stack-icu:icu-error-code condition)
                 (cffi:foreign-enum-value 'cl-stack-icu:u-error-code :buffer-overflow-error))
              (extensions needed)
              (error condition)))))))

(defmethod backend-char-name ((backend icu-backend) code-point &key (choice :unicode))
  (declare (ignore backend))
  (cffi:with-foreign-pointer (buf 256)
    (let ((n (handler-case
                 (cl-stack-icu:with-icu-error (err "u-char-name")
                   (cl-stack-icu:u-char-name code-point (%name-choice choice) buf 256 err))
               ;; No name for CODE-POINT: NIL, as for a name of length 0.
               (cl-stack-icu:icu-error () 0))))
      (when (plusp n)
        (cffi:foreign-string-to-lisp buf :count n)))))

(defmethod backend-lookup-name ((backend icu-backend) name)
  (declare (ignore backend))
  (handler-case
      (cl-stack-icu:with-icu-error (err "u-char-from-name")
        (cl-stack-icu:u-char-from-name
         (cffi:foreign-enum-value 'cl-stack-icu:u-char-name-choice :unicode)
         (string name) err))
    ;; ICU knows no such name.
    (cl-stack-icu:icu-error () nil)))

(defmethod backend-numeric-value ((backend icu-backend) code-point)
  (declare (ignore backend))
  (let ((v (cl-stack-icu:u-get-numeric-value code-point)))
    (unless (= v cl-stack-icu:+u-no-numeric-value+)
      v)))

(defmethod backend-digit-value ((backend icu-backend) code-point &key (radix 10))
  (declare (ignore backend))
  (let ((v (cl-stack-icu:u-digit code-point radix)))
    (unless (minusp v) v)))

(defmethod backend-mirror-char ((backend icu-backend) code-point)
  (declare (ignore backend))
  (cl-stack-icu:u-char-mirror code-point))

(defmethod backend-age ((backend icu-backend) code-point)
  (declare (ignore backend))
  ;; UVersionInfo is uint8_t[4]
  (cffi:with-foreign-pointer (ver 4)
    (cl-stack-icu:u-char-age code-point ver)
    (list (cffi:mem-aref ver :uint8 0)
          (cffi:mem-aref ver :uint8 1)
          (cffi:mem-aref ver :uint8 2)
          (cffi:mem-aref ver :uint8 3))))

(defmethod backend-property-value-name ((backend icu-backend) property value &key short)
  (declare (ignore backend))
  (flet ((name-for (int)
           (cl-stack-icu:u-get-property-value-name
            (%property-int property) int (%prop-name-choice short))))
    (cond
      ((integerp value)
       (or (name-for value) (princ-to-string value)))
      ((and (keywordp value) (eq (%property-enum property) :general-category))
       (or (ignore-errors
             (name-for (cffi:foreign-enum-value 'cl-stack-icu:u-char-category value)))
           (string-downcase (symbol-name value))))
      ((keywordp value)
       (string-downcase (symbol-name value)))
      (t (princ-to-string value)))))
