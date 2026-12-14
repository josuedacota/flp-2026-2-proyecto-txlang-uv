#lang eopl
;Autores: Josue David Cocoma Tascon 2477087, Juan Diego Montaño Vergara 2477334

(require "sintaxis.rkt")

;;; ==========================================================
;;; 6. Valores expresados (va antes del ambiente: ambiente usa valor?)
;;; ==========================================================
;; Los valores denotados son los mismos que los expresados: el ambiente liga
;; identificadores directamente a valores, y la mutación pasa por las
;; referencias (ref-val), que son índices al almacén. Esto difiere de EOPL 4.2,
;; donde el ambiente liga identificadores a referencias.

(define cualquier?
  (lambda (x) #t))

(define-datatype valor valor?
  (int-val (n integer?))
  (float-val (n real?))
  (string-val (s string?))
  (char-val (c char?))
  (bool-val (b boolean?))
  (unit-val)
  ;; índice de la celda en el almacén
  (ref-val (indice integer?))
  ;; clausura: parámetros, cuerpo y ambiente de definición (sin predicado,
  ;; ver el comentario del encabezado)
  (proc-val (ids (list-of symbol?)) (cuerpo expresion?) (amb cualquier?))
  ;; registro: nombre del tipo, campos y valores en el mismo orden
  (record-val (nombre symbol?) (campos (list-of symbol?)) (vals (list-of valor?))))

;;; Extractores: reportan error con eopl:error si el valor no es del tipo.

(define valor-error
  (lambda (esperado v)
    (eopl:error 'valor "se esperaba ~a y se encontró ~a" esperado (valor->texto v))))

(define valor->int
  (lambda (v)
    (cases valor v
      (int-val (n) n)
      (else (valor-error "int" v)))))

(define valor->float
  (lambda (v)
    (cases valor v
      (float-val (n) n)
      (else (valor-error "float" v)))))

(define valor->string
  (lambda (v)
    (cases valor v
      (string-val (s) s)
      (else (valor-error "string" v)))))

(define valor->char
  (lambda (v)
    (cases valor v
      (char-val (c) c)
      (else (valor-error "char" v)))))

(define valor->bool
  (lambda (v)
    (cases valor v
      (bool-val (b) b)
      (else (valor-error "bool" v)))))

;; índice de la celda de una referencia
(define valor->ref
  (lambda (v)
    (cases valor v
      (ref-val (i) i)
      (else (valor-error "ref" v)))))

(define valor->proc?
  (lambda (v)
    (cases valor v
      (proc-val (ids cuerpo amb) #t)
      (else #f))))

(define valor->record
  (lambda (v)
    (cases valor v
      (record-val (nombre campos vals) v)
      (else (valor-error "registro" v)))))

;; Valor del campo de un registro; error claro si el campo no existe.
(define record-campo
  (lambda (v campo)
    (cases valor v
      (record-val (nombre campos vals)
        (let buscar ((cs campos) (vs vals))
          (cond ((null? cs)
                 (eopl:error 'field "el registro ~s no tiene el campo ~s" nombre campo))
                ((eqv? (car cs) campo) (car vs))
                (else (buscar (cdr cs) (cdr vs))))))
      (else (valor-error "registro" v)))))

;;; Representación como texto (lo que imprime correr, print y to-string).
;;; Cadenas y caracteres se muestran sin comillas.

(define valor->texto
  (lambda (v)
    (cases valor v
      (int-val (n) (number->string n))
      (float-val (n) (number->string n))
      (string-val (s) s)
      (char-val (c) (string c))
      (bool-val (b) (if b "true" "false"))
      (unit-val () "unit")
      (ref-val (i) (string-append "<ref " (number->string i) ">"))
      (proc-val (ids cuerpo amb) "<procedimiento>")
      (record-val (nombre campos vals)
        (string-append (symbol->string nombre) " { "
                       (campos->texto campos vals) " }")))))

(define campos->texto
  (lambda (campos vals)
    (cond ((null? campos) "")
          ((null? (cdr campos))
           (string-append (symbol->string (car campos)) " = " (valor->texto (car vals))))
          (else
           (string-append (symbol->string (car campos)) " = " (valor->texto (car vals))
                          ", " (campos->texto (cdr campos) (cdr vals)))))))

(provide (all-defined-out))
