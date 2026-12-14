#lang eopl
;Autores: Josue David Cocoma Tascon 2477087, Juan Diego Montaño Vergara 2477334

(require "sintaxis.rkt")

;;; ==========================================================
;;; 3. Unparse: del árbol de sintaxis abstracta al texto
;;; ==========================================================
;; Une una lista de textos con un separador
(define unir
  (lambda (textos sep)
    (cond ((null? textos) "")
          ((null? (cdr textos)) (car textos))
          (else (string-append (car textos) sep (unir (cdr textos) sep))))))

(define unparse
  (lambda (pgm)
    (cases programa pgm
      (un-programa (decls cuerpo)
        (unir (append (map unparse-decl decls) (list (unparse-expresion cuerpo)))
              "\n")))))

(define unparse-decl
  (lambda (d)
    (cases decl-registro d
      (registro-decl (nombre campos tipos)
        (string-append "record " (symbol->string nombre) " { "
                       (unparse-anotados campos tipos) " }")))))

;; "a: int, b: bool"
(define unparse-anotados
  (lambda (ids tipos)
    (unir (map (lambda (id t) (string-append (symbol->string id) ": " (unparse-tipo t)))
               ids tipos)
          ", ")))

(define unparse-tipo
  (lambda (t)
    (cases tipo t
      (int-tipo () "int")
      (float-tipo () "float")
      (bool-tipo () "bool")
      (string-tipo () "string")
      (char-tipo () "char")
      (unit-tipo () "unit")
      (ref-tipo (t1) (string-append "ref(" (unparse-tipo t1) ")"))
      (proc-tipo (args ret)
        (string-append "(" (unir (map unparse-tipo args) ", ") " -> "
                       (unparse-tipo ret) ")"))
      (nombre-tipo (id) (symbol->string id)))))

(define unparse-primitiva
  (lambda (p)
    (cases primitiva p
      (suma-prim () "+")
      (resta-prim () "-")
      (mult-prim () "*")
      (div-prim () "/")
      (mod-prim () "%")
      (mayor-prim () ">")
      (menor-prim () "<")
      (mayor-igual-prim () ">=")
      (menor-igual-prim () "<=")
      (igual-prim () "==")
      (diferente-prim () "!=")
      (and-prim () "and")
      (or-prim () "or")
      (not-prim () "not")
      (concat-prim () "concat")
      (length-prim () "length")
      (to-string-prim () "to-string")
      (to-number-prim () "to-number")
      (print-prim () "print"))))

(define unparse-lista
  (lambda (exps)
    (unir (map unparse-expresion exps) ", ")))

(define unparse-expresion
  (lambda (exp)
    (cases expresion exp
      (lit-exp (n) (number->string n))
      (flotante-exp (n) (number->string n))
      (cadena-exp (s) s)
      (caracter-exp (c) c)
      (true-exp () "true")
      (false-exp () "false")
      (unit-exp () "unit")
      (var-exp (id) (symbol->string id))
      (let-exp (ids exps cuerpo)
        (string-append
         "let "
         (unir (map (lambda (id e) (string-append (symbol->string id) " = " (unparse-expresion e)))
                    ids exps)
               ", ")
         " in " (unparse-expresion cuerpo) " end"))
      (ref-exp (e) (string-append "ref(" (unparse-expresion e) ")"))
      (deref-exp (e) (string-append "deref(" (unparse-expresion e) ")"))
      (set-exp (e1 e2)
        (string-append "set " (unparse-expresion e1) " := " (unparse-expresion e2)))
      (begin-exp (e1 es)
        (string-append "begin " (unir (map unparse-expresion (cons e1 es)) "; ") " end"))
      (if-exp (prueba entonces pruebas-elif ramas-elif sino)
        (string-append
         "if " (unparse-expresion prueba) " then " (unparse-expresion entonces)
         (apply string-append
                (map (lambda (p r)
                       (string-append " elif " (unparse-expresion p)
                                      " then " (unparse-expresion r)))
                     pruebas-elif ramas-elif))
         " else " (unparse-expresion sino) " end"))
      (while-exp (cond-e cuerpo)
        (string-append "while " (unparse-expresion cond-e) " do "
                       (unparse-expresion cuerpo) " end"))
      (prim-exp (p args)
        (string-append (unparse-primitiva p) "(" (unparse-lista args) ")"))
      (proc-exp (ids tipos cuerpo)
        (string-append "proc (" (unparse-anotados ids tipos) ") "
                       (unparse-expresion cuerpo) " end"))
      (apply-exp (rator rands)
        (string-append "apply " (unparse-expresion rator) " (" (unparse-lista rands) ")"))
      (letrec-exp (tipos-ret nombres idss tiposs cuerpos cuerpo)
        (string-append
         "letrec "
         (unir (map (lambda (tr nombre ids ts c)
                      (string-append (unparse-tipo tr) " " (symbol->string nombre)
                                     " (" (unparse-anotados ids ts) ") = "
                                     (unparse-expresion c)))
                    tipos-ret nombres idss tiposs cuerpos)
               " ")
         " in " (unparse-expresion cuerpo) " end"))
      (atomic-exp (cuerpo id manejador)
        (string-append "atomic " (unparse-expresion cuerpo)
                       " onfail (" (symbol->string id) ") "
                       (unparse-expresion manejador) " end"))
      (abort-exp (e) (string-append "abort(" (unparse-expresion e) ")"))
      (new-exp (nombre campos exps)
        (string-append
         "new " (symbol->string nombre) " { "
         (unir (map (lambda (c e) (string-append (symbol->string c) " = " (unparse-expresion e)))
                    campos exps)
               ", ")
         " }"))
      (field-exp (e campo)
        (string-append "field(" (unparse-expresion e) ", " (symbol->string campo) ")")))))

(provide (all-defined-out))
