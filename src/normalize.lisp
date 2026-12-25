(in-package #:unicode-backend-icu)

(defmethod backend-normalize ((backend icu-backend) string form)
  (declare (ignore backend))
  (call-with-uchars
   string
   (lambda (src src-len)
     (cffi:with-foreign-object (err :int)
       (setf (cffi:mem-ref err :int) (%zero-error))
       (let ((norm (%normalize-instance form err)))
         (cl-stack-icu:check-icu (cffi:mem-ref err :int) "unorm2-get-instance")
         (setf (cffi:mem-ref err :int) (%zero-error))
         (let ((n (cl-stack-icu:unorm2-normalize norm src src-len
                                                 (cffi:null-pointer) 0 err)))
           (setf (cffi:mem-ref err :int) (%zero-error))
           (cffi:with-foreign-pointer (dest (* (cffi:foreign-type-size 'cl-stack-icu:u-char)
                                              (1+ (max n 0))))
             (setf n (cl-stack-icu:unorm2-normalize norm src src-len dest (1+ n) err))
             (cl-stack-icu:check-icu (cffi:mem-ref err :int) "unorm2-normalize")
             (cl-stack-icu:u-chars-to-lisp dest n))))))
   :check-surrogates
   t))

(defmethod backend-normalized-p ((backend icu-backend) string form)
  (declare (ignore backend))
  (call-with-uchars
   string
   (lambda (src src-len)
     (cffi:with-foreign-object (err :int)
       (setf (cffi:mem-ref err :int) (%zero-error))
       (let ((norm (%normalize-instance form err)))
         (cl-stack-icu:check-icu (cffi:mem-ref err :int) "unorm2-get-instance")
         (setf (cffi:mem-ref err :int) (%zero-error))
         (plusp (cl-stack-icu:unorm2-is-normalized norm src src-len err)))))
   :check-surrogates
   t))

(defmethod backend-quick-check ((backend icu-backend) string form)
  (declare (ignore backend))
  (call-with-uchars
   string
   (lambda (src src-len)
     (cffi:with-foreign-object (err :int)
       (setf (cffi:mem-ref err :int) (%zero-error))
       (let ((norm (%normalize-instance form err)))
         (cl-stack-icu:check-icu (cffi:mem-ref err :int) "unorm2-get-instance")
         (setf (cffi:mem-ref err :int) (%zero-error))
         (ecase (cl-stack-icu:unorm2-quick-check norm src src-len err)
           (0 :no)
           (1 :yes)
           (2 :maybe)))))
   :check-surrogates
   t))

(defmethod backend-normalization-boundary-before-p ((backend icu-backend) code-point form)
  (declare (ignore backend))
  (cffi:with-foreign-object (err :int)
    (setf (cffi:mem-ref err :int) (%zero-error))
    (let ((norm (%normalize-instance form err)))
      (cl-stack-icu:check-icu (cffi:mem-ref err :int) "unorm2-get-instance")
      (plusp (cl-stack-icu:unorm2-has-boundary-before norm code-point)))))

(defmethod backend-normalization-boundary-after-p ((backend icu-backend) code-point form)
  (declare (ignore backend))
  (cffi:with-foreign-object (err :int)
    (setf (cffi:mem-ref err :int) (%zero-error))
    (let ((norm (%normalize-instance form err)))
      (cl-stack-icu:check-icu (cffi:mem-ref err :int) "unorm2-get-instance")
      (plusp (cl-stack-icu:unorm2-has-boundary-after norm code-point)))))

(defmethod backend-raw-decomposition ((backend icu-backend) code-point form)
  (declare (ignore backend))
  (cffi:with-foreign-object (err :int)
    (setf (cffi:mem-ref err :int) (%zero-error))
    (let ((norm (%normalize-instance form err)))
      (cl-stack-icu:check-icu (cffi:mem-ref err :int) "unorm2-get-instance")
      (setf (cffi:mem-ref err :int) (%zero-error))
      (let ((n (cl-stack-icu:unorm2-get-decomposition
                norm code-point (cffi:null-pointer) 0 err)))
        (when (minusp n)
          (return-from backend-raw-decomposition nil))
        (setf (cffi:mem-ref err :int) (%zero-error))
        (cffi:with-foreign-pointer (buf (* (cffi:foreign-type-size 'cl-stack-icu:u-char)
                                          (1+ n)))
          (setf n (cl-stack-icu:unorm2-get-decomposition norm code-point buf (1+ n) err))
          (cl-stack-icu:check-icu (cffi:mem-ref err :int) "unorm2-get-decomposition")
          (cl-stack-icu:u-chars-to-lisp buf n))))))
