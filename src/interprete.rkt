#lang eopl
;Autores: Josue David Cocoma Tascon 2477087, Juan Diego Montaño Vergara 2477334

(require "sintaxis.rkt")
(require "unparse.rkt")
(require "valores.rkt")
(require "ambiente.rkt")
(require "almacen.rkt")

;;; ==========================================================
;;; 8a. Primitivas
;;; ==========================================================
;; (aplicar-primitiva prim args): prim es una variante de primitiva y args
;; una lista de VALORES ya evaluados. Devuelve un valor.
;;
;; Decisiones:
;; - Las aritméticas exigen dos operandos del mismo tipo numérico (int con
;;   int, float con float). Entre enteros, / es la división entera
;;   (quotient) y % el resto (remainder); % solo acepta enteros.
;; - La división y el resto por cero son error, también con flotantes.
;; - Las de orden (> < >= <=) son numéricas; == y != comparan dos valores
;;   del mismo tipo (int, float, string, char, bool, unit o ref).
;; - and y or reciben los dos argumentos ya evaluados (sin cortocircuito).
;; - print escribe el texto en la consola y devuelve unit.

;; Nombre del tipo de un valor, para los mensajes de error.
(define tipo-valor
  (lambda (v)
    (cases valor v
      (int-val (n) "int")
      (float-val (n) "float")
      (string-val (s) "string")
      (char-val (c) "char")
      (bool-val (b) "bool")
      (unit-val () "unit")
      (ref-val (i) "ref")
      (proc-val (ids cuerpo amb) "procedimiento")
      (record-val (nombre campos vals) (symbol->string nombre)))))

(define verificar-aridad
  (lambda (p args n)
    (if (= (length args) n)
        #t
        (eopl:error 'primitiva "~a espera ~s argumento(s) y recibió ~s"
                    (unparse-primitiva p) n (length args)))))

(define error-tipos
  (lambda (p a b)
    (eopl:error 'primitiva
                "~a esperaba dos operandos del mismo tipo numérico y encontró ~a y ~a"
                (unparse-primitiva p) (tipo-valor a) (tipo-valor b))))

;; Los dos números de args como lista (x y); error si no son del mismo tipo.
(define par-numerico
  (lambda (p args)
    (verificar-aridad p args 2)
    (let ((a (car args)) (b (cadr args)))
      (cases valor a
        (int-val (x)
          (cases valor b
            (int-val (y) (list x y))
            (else (error-tipos p a b))))
        (float-val (x)
          (cases valor b
            (float-val (y) (list x y))
            (else (error-tipos p a b))))
        (else (error-tipos p a b))))))

(define op-entera
  (lambda (p x y)
    (cases primitiva p
      (suma-prim () (+ x y))
      (resta-prim () (- x y))
      (mult-prim () (* x y))
      (div-prim ()
        (if (= y 0)
            (eopl:error 'primitiva "división por cero")
            (quotient x y)))
      (mod-prim ()
        (if (= y 0)
            (eopl:error 'primitiva "resto por cero")
            (remainder x y)))
      (else (eopl:error 'op-entera "no es aritmética")))))

(define op-flotante
  (lambda (p x y)
    (cases primitiva p
      (suma-prim () (+ x y))
      (resta-prim () (- x y))
      (mult-prim () (* x y))
      (div-prim ()
        (if (= y 0)
            (eopl:error 'primitiva "división por cero")
            (/ x y)))
      (mod-prim ()
        (eopl:error 'primitiva "% solo acepta enteros y encontró float"))
      (else (eopl:error 'op-flotante "no es aritmética")))))

(define aplicar-aritmetica
  (lambda (p args)
    (let* ((xy (par-numerico p args))
           (x (car xy))
           (y (cadr xy)))
      (cases valor (car args)
        (int-val (n) (int-val (op-entera p x y)))
        (float-val (n) (float-val (op-flotante p x y)))
        (else (error-tipos p (car args) (cadr args)))))))

(define aplicar-orden
  (lambda (p args)
    (let* ((xy (par-numerico p args))
           (x (car xy))
           (y (cadr xy)))
      (bool-val
       (cases primitiva p
         (mayor-prim () (> x y))
         (menor-prim () (< x y))
         (mayor-igual-prim () (>= x y))
         (menor-igual-prim () (<= x y))
         (else (eopl:error 'aplicar-orden "no es relacional")))))))

;; #t si a y b son iguales; error si son de tipos distintos o no comparables.
(define valores-iguales?
  (lambda (p a b)
    (let ((error-cmp
           (lambda ()
             (eopl:error 'primitiva "~a esperaba dos valores comparables del mismo tipo y encontró ~a y ~a"
                         (unparse-primitiva p) (tipo-valor a) (tipo-valor b)))))
      (cases valor a
        (int-val (x) (cases valor b (int-val (y) (= x y)) (else (error-cmp))))
        (float-val (x) (cases valor b (float-val (y) (= x y)) (else (error-cmp))))
        (string-val (x) (cases valor b (string-val (y) (string=? x y)) (else (error-cmp))))
        (char-val (x) (cases valor b (char-val (y) (char=? x y)) (else (error-cmp))))
        (bool-val (x) (cases valor b (bool-val (y) (eq? x y)) (else (error-cmp))))
        (unit-val () (cases valor b (unit-val () #t) (else (error-cmp))))
        (ref-val (x) (cases valor b (ref-val (y) (= x y)) (else (error-cmp))))
        (else (error-cmp))))))

;; Texto -> int-val o float-val. Solo acepta dígitos, "-" y ".".
(define texto->numero
  (lambda (s)
    (let ((n (if (and (> (string-length s) 0)
                      (not (member #f (map (lambda (c) (or (char-numeric? c)
                                                           (char=? c #\-)
                                                           (char=? c #\.)))
                                           (string->list s)))))
                 (string->number s)
                 #f)))
      (cond ((not n) (eopl:error 'to-number "no se puede convertir ~s a número" s))
            ((and (integer? n) (exact? n)) (int-val n))
            ((and (real? n) (inexact? n)) (float-val n))
            (else (eopl:error 'to-number "no se puede convertir ~s a número" s))))))

(define aplicar-primitiva
  (lambda (p args)
    (cases primitiva p
      (suma-prim () (aplicar-aritmetica p args))
      (resta-prim () (aplicar-aritmetica p args))
      (mult-prim () (aplicar-aritmetica p args))
      (div-prim () (aplicar-aritmetica p args))
      (mod-prim () (aplicar-aritmetica p args))
      (mayor-prim () (aplicar-orden p args))
      (menor-prim () (aplicar-orden p args))
      (mayor-igual-prim () (aplicar-orden p args))
      (menor-igual-prim () (aplicar-orden p args))
      (igual-prim ()
        (begin (verificar-aridad p args 2)
               (bool-val (valores-iguales? p (car args) (cadr args)))))
      (diferente-prim ()
        (begin (verificar-aridad p args 2)
               (bool-val (not (valores-iguales? p (car args) (cadr args))))))
      (and-prim ()
        (begin (verificar-aridad p args 2)
               (bool-val (and (valor->bool (car args)) (valor->bool (cadr args))))))
      (or-prim ()
        (begin (verificar-aridad p args 2)
               (bool-val (or (valor->bool (car args)) (valor->bool (cadr args))))))
      (not-prim ()
        (begin (verificar-aridad p args 1)
               (bool-val (not (valor->bool (car args))))))
      (concat-prim ()
        (begin (verificar-aridad p args 2)
               (string-val (string-append (valor->string (car args))
                                          (valor->string (cadr args))))))
      (length-prim ()
        (begin (verificar-aridad p args 1)
               (int-val (string-length (valor->string (car args))))))
      (to-string-prim ()
        (begin (verificar-aridad p args 1)
               (string-val (valor->texto (car args)))))
      (to-number-prim ()
        (begin (verificar-aridad p args 1)
               (texto->numero (valor->string (car args)))))
      (print-prim ()
        (begin (verificar-aridad p args 1)
               (eopl:printf "~a~%" (valor->texto (car args)))
               (unit-val))))))

;;; ==========================================================
;;; 8. Interpretador
;;; ==========================================================
;; Los argumentos y las ligaduras se evalúan de izquierda a derecha.

;; Registros declarados: lista de pares (nombre . campos), con los campos en el
;; orden de la declaración. Lo llena registrar-registros! antes de evaluar.
(define registros-declarados '())

(define registrar-registro!
  (lambda (d)
    (cases decl-registro d
      (registro-decl (nombre campos tipos)
        (begin
          (if (assq nombre registros-declarados)
              (eopl:error 'record "el registro ~s ya fue declarado" nombre)
              #t)
          (if (null? campos)
              (eopl:error 'record "el registro ~s no declara campos" nombre)
              #t)
          (set! registros-declarados
                (cons (cons nombre campos) registros-declarados)))))))

(define registrar-registros!
  (lambda (decls)
    (begin
      (set! registros-declarados '())
      (for-each registrar-registro! decls))))

(define campos-del-registro
  (lambda (nombre)
    (let ((r (assq nombre registros-declarados)))
      (if r
          (cdr r)
          (eopl:error 'new "el registro ~s no está declarado" nombre)))))

(define primer-repetido
  (lambda (ids)
    (cond ((null? ids) #f)
          ((memq (car ids) (cdr ids)) (car ids))
          (else (primer-repetido (cdr ids))))))

(define primer-ausente
  (lambda (ids en-ids)
    (cond ((null? ids) #f)
          ((memq (car ids) en-ids) (primer-ausente (cdr ids) en-ids))
          (else (car ids)))))

;; Todos los campos declarados, sin repetidos ni sobrantes.
(define verificar-campos
  (lambda (nombre declarados dados)
    (let ((repetido (primer-repetido dados))
          (sobrante (primer-ausente dados declarados))
          (faltante (primer-ausente declarados dados)))
      (cond (repetido
             (eopl:error 'new "el campo ~s se dio más de una vez en ~s" repetido nombre))
            (sobrante
             (eopl:error 'new "el campo ~s no existe en el registro ~s" sobrante nombre))
            (faltante
             (eopl:error 'new "falta el campo ~s del registro ~s" faltante nombre))
            (else #t)))))

;; Los valores de vals (en el orden en que se dieron) reordenados al orden de
;; la declaración.
(define ordenar-valores
  (lambda (declarados dados vals)
    (map (lambda (c) (list-ref vals (posicion c dados))) declarados)))

;; Salida del bloque atomic más interno que se está ejecutando, o #f si no hay
;; ninguno. abort salta por ella.
(define salida-actual #f)

(define reiniciar-salida!
  (lambda ()
    (set! salida-actual #f)))

;; El cuerpo termina en (list #t valor) si acaba bien, o en (list #f mensaje)
;; si salta por abort. El manejador se evalúa cuando salida-actual ya volvió a
;; ser la del PADRE, así un abort dentro de él lo atrapa la transacción padre.
(define evaluar-atomic
  (lambda (cuerpo id manejador amb)
    (let ((salida-padre salida-actual))
      (begin
        (abrir-transaccion!)
        (let ((resultado
               (call-with-current-continuation
                (lambda (salir)
                  (begin
                    (set! salida-actual salir)
                    (list #t (value-of cuerpo amb)))))))
          (begin
            (set! salida-actual salida-padre)
            (if (car resultado)
                (begin (confirmar-transaccion!)
                       (cadr resultado))
                (begin (revertir-transaccion!)
                       (value-of manejador
                                 (extender-ambiente
                                  (list id)
                                  (list (string-val (cadr resultado)))
                                  amb))))))))))

(define evaluar-lista
  (lambda (exps amb)
    (if (null? exps)
        '()
        (let ((v (value-of (car exps) amb)))
          (cons v (evaluar-lista (cdr exps) amb))))))

(define evaluar-secuencia
  (lambda (ultimo exps amb)
    (if (null? exps)
        ultimo
        (evaluar-secuencia (value-of (car exps) amb) (cdr exps) amb))))

(define evaluar-prueba
  (lambda (contexto exp amb)
    (let ((v (value-of exp amb)))
      (cases valor v
        (bool-val (b) b)
        (else (eopl:error contexto "la prueba debe ser bool y se encontró ~a"
                          (tipo-valor v)))))))

(define evaluar-condicional
  (lambda (pruebas ramas sino amb)
    (cond ((null? pruebas) (value-of sino amb))
          ((evaluar-prueba 'if (car pruebas) amb) (value-of (car ramas) amb))
          (else (evaluar-condicional (cdr pruebas) (cdr ramas) sino amb)))))

(define evaluar-ciclo
  (lambda (prueba cuerpo amb)
    (if (evaluar-prueba 'while prueba amb)
        (begin (value-of cuerpo amb)
               (evaluar-ciclo prueba cuerpo amb))
        (unit-val))))

(define verificar-no-vacio
  (lambda (contexto ids)
    (if (null? ids)
        (eopl:error contexto "se requiere al menos una ligadura")
        #t)))

(define aplicar-procedimiento
  (lambda (f args)
    (cases valor f
      (proc-val (ids cuerpo amb-def)
        (if (= (length ids) (length args))
            (value-of cuerpo (extender-ambiente ids args amb-def))
            (eopl:error 'apply "el procedimiento espera ~s argumento(s) y recibió ~s"
                        (length ids) (length args))))
      (else (eopl:error 'apply "se esperaba un procedimiento y se encontró ~a"
                        (tipo-valor f))))))

(define value-of
  (lambda (exp amb)
    (cases expresion exp
      (lit-exp (n) (int-val n))
      (flotante-exp (n) (float-val n))
      (cadena-exp (s) (string-val (cadena->string s)))
      (caracter-exp (c) (char-val (caracter->char c)))
      (true-exp () (bool-val #t))
      (false-exp () (bool-val #f))
      (unit-exp () (unit-val))
      (var-exp (id) (buscar-ambiente amb id))
      (let-exp (ids exps cuerpo)
        (begin
          (verificar-no-vacio 'let ids)
          (value-of cuerpo (extender-ambiente ids (evaluar-lista exps amb) amb))))
      (ref-exp (e)
        (ref-val (nueva-celda! (value-of e amb))))
      (deref-exp (e)
        (leer-celda (valor->ref (value-of e amb))))
      (set-exp (e1 e2)
        (let* ((r (valor->ref (value-of e1 amb)))
               (v (value-of e2 amb)))
          (begin (escribir-celda! r v)
                 (unit-val))))
      (begin-exp (e1 es)
        (evaluar-secuencia (value-of e1 amb) es amb))
      (if-exp (prueba entonces pruebas-elif ramas-elif sino)
        (evaluar-condicional (cons prueba pruebas-elif)
                             (cons entonces ramas-elif)
                             sino amb))
      (while-exp (prueba cuerpo)
        (evaluar-ciclo prueba cuerpo amb))
      (prim-exp (p args)
        (aplicar-primitiva p (evaluar-lista args amb)))
      (proc-exp (ids tipos cuerpo)
        (proc-val ids cuerpo amb))
      (apply-exp (rator rands)
        (let ((f (value-of rator amb)))
          (aplicar-procedimiento f (evaluar-lista rands amb))))
      (letrec-exp (tipos-ret nombres idss tiposs cuerpos cuerpo)
        (begin
          (verificar-no-vacio 'letrec nombres)
          (value-of cuerpo (extender-ambiente-rec nombres idss cuerpos amb))))
      (atomic-exp (cuerpo id manejador)
        (evaluar-atomic cuerpo id manejador amb))
      (abort-exp (e)
        (let ((mensaje (valor->string (value-of e amb))))
          (if salida-actual
              (salida-actual (list #f mensaje))
              (eopl:error 'abort "abort fuera de un bloque atomic: ~a" mensaje))))
      (new-exp (nombre campos exps)
        (let ((declarados (campos-del-registro nombre)))
          (begin
            (verificar-campos nombre declarados campos)
            (record-val nombre declarados
                        (ordenar-valores declarados campos (evaluar-lista exps amb))))))
      (field-exp (e campo)
        (record-campo (value-of e amb) campo)))))

(provide (all-defined-out))
