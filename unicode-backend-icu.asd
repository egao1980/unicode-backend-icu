(defsystem "unicode-backend-icu"
  :version "0.2.2"
  :description "unicode-protocol backend over cl-stack-icu (ICU4C)"
  :author "Nikolai Matiushev"
  :license "MIT"
  :depends-on ((:version "unicode-protocol" "0.2.2") (:version "cl-stack-icu" "79.1.5") "cffi" "trivial-garbage")
  :serial t
  :pathname "src"
  :components ((:file "package")
               (:file "util")
               (:file "backend")
               (:file "properties")
               (:file "normalize")
               (:file "case")
               (:file "idna")
               (:file "break")
               (:file "uset"))
  :in-order-to ((test-op (test-op "unicode-backend-icu/tests"))))

(defsystem "unicode-backend-icu/tests"
  :depends-on ("unicode-backend-icu" "unicode-protocol/conformance" "trivial-garbage" (:version "rove" "0.15.1") (:version "rove-fixtures" "0.1.2"))
  :pathname "tests"
  :serial t
  :components ((:file "package")
               (:file "backend-test")
               (:file "properties-test")
               (:file "normalize-test")
               (:file "case-test")
               (:file "idna-test")
               (:file "break-test")
               (:file "uset-test"))
  ;; Own tests, then the shared unicode-protocol suite against the backend the
  ;; registry picks (ICU, the only one loaded).
  :perform (test-op (o c)
                    (let ((own (symbol-call :rove :run c))
                          (shared (symbol-call :rove :run
                                               (find-system "unicode-protocol/conformance"))))
                      (unless (and own shared)
                        (error "tests failed for ~A" (component-name c))))))
