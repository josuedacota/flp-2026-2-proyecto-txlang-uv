#lang eopl
;Autores: Josue David Cocoma Tascon 2477087, Juan Diego Montaño Vergara 2477334

(require "sintaxis.rkt")
(require "unparse.rkt")

;;; ==========================================================
;;; 7. Chequeador de tipos
;;; ==========================================================
;; Trabaja sobre el árbol de sintaxis abstracta con un ambiente de tipos
;; (identificador -> tipo) y la tabla de registros ((nombre campos tipos) ...).
;; No consulta el almacén. abort tiene el tipo especial tipo-nunca, que es
;; compatible con cualquier tipo esperado porque de abort no se regresa.

(define tipo-nunca (nombre-tipo '<abort>))

(define nunca?
  (lambda (t)
    (cases tipo t
      (nombre-tipo (id) (eq? id '<abort>))
      (else #f))))

(define tipo->texto
  (lambda (t)
    (cases tipo t
      (int-tipo () "int")
      (float-tipo () "float")
      (bool-tipo () "bool")
      (string-tipo () "string")
      (char-tipo () "char")
      (unit-tipo () "unit")
      (ref-tipo (t1) (string-append "ref(" (tipo->texto t1) ")"))
      (proc-tipo (args ret)
        (string-append "(" (unir (map tipo->texto args) ", ") " -> "
                       (tipo->texto ret) ")"))
      (nombre-tipo (id) (if (eq? id '<abort>) "nunca" (symbol->string id))))))

;;; ----------------------------------------------------------
;;; Ambiente de tipos
;;; ----------------------------------------------------------

(define-datatype ambiente-tipos ambiente-tipos?
  (ambt-vacio)
  (ambt-ext
   (ids (list-of symbol?))
   (tipos (list-of tipo?))
   (padre ambiente-tipos?)))

(define extender-ambiente-tipos
  (lambda (ids tipos amb)
    (ambt-ext ids tipos amb)))

(define pos-simbolo
  (lambda (x lista)
    (let buscar ((l lista) (i 0))
      (cond ((null? l) #f)
            ((eq? (car l) x) i)
            (else (buscar (cdr l) (+ i 1)))))))

(define buscar-tipo
  (lambda (amb id)
    (cases ambiente-tipos amb
      (ambt-vacio ()
        (eopl:error 'chequeador "la variable ~s no está ligada" id))
      (ambt-ext (ids tipos padre)
        (let ((i (pos-simbolo id ids)))
          (if i
              (list-ref tipos i)
              (buscar-tipo padre id)))))))

;;; ----------------------------------------------------------
;;; Errores y compatibilidad
;;; ----------------------------------------------------------

(define error-esperado
  (lambda (contexto esperado encontrado)
    (eopl:error 'chequeador "~a: se esperaba ~a y se encontró ~a"
                contexto esperado (tipo->texto encontrado))))

(define categoria-simple
  (lambda (t)
    (cases tipo t
      (int-tipo () 'int)
      (float-tipo () 'float)
      (bool-tipo () 'bool)
      (string-tipo () 'string)
      (char-tipo () 'char)
      (unit-tipo () 'unit)
      (else #f))))

(define unificar-listas
  (lambda (l1 l2)
    (if (null? l1)
        '()
        (let ((u (unificar (car l1) (car l2))))
          (if u
              (let ((resto (unificar-listas (cdr l1) (cdr l2))))
                (if resto (cons u resto) #f))
              #f)))))

;; Tipo común de t1 y t2, o #f si no son compatibles. tipo-nunca se adapta a
;; cualquier tipo, a cualquier profundidad.
(define unificar
  (lambda (t1 t2)
    (cond ((nunca? t1) t2)
          ((nunca? t2) t1)
          (else
           (cases tipo t1
             (ref-tipo (a)
               (cases tipo t2
                 (ref-tipo (b)
                   (let ((u (unificar a b)))
                     (if u (ref-tipo u) #f)))
                 (else #f)))
             (proc-tipo (args1 ret1)
               (cases tipo t2
                 (proc-tipo (args2 ret2)
                   (if (= (length args1) (length args2))
                       (let ((us (unificar-listas args1 args2))
                             (ur (unificar ret1 ret2)))
                         (if (and us ur) (proc-tipo us ur) #f))
                       #f))
                 (else #f)))
             (nombre-tipo (id1)
               (cases tipo t2
                 (nombre-tipo (id2) (if (eq? id1 id2) t1 #f))
                 (else #f)))
             (else
              (let ((c (categoria-simple t1)))
                (if (and c (eq? c (categoria-simple t2))) t1 #f))))))))

(define exigir
  (lambda (contexto esperado encontrado)
    (if (unificar esperado encontrado)
        #t
        (error-esperado contexto (tipo->texto esperado) encontrado))))

(define exigir-lista
  (lambda (contexto esperados encontrados i)
    (if (null? esperados)
        #t
        (begin
          (exigir (string-append contexto " " (number->string i))
                  (car esperados) (car encontrados))
          (exigir-lista contexto (cdr esperados) (cdr encontrados) (+ i 1))))))

(define exigir-aridad
  (lambda (nombre esperada encontrada)
    (if (= esperada encontrada)
        #t
        (eopl:error 'chequeador "~a: se esperaba ~s argumento(s) y se encontró ~s"
                    nombre esperada encontrada))))

(define numerico?
  (lambda (t)
    (let ((c (categoria-simple t)))
      (or (eq? c 'int) (eq? c 'float)))))

(define comparable?
  (lambda (t)
    (cases tipo t
      (ref-tipo (t1) #t)
      (else (if (categoria-simple t) #t #f)))))

;;; ----------------------------------------------------------
;;; Registros
;;; ----------------------------------------------------------

(define dup-simbolos
  (lambda (ids)
    (cond ((null? ids) #f)
          ((memq (car ids) (cdr ids)) (car ids))
          (else (dup-simbolos (cdr ids))))))

(define ausente-en
  (lambda (ids en-ids)
    (cond ((null? ids) #f)
          ((memq (car ids) en-ids) (ausente-en (cdr ids) en-ids))
          (else (car ids)))))

(define construir-registros
  (lambda (decls)
    (map (lambda (d)
           (cases decl-registro d
             (registro-decl (nombre campos tipos) (list nombre campos tipos))))
         decls)))

(define verificar-tipo
  (lambda (t regs contexto)
    (cases tipo t
      (ref-tipo (t1) (verificar-tipo t1 regs contexto))
      (proc-tipo (args ret)
        (begin
          (for-each (lambda (a) (verificar-tipo a regs contexto)) args)
          (verificar-tipo ret regs contexto)))
      (nombre-tipo (id)
        (if (assq id regs)
            #t
            (eopl:error 'chequeador "~a: el tipo ~s no está declarado" contexto id)))
      (else #t))))

(define verificar-registro
  (lambda (r regs)
    (let ((nombre (car r)) (campos (cadr r)) (tipos (caddr r)))
      (begin
        (if (null? campos)
            (eopl:error 'chequeador "el registro ~s debe declarar al menos un campo" nombre)
            #t)
        (let ((repetido (dup-simbolos campos)))
          (if repetido
              (eopl:error 'chequeador "el registro ~s repite el campo ~s" nombre repetido)
              #t))
        (for-each (lambda (t)
                    (verificar-tipo t regs (string-append "registro " (symbol->string nombre))))
                  tipos)))))

(define verificar-registros
  (lambda (regs)
    (let ((repetido (dup-simbolos (map car regs))))
      (begin
        (if repetido
            (eopl:error 'chequeador "el registro ~s está declarado más de una vez" repetido)
            #t)
        (for-each (lambda (r) (verificar-registro r regs)) regs)))))

(define verificar-campos-new
  (lambda (nombre declarados dados)
    (let ((repetido (dup-simbolos dados))
          (sobrante (ausente-en dados declarados))
          (faltante (ausente-en declarados dados)))
      (cond ((null? dados)
             (eopl:error 'chequeador "new ~s: se esperaban los campos ~s y no se dio ninguno"
                         nombre declarados))
            (repetido
             (eopl:error 'chequeador "new ~s: el campo ~s se dio más de una vez" nombre repetido))
            (sobrante
             (eopl:error 'chequeador "new ~s: el campo ~s no existe en el registro" nombre sobrante))
            (faltante
             (eopl:error 'chequeador "new ~s: falta el campo ~s" nombre faltante))
            (else #t)))))

(define verificar-tipos-campos
  (lambda (nombre declarados tdecl dados ts)
    (if (null? declarados)
        #t
        (begin
          (exigir (string-append "new " (symbol->string nombre)
                                 ", campo " (symbol->string (car declarados)))
                  (car tdecl)
                  (list-ref ts (pos-simbolo (car declarados) dados)))
          (verificar-tipos-campos nombre (cdr declarados) (cdr tdecl) dados ts)))))

;;; ----------------------------------------------------------
;;; Primitivas
;;; ----------------------------------------------------------

(define tipo-par-numerico
  (lambda (nombre ts solo-enteros?)
    (begin
      (exigir-aridad nombre 2 (length ts))
      (let* ((t1 (car ts))
             (t2 (cadr ts))
             (ref (if (nunca? t1) t2 t1)))
        (begin
          (cond ((nunca? ref) #t)
                (solo-enteros? (exigir nombre (int-tipo) ref))
                ((numerico? ref) #t)
                (else (error-esperado nombre "int o float" ref)))
          (exigir nombre ref t1)
          (exigir nombre ref t2)
          ref)))))

(define tipo-comparacion
  (lambda (nombre ts)
    (begin
      (exigir-aridad nombre 2 (length ts))
      (let* ((t1 (car ts))
             (t2 (cadr ts))
             (ref (if (nunca? t1) t2 t1)))
        (begin
          (if (or (nunca? ref) (comparable? ref))
              #t
              (error-esperado nombre "int, float, bool, string, char, unit o ref(T)" ref))
          (exigir nombre ref t1)
          (exigir nombre ref t2)
          (bool-tipo))))))

(define tipo-logico
  (lambda (nombre ts n)
    (begin
      (exigir-aridad nombre n (length ts))
      (exigir-lista nombre
                    (if (= n 1) (list (bool-tipo)) (list (bool-tipo) (bool-tipo)))
                    ts 1)
      (bool-tipo))))

(define tipo-primitiva
  (lambda (p ts)
    (let ((nombre (unparse-primitiva p)))
      (cases primitiva p
        (suma-prim () (tipo-par-numerico nombre ts #f))
        (resta-prim () (tipo-par-numerico nombre ts #f))
        (mult-prim () (tipo-par-numerico nombre ts #f))
        (div-prim () (tipo-par-numerico nombre ts #f))
        (mod-prim () (tipo-par-numerico nombre ts #t))
        (mayor-prim () (begin (tipo-par-numerico nombre ts #f) (bool-tipo)))
        (menor-prim () (begin (tipo-par-numerico nombre ts #f) (bool-tipo)))
        (mayor-igual-prim () (begin (tipo-par-numerico nombre ts #f) (bool-tipo)))
        (menor-igual-prim () (begin (tipo-par-numerico nombre ts #f) (bool-tipo)))
        (igual-prim () (tipo-comparacion nombre ts))
        (diferente-prim () (tipo-comparacion nombre ts))
        (and-prim () (tipo-logico nombre ts 2))
        (or-prim () (tipo-logico nombre ts 2))
        (not-prim () (tipo-logico nombre ts 1))
        (concat-prim ()
          (begin
            (exigir-aridad nombre 2 (length ts))
            (exigir-lista nombre (list (string-tipo) (string-tipo)) ts 1)
            (string-tipo)))
        (length-prim ()
          (begin
            (exigir-aridad nombre 1 (length ts))
            (exigir nombre (string-tipo) (car ts))
            (int-tipo)))
        (to-string-prim ()
          (begin
            (exigir-aridad nombre 1 (length ts))
            (string-tipo)))
        (to-number-prim ()
          (begin
            (exigir-aridad nombre 1 (length ts))
            (exigir nombre (string-tipo) (car ts))
            (int-tipo)))
        (print-prim ()
          (begin
            (exigir-aridad nombre 1 (length ts))
            (unit-tipo)))))))

;; to-number devuelve int o float según el texto; con un literal el chequeador
;; lo sabe, y con cualquier otra expresión supone int.
(define tipo-to-number
  (lambda (args ts)
    (let ((base (tipo-primitiva (to-number-prim) ts)))
      (cases expresion (car args)
        (cadena-exp (s)
          (if (memv #\. (string->list (cadena->string s))) (float-tipo) base))
        (else base)))))

;;; ----------------------------------------------------------
;;; Expresiones
;;; ----------------------------------------------------------

(define tipos-de-lista
  (lambda (exps ambt regs)
    (if (null? exps)
        '()
        (let ((t (tipo-de (car exps) ambt regs)))
          (cons t (tipos-de-lista (cdr exps) ambt regs))))))

(define tipo-secuencia
  (lambda (exps ambt regs)
    (let ((t (tipo-de (car exps) ambt regs)))
      (if (null? (cdr exps))
          t
          (tipo-secuencia (cdr exps) ambt regs)))))

(define exigir-bool-lista
  (lambda (contexto exps ambt regs)
    (if (null? exps)
        #t
        (begin
          (exigir contexto (bool-tipo) (tipo-de (car exps) ambt regs))
          (exigir-bool-lista contexto (cdr exps) ambt regs)))))

(define unificar-ramas
  (lambda (exps ambt regs)
    (let recorrer ((acum (tipo-de (car exps) ambt regs)) (resto (cdr exps)))
      (if (null? resto)
          acum
          (let* ((t2 (tipo-de (car resto) ambt regs))
                 (u (unificar acum t2)))
            (if u
                (recorrer u (cdr resto))
                (error-esperado "if (ramas)" (tipo->texto acum) t2)))))))

(define verificar-funciones-letrec
  (lambda (nombres idss tiposs tipos-ret cuerpos amb-rec regs)
    (if (null? nombres)
        #t
        (let* ((amb-fn (extender-ambiente-tipos (car idss) (car tiposs) amb-rec))
               (tc (tipo-de (car cuerpos) amb-fn regs)))
          (begin
            (exigir (string-append "letrec " (symbol->string (car nombres)) " (cuerpo)")
                    (car tipos-ret) tc)
            (verificar-funciones-letrec (cdr nombres) (cdr idss) (cdr tiposs)
                                        (cdr tipos-ret) (cdr cuerpos) amb-rec regs))))))

(define tipo-de
  (lambda (exp ambt regs)
    (cases expresion exp
      (lit-exp (n) (int-tipo))
      (flotante-exp (n) (float-tipo))
      (cadena-exp (s) (string-tipo))
      (caracter-exp (c) (char-tipo))
      (true-exp () (bool-tipo))
      (false-exp () (bool-tipo))
      (unit-exp () (unit-tipo))
      (var-exp (id) (buscar-tipo ambt id))
      (let-exp (ids exps cuerpo)
        (begin
          (if (null? ids)
              (eopl:error 'chequeador "let: se requiere al menos una ligadura")
              #t)
          (tipo-de cuerpo
                   (extender-ambiente-tipos ids (tipos-de-lista exps ambt regs) ambt)
                   regs)))
      (ref-exp (e)
        (ref-tipo (tipo-de e ambt regs)))
      (deref-exp (e)
        (let ((t (tipo-de e ambt regs)))
          (if (nunca? t)
              t
              (cases tipo t
                (ref-tipo (t1) t1)
                (else (error-esperado "deref" "ref(T)" t))))))
      (set-exp (e1 e2)
        (let* ((t1 (tipo-de e1 ambt regs))
               (t2 (tipo-de e2 ambt regs)))
          (if (nunca? t1)
              (unit-tipo)
              (cases tipo t1
                (ref-tipo (t)
                  (begin (exigir "set" t t2)
                         (unit-tipo)))
                (else (error-esperado "set" "ref(T)" t1))))))
      (begin-exp (e1 es)
        (tipo-secuencia (cons e1 es) ambt regs))
      (if-exp (prueba entonces pruebas-elif ramas-elif sino)
        (begin
          (exigir "if (prueba)" (bool-tipo) (tipo-de prueba ambt regs))
          (exigir-bool-lista "elif (prueba)" pruebas-elif ambt regs)
          (unificar-ramas (cons entonces (append ramas-elif (list sino))) ambt regs)))
      (while-exp (prueba cuerpo)
        (begin
          (exigir "while (condición)" (bool-tipo) (tipo-de prueba ambt regs))
          (tipo-de cuerpo ambt regs)
          (unit-tipo)))
      (prim-exp (p args)
        (let ((ts (tipos-de-lista args ambt regs)))
          (cases primitiva p
            (to-number-prim () (tipo-to-number args ts))
            (else (tipo-primitiva p ts)))))
      (proc-exp (ids tipos cuerpo)
        (begin
          (for-each (lambda (t) (verificar-tipo t regs "proc")) tipos)
          (let ((repetido (dup-simbolos ids)))
            (if repetido
                (eopl:error 'chequeador "proc: el parámetro ~s está repetido" repetido)
                #t))
          (proc-tipo tipos
                     (tipo-de cuerpo (extender-ambiente-tipos ids tipos ambt) regs))))
      (apply-exp (rator rands)
        (let* ((tf (tipo-de rator ambt regs))
               (ts (tipos-de-lista rands ambt regs)))
          (if (nunca? tf)
              tipo-nunca
              (cases tipo tf
                (proc-tipo (params ret)
                  (begin
                    (exigir-aridad "apply" (length params) (length ts))
                    (exigir-lista "apply (argumento)" params ts 1)
                    ret))
                (else (error-esperado "apply (operador)"
                                      "un procedimiento (T1, ... -> T)" tf))))))
      (letrec-exp (tipos-ret nombres idss tiposs cuerpos cuerpo)
        (begin
          (if (null? nombres)
              (eopl:error 'chequeador "letrec: se requiere al menos una función")
              #t)
          (for-each (lambda (t) (verificar-tipo t regs "letrec")) tipos-ret)
          (for-each (lambda (ts)
                      (for-each (lambda (t) (verificar-tipo t regs "letrec")) ts))
                    tiposs)
          (let* ((tipos-fn (map (lambda (ts tr) (proc-tipo ts tr)) tiposs tipos-ret))
                 (amb-rec (extender-ambiente-tipos nombres tipos-fn ambt)))
            (begin
              (verificar-funciones-letrec nombres idss tiposs tipos-ret cuerpos amb-rec regs)
              (tipo-de cuerpo amb-rec regs)))))
      (atomic-exp (cuerpo id manejador)
        (let* ((tc (tipo-de cuerpo ambt regs))
               (th (tipo-de manejador
                            (extender-ambiente-tipos (list id) (list (string-tipo)) ambt)
                            regs))
               (u (unificar tc th)))
          (if u
              u
              (error-esperado "atomic (manejador)" (tipo->texto tc) th))))
      (abort-exp (e)
        (begin
          (exigir "abort" (string-tipo) (tipo-de e ambt regs))
          tipo-nunca))
      (new-exp (nombre campos exps)
        (let ((reg (assq nombre regs)))
          (if reg
              (begin
                (verificar-campos-new nombre (cadr reg) campos)
                (verificar-tipos-campos nombre (cadr reg) (caddr reg) campos
                                        (tipos-de-lista exps ambt regs))
                (nombre-tipo nombre))
              (eopl:error 'chequeador "new: el registro ~s no está declarado" nombre))))
      (field-exp (e campo)
        (let ((t (tipo-de e ambt regs)))
          (if (nunca? t)
              t
              (cases tipo t
                (nombre-tipo (nombre)
                  (let ((reg (assq nombre regs)))
                    (if (and reg (memq campo (cadr reg)))
                        (list-ref (caddr reg) (pos-simbolo campo (cadr reg)))
                        (eopl:error 'chequeador "field: el registro ~s no declara el campo ~s"
                                    nombre campo))))
                (else (error-esperado "field" "un registro" t)))))))))

;;; ----------------------------------------------------------
;;; Programa
;;; ----------------------------------------------------------

;; Devuelve el tipo del programa o reporta el primer error de tipos.
(define chequear-programa
  (lambda (pgm)
    (cases programa pgm
      (un-programa (decls cuerpo)
        (let ((regs (construir-registros decls)))
          (begin
            (verificar-registros regs)
            (tipo-de cuerpo (ambt-vacio) regs)))))))

;; Tipo del programa, escrito como texto: "int", "ref(bool)", "(int -> int)".
(define tipo-del-programa
  (lambda (texto)
    (tipo->texto (chequear-programa (scan&parse texto)))))

(provide (all-defined-out))
