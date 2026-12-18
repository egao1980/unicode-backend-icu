;;;; Smoke + capability registry.

(in-package #:unicode-backend-icu/tests)

(deftest backend-installed
  ;; 0.2.0: loading registers the backend; the registry picks it (cl-stack#932).
  (let ((backend (default-unicode-backend)))
    (ok (typep backend 'icu-backend))
    (ok (eq :cl-stack (backend-tier backend)) "tier 1: a cl-stack backend")
    (ok (backend-available-p backend))
    (ok (null *unicode-backend*) "loading does not set *unicode-backend*")
    (dolist (cap '(:properties :normalize :nfkc-casefold :casefold :idna
                   :script :emoji :char-name :breaks :uset))
      (ok (member cap (backend-capabilities backend))
          (format nil "capability ~s" cap)))))

(deftest idna-goes-to-icu-over-lower-tiers
  ;; Whatever else is registered, an IDNA call without :backend reaches ICU
  ;; unless a preference says otherwise.
  (ok (typep (default-unicode-backend :idna) 'icu-backend)))
