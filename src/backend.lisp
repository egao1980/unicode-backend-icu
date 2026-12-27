(in-package #:unicode-backend-icu)

(defclass icu-backend (unicode-backend) ()
  (:documentation "unicode-protocol backend over cl-stack-icu (ICU4C)."))

(defvar *icu-backend* nil)

(defmethod backend-capabilities ((backend icu-backend))
  '(:properties :normalize :nfkc-casefold :casefold :idna :script :emoji
    :char-name :joining-type :breaks :uset))

(defmethod backend-tier ((backend icu-backend))
  "Tier 1: ICU4C through the stack's own native package, cl-stack-icu."
  :cl-stack)

(defun use-icu-backend (&optional (backend (or *icu-backend*
                                               (setf *icu-backend*
                                                     (make-instance 'icu-backend)))))
  "Set the ICU backend as *UNICODE-BACKEND* explicitly, whatever else is
registered. Loading the system only registers it. Returns BACKEND."
  (use-unicode-backend backend)
  backend)

;;; Register on load: the registry picks ICU first (tier :cl-stack) unless a
;;; caller sets *unicode-backend* or a preference (cl-stack#932).
(register-unicode-backend (or *icu-backend*
                              (setf *icu-backend* (make-instance 'icu-backend))))
