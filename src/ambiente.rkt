#lang eopl
;Autores: Josue David Cocoma Tascon 2477087, Juan Diego Montaño Vergara 2477334

(require "sintaxis.rkt")
(require "valores.rkt")

;;; ==========================================================
;;; 4. TAD ambiente
;;; ==========================================================
;; Liga identificadores a valores (no a referencias). Interfaz:
;;   (ambiente-vacio), (extender-ambiente ids vals amb),
;;   (extender-ambiente-rec nombres params cuerpos amb), (buscar-ambiente amb id)
;; El ambiente de letrec guarda parámetros y cuerpos; la clausura se arma al
;; buscar el nombre, con el mismo ambiente recursivo como entorno.

(define-datatype ambiente ambiente?
  (amb-vacio)
  (amb-extendido
   (ids (list-of symbol?))
   (vals (list-of valor?))
   (padre ambiente?))
  (amb-extendido-rec
   (nombres (list-of symbol?))
   (params (list-of (list-of symbol?)))
   (cuerpos (list-of expresion?))
   (padre ambiente?)))

(define ambiente-vacio
  (lambda () (amb-vacio)))

;; Verifica que ids y vals tengan la misma longitud y que amb sea un ambiente.
(define extender-ambiente
  (lambda (ids vals amb)
    (if (= (length ids) (length vals))
        (amb-extendido ids vals amb)
        (eopl:error 'extender-ambiente
                    "se esperaban ~s valores y llegaron ~s" (length ids) (length vals)))))

(define extender-ambiente-rec
  (lambda (nombres params cuerpos amb)
    (amb-extendido-rec nombres params cuerpos amb)))

;; Posición de x en la lista, o #f
(define posicion
  (lambda (x lista)
    (let buscar ((l lista) (i 0))
      (cond ((null? l) #f)
            ((eqv? (car l) x) i)
            (else (buscar (cdr l) (+ i 1)))))))

(define buscar-ambiente
  (lambda (amb id)
    (cases ambiente amb
      (amb-vacio ()
        (eopl:error 'buscar-ambiente "variable no ligada: ~s" id))
      (amb-extendido (ids vals padre)
        (let ((i (posicion id ids)))
          (if i
              (list-ref vals i)
              (buscar-ambiente padre id))))
      (amb-extendido-rec (nombres params cuerpos padre)
        (let ((i (posicion id nombres)))
          (if i
              (proc-val (list-ref params i) (list-ref cuerpos i) amb)
              (buscar-ambiente padre id)))))))

(provide (all-defined-out))
