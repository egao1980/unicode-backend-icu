(in-package #:unicode-backend-icu)

(defmethod backend-normalize ((backend icu-backend) string form)
  (declare (ignore backend))
  (let ((norm (%normalize-instance form)))
    (cl-stack-icu:with-uchars (src src-len (%checked-string string))
      (cl-stack-icu:call-with-uchar-output
       (lambda (dest capacity err)
         (cl-stack-icu:unorm2-normalize norm src src-len dest capacity err))
       "unorm2-normalize"))))

(defmethod backend-normalized-p ((backend icu-backend) string form)
  (declare (ignore backend))
  (let ((norm (%normalize-instance form)))
    (cl-stack-icu:with-uchars (src src-len (%checked-string string))
      (cl-stack-icu:with-icu-error (err "unorm2-is-normalized")
        (plusp (cl-stack-icu:unorm2-is-normalized norm src src-len err))))))

(defmethod backend-quick-check ((backend icu-backend) string form)
  (declare (ignore backend))
  (let ((norm (%normalize-instance form)))
    (cl-stack-icu:with-uchars (src src-len (%checked-string string))
      (cl-stack-icu:with-icu-error (err "unorm2-quick-check")
        (ecase (cl-stack-icu:unorm2-quick-check norm src src-len err)
          (0 :no)
          (1 :yes)
          (2 :maybe))))))

(defmethod backend-normalization-boundary-before-p ((backend icu-backend) code-point form)
  (declare (ignore backend))
  (plusp (cl-stack-icu:unorm2-has-boundary-before (%normalize-instance form) code-point)))

(defmethod backend-normalization-boundary-after-p ((backend icu-backend) code-point form)
  (declare (ignore backend))
  (plusp (cl-stack-icu:unorm2-has-boundary-after (%normalize-instance form) code-point)))

(defmethod backend-raw-decomposition ((backend icu-backend) code-point form)
  (declare (ignore backend))
  (let ((norm (%normalize-instance form)))
    (cl-stack-icu:call-with-uchar-output
     (lambda (dest capacity err)
       (let ((n (cl-stack-icu:unorm2-get-decomposition norm code-point dest capacity err)))
         ;; Negative: CODE-POINT has no decomposition mapping.
         (if (minusp n)
             (return-from backend-raw-decomposition nil)
             n)))
     "unorm2-get-decomposition")))
