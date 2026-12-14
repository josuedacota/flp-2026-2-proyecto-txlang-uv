#lang eopl
;Autores: Josue David Cocoma Tascon 2477087, Juan Diego Montaño Vergara 2477334

(require "valores.rkt")

;;; ==========================================================
;;; 5. TAD almacén
;;; ==========================================================
;; Liga referencias (índices) a valores. Interfaz:
;;   (inicializar-almacen!), (nueva-celda! v) -> índice,
;;   (leer-celda i), (escribir-celda! i v), (tamano-almacen)
;; Transacciones: (abrir-transaccion!), (confirmar-transaccion!),
;; (revertir-transaccion!). escribir-celda! anota el valor anterior y las
;; celdas creadas se reconocen por el tamaño que había al abrir.

(define capacidad-inicial 16)
(define almacen-celdas (make-vector capacidad-inicial #f))
(define almacen-tamano 0)

;; Registro de una transacción: cuántas celdas había al entrar y, por cada
;; celda anterior que se escribió, el par (índice . valor que tenía al entrar).
(define-datatype transaccion transaccion?
  (una-transaccion
   (tamano-inicial integer?)
   (registro (list-of pair?))))

;; Pila de transacciones abiertas: la primera es la más interna.
(define transacciones '())

(define inicializar-almacen!
  (lambda ()
    (set! almacen-celdas (make-vector capacidad-inicial #f))
    (set! almacen-tamano 0)
    (set! transacciones '())))

(define tamano-almacen
  (lambda () almacen-tamano))

(define copiar-vector!
  (lambda (origen destino n)
    (let copiar ((i 0))
      (if (< i n)
          (begin (vector-set! destino i (vector-ref origen i))
                 (copiar (+ i 1)))
          destino))))

(define crecer-almacen!
  (lambda ()
    (set! almacen-celdas
          (copiar-vector! almacen-celdas
                          (make-vector (* 2 (vector-length almacen-celdas)) #f)
                          almacen-tamano))))

(define nueva-celda!
  (lambda (v)
    (begin
      (if (= almacen-tamano (vector-length almacen-celdas))
          (crecer-almacen!)
          #f)
      (vector-set! almacen-celdas almacen-tamano v)
      (set! almacen-tamano (+ almacen-tamano 1))
      (- almacen-tamano 1))))

(define verificar-celda
  (lambda (operacion i)
    (if (and (integer? i) (>= i 0) (< i almacen-tamano))
        #t
        (eopl:error operacion "la referencia ~s no existe en el almacén" i))))

(define leer-celda
  (lambda (i)
    (begin
      (verificar-celda 'deref i)
      (vector-ref almacen-celdas i))))

;; Agrega (i . anterior) al registro de t solo si la celda i ya existía al
;; abrir t y todavía no está anotada: importa el valor de ANTES de la
;; primera escritura.
(define anotar
  (lambda (t i anterior)
    (cases transaccion t
      (una-transaccion (tamano registro)
        (if (and (< i tamano) (not (assv i registro)))
            (una-transaccion tamano (cons (cons i anterior) registro))
            t)))))

(define escribir-celda!
  (lambda (i v)
    (begin
      (verificar-celda 'set i)
      (if (pair? transacciones)
          (set! transacciones
                (cons (anotar (car transacciones) i (vector-ref almacen-celdas i))
                      (cdr transacciones)))
          #f)
      (vector-set! almacen-celdas i v))))

(define abrir-transaccion!
  (lambda ()
    (set! transacciones
          (cons (una-transaccion almacen-tamano '()) transacciones))))

;; Las escrituras quedan. Si hay una transacción padre, hereda las anotaciones
;; de la hija para poder deshacerlas si después ella aborta.
(define confirmar-transaccion!
  (lambda ()
    (let ((hija (car transacciones))
          (resto (cdr transacciones)))
      (set! transacciones
            (if (null? resto)
                '()
                (cons (heredar (car resto) hija) (cdr resto)))))))

;; Pasa al padre las anotaciones de la hija, de la más antigua a la más nueva.
(define heredar
  (lambda (padre hija)
    (cases transaccion hija
      (una-transaccion (tamano registro)
        (let recorrer ((pendientes (reverse registro)) (t padre))
          (if (null? pendientes)
              t
              (recorrer (cdr pendientes)
                        (anotar t (car (car pendientes))
                                (cdr (car pendientes))))))))))

;; Restaura las celdas anotadas, de la escritura más reciente a la más antigua,
;; y descarta las celdas creadas dentro del bloque.
(define revertir-transaccion!
  (lambda ()
    (cases transaccion (car transacciones)
      (una-transaccion (tamano registro)
        (begin
          (for-each (lambda (par)
                      (vector-set! almacen-celdas (car par) (cdr par)))
                    registro)
          (set! almacen-tamano tamano)
          (set! transacciones (cdr transacciones)))))))

(provide (all-defined-out))
