#lang eopl
;Autores: Josue David Cocoma Tascon 2477087, Juan Diego Montaño Vergara 2477334

(require "sintaxis.rkt")
(require "valores.rkt")
(require "ambiente.rkt")
(require "almacen.rkt")
(require "tipos.rkt")
(require "interprete.rkt")

;;; ==========================================================
;;; 9. Interfaz
;;; ==========================================================
(define interpretar
  (lambda (texto)
    (let ((pgm (scan&parse texto)))
      (begin
        (chequear-programa pgm)
        (inicializar-almacen!)
        (reiniciar-salida!)
        (cases programa pgm
          (un-programa (decls cuerpo)
            (begin
              (registrar-registros! decls)
              (value-of cuerpo (ambiente-vacio)))))))))

;; Lo que usan las baterías: un texto de TxLang-UV y el valor como texto.
(define correr
  (lambda (texto) (valor->texto (interpretar texto))))

(provide (all-defined-out))
