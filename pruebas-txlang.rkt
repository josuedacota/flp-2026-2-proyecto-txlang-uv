#lang eopl
;Autores: Josue David Cocoma Tascon 2477087, Juan Diego Montaño Vergara 2477334 

#|
  Batería de pruebas del interpretador de TxLang-UV.

  Cada prueba compara el texto que devuelve `correr` con el que se espera, o
  comprueba que un programa se rechace. La primera entrega deja aquí al
  menos 15 programas que cubran todo su alcance; la segunda, al menos 20 que
  cubran el proyecto completo y al menos 5 programas mal tipados con el
  error que el chequeador reporta en cada uno.

  Se ejecuta con:  racket pruebas-txlang.rkt
|#

(require (only-in racket/base with-handlers exn:fail? exn-message))
(require "interprete-txlang.rkt")

(define pasadas 0)
(define fallidas 0)

;; Corre el programa y, si aborta, devuelve el mensaje precedido de ERROR.
(define intentar
  (lambda (texto)
    (with-handlers ((exn:fail? (lambda (e) (string-append "ERROR: " (exn-message e)))))
      (correr texto))))

(define empieza-con-error?
  (lambda (texto)
    (and (>= (string-length texto) 5) (string=? (substring texto 0 5) "ERROR"))))

(define verificar
  (lambda (etiqueta obtenido esperado)
    (if (string=? obtenido esperado)
        (begin (set! pasadas (+ pasadas 1))
               (eopl:printf "  ok    ~a~%" etiqueta))
        (begin (set! fallidas (+ fallidas 1))
               (eopl:printf "  FALLA ~a: se esperaba ~s y llegó ~s~%"
                            etiqueta esperado obtenido)))))

;; El programa devuelve el texto esperado.
(define prueba
  (lambda (etiqueta texto esperado)
    (verificar etiqueta (intentar texto) esperado)))

;; El chequeador asigna al programa el tipo esperado.
(define prueba-tipo
  (lambda (etiqueta texto esperado)
    (verificar etiqueta
               (with-handlers ((exn:fail? (lambda (e) (string-append "ERROR: " (exn-message e)))))
                 (tipo-del-programa texto))
               esperado)))

;; El programa se rechaza, por el chequeador o por el intérprete.
(define prueba-rechazo
  (lambda (etiqueta texto)
    (let ((r (intentar texto)))
      (if (empieza-con-error? r)
          (begin (set! pasadas (+ pasadas 1))
                 (eopl:printf "  ok    ~a  [~a]~%" etiqueta r))
          (begin (set! fallidas (+ fallidas 1))
                 (eopl:printf "  FALLA ~a: se esperaba un rechazo y llegó ~s~%" etiqueta r))))))

;; unparse del árbol de un texto vuelve a parsear al mismo árbol.
(define ida-y-vuelta
  (lambda (etiqueta texto)
    (let ((una (unparse (scan&parse texto))))
      (verificar etiqueta (unparse (scan&parse una)) una))))

;;; ==========================================================
;;; Primera entrega: léxico, gramática, unparse y núcleo
;;; ==========================================================

(eopl:printf "~%== Primera entrega ==~%")

(prueba "literal entero" "42" "42")
(ida-y-vuelta "unparse de un literal" "42")

;; Agregue aquí las pruebas de la primera entrega: literales de cada clase,
;; let, ref/deref/set, begin, if con elif, while, cada primitiva, proc y
;; apply, letrec con recursión mutua. Por ejemplo:
;;
;; (prueba "let y suma" "let a = 1, b = 2 in +(a, b) end" "3")
;; (prueba "una celda" "let c = ref(0) in begin set c := 5; deref(c) end end" "5")
;; (prueba-rechazo "if con prueba no booleana" "if 1 then 2 else 3 end")

(ida-y-vuelta "unparse: literales de cada clase"
  "let a = 3.14, b = -7, c = 'x', d = \"hola mundo\", e = true, f = unit in a end")
(ida-y-vuelta "unparse: comentarios de línea y de bloque"
  "// comentario de línea
   #| comentario
      de bloque |#
   +(1, 2) // otro")
(ida-y-vuelta "unparse: if con varios elif"
  "if true then 1 elif false then 2 elif true then 3 else 4 end")
(ida-y-vuelta "unparse: proc con tipos de orden superior"
  "let f = proc (g: (int, bool -> unit), r: ref(ref(float))) 1 end in apply f (2, 3) end")
(ida-y-vuelta "unparse: letrec con recursión mutua"
  "letrec bool par (n: int) = if ==(n, 0) then true else apply impar (-(n, 1)) end
          bool impar (n: int) = if ==(n, 0) then false else apply par (-(n, 1)) end
   in apply par (4) end")
(ida-y-vuelta "unparse: record, new y field"
  "record Cuenta { titular: string, saldo: ref(int) }
   let c = new Cuenta { titular = \"Ana\", saldo = ref(300) } in deref(field(c, saldo)) end")
(ida-y-vuelta "unparse: atomic anidado"
  "atomic begin atomic abort(\"x\") onfail (m) print(m) end; 1 end onfail (m) -1 end")

;; Rechazos del parser 
(prueba-rechazo "parser: | dentro de un comentario de bloque" "#| a | b |# 1")
(prueba-rechazo "parser: if sin else" "if true then 1 end")
(prueba-rechazo "parser: palabra reservada como identificador" "let let = 1 in 2 end")

(prueba "literal flotante" "3.14" "3.14")
(prueba "literal cadena" "\"hola\"" "hola")
(prueba "literal carácter" "'a'" "a")
(prueba "comentarios no cambian el valor" "// hola
  #| bloque |# 5" "5")

;; Primitivas
(prueba "suma" "+(1, 2)" "3")
(prueba "resta con negativo literal" "-(5, -3)" "8")
(prueba "multiplicación" "*(6, 7)" "42")
(prueba "división entera" "/(7, 2)" "3")
(prueba "resto" "%(7, 2)" "1")
(prueba "suma de flotantes" "+(1.5, 2.5)" "4.0")
(prueba "división de flotantes" "/(1.0, 4.0)" "0.25")
(prueba-rechazo "división por cero entera" "/(1, 0)")
(prueba-rechazo "resto por cero" "%(1, 0)")
(prueba-rechazo "división por cero flotante" "/(1.0, 0.0)")
(prueba-rechazo "suma de int y float" "+(1, 2.5)")
(prueba-rechazo "resto con flotantes" "%(5.0, 2.0)")
(prueba "menor" "<(1, 2)" "true")
(prueba "mayor o igual" ">=(2, 2)" "true")
(prueba "igualdad de cadenas" "==(\"a\", \"a\")" "true")
(prueba "diferente" "!=(1, 2)" "true")
(prueba-rechazo "igualdad entre int y float" "==(1, 1.0)")
(prueba "and" "and(true, false)" "false")
(prueba "or" "or(false, true)" "true")
(prueba "not" "not(true)" "false")
(prueba-rechazo "not con un entero" "not(1)")
(prueba "concat" "concat(\"ho\", \"la\")" "hola")
(prueba "length" "length(\"hola\")" "4")
(prueba "to-string" "to-string(42)" "42")
(prueba "to-number entero" "to-number(\"42\")" "42")
(prueba "to-number flotante" "to-number(\"3.5\")" "3.5")
(prueba-rechazo "to-number de texto no numérico" "to-number(\"abc\")")
(prueba "print devuelve unit" "print(\"hola\")" "unit")
(prueba-rechazo "aridad: + con un argumento" "+(1)")

;; Ambiente, let y variables
(prueba "let y suma" "let a = 1, b = 2 in +(a, b) end" "3")
(prueba "let: las ligaduras no se ven entre sí"
  "let a = 1 in let a = 2, b = a in b end end" "1")
(prueba "let anidado sombrea" "let x = 1 in let x = 2 in x end end" "2")
(prueba-rechazo "variable no ligada" "x")

;; Almacén: ref, deref, set
(prueba "una celda" "let c = ref(0) in begin set c := 5; deref(c) end end" "5")
(prueba "set devuelve unit" "let c = ref(0) in set c := 1 end" "unit")
(prueba "celdas independientes"
  "let a = ref(1), b = ref(2) in begin set a := 10; deref(b) end end" "2")
(prueba "alias de una celda"
  "let a = ref(1) in let b = a in begin set b := 7; deref(a) end end end" "7")
(prueba-rechazo "deref de un entero" "deref(5)")
(prueba-rechazo "set sobre un valor que no es referencia" "set 1 := 2")
(begin
  (inicializar-almacen!)
  (let* ((i (nueva-celda! (int-val 9)))
         (j (nueva-celda! (int-val 1))))
    (begin
      (escribir-celda! i (int-val 5))
      (verificar "almacén: escritura y lectura" (valor->texto (leer-celda i)) "5")
      (verificar "almacén: celdas distintas" (valor->texto (leer-celda j)) "1")
      (verificar "almacén: tamaño" (number->string (tamano-almacen)) "2"))))
(begin
  (inicializar-almacen!)
  (let llenar ((n 0))
    (if (< n 100) (begin (nueva-celda! (int-val n)) (llenar (+ n 1))) #f))
  (verificar "almacén: crece más allá de la capacidad inicial"
             (valor->texto (leer-celda 99)) "99"))
(begin
  (inicializar-almacen!)
  (verificar "almacén: referencia inexistente"
             (with-handlers ((exn:fail? (lambda (e) "error")))
               (valor->texto (leer-celda 0)))
             "error"))

;; Secuencia, condicionales y ciclo
(prueba "begin devuelve el último" "begin 1; 2; 3 end" "3")
(prueba "if rama then" "if true then 1 else 2 end" "1")
(prueba "if rama else" "if false then 1 else 2 end" "2")
(prueba "if con varios elif" "if false then 1 elif false then 2 elif true then 3 else 4 end" "3")
(prueba-rechazo "if con prueba no booleana" "if 1 then 2 else 3 end")
(prueba-rechazo "elif con prueba no booleana" "if false then 1 elif 5 then 2 else 3 end")
(prueba "while devuelve unit" "while false do 1 end" "unit")
(prueba "while acumula"
  "let i = ref(0), s = ref(0) in
   begin
     while <(deref(i), 5) do
       begin set i := +(deref(i), 1); set s := +(deref(s), deref(i)) end
     end;
     deref(s)
   end end" "15")
(prueba-rechazo "while con condición no booleana" "while 0 do 1 end")

;; Procedimientos, clausuras y letrec
(prueba "proc y apply" "let f = proc (x: int, y: int) +(x, y) end in apply f (3, 4) end" "7")
(prueba "apply de proc anónimo" "apply proc (x: int) *(x, 2) end (21)" "42")
(prueba "alcance léxico"
  "let x = 1 in let f = proc (y: int) +(x, y) end in let x = 100 in apply f (1) end end end" "2")
(prueba "clausura que recuerda su celda"
  "let mk = proc (n: int) let c = ref(n) in proc () begin set c := +(deref(c), 1); deref(c) end end end end
   in let k = apply mk (10) in begin apply k (); apply k () end end end" "12")
(prueba "referencia como argumento"
  "let c = ref(10), inc = proc (r: ref(int)) set r := +(deref(r), 1) end
   in begin apply inc (c); apply inc (c); deref(c) end end" "12")
(prueba-rechazo "apply de un valor que no es procedimiento" "apply 5 (1)")
(prueba-rechazo "apply con aridad incorrecta" "let f = proc (x: int) x end in apply f (1, 2) end")
(prueba "letrec factorial"
  "letrec int fact (n: int) = if ==(n, 0) then 1 else *(n, apply fact (-(n, 1))) end
   in apply fact (5) end" "120")
(prueba "letrec recursión mutua"
  "letrec bool par (n: int) = if ==(n, 0) then true else apply impar (-(n, 1)) end
          bool impar (n: int) = if ==(n, 0) then false else apply par (-(n, 1)) end
   in apply par (10) end" "true")
(prueba "letrec con ciclo y celdas"
  "letrec int suma (c: ref(int), n: int) =
     if ==(n, 0) then deref(c) else begin set c := +(deref(c), n); apply suma (c, -(n, 1)) end end
   in apply suma (ref(0), 4) end" "10")

;;; ==========================================================
;;; Segunda entrega: transacciones, registros y tipos
;;; ==========================================================

(eopl:printf "~%== Segunda entrega ==~%")

;; Agregue aquí las pruebas de la segunda entrega: bloques atomic que
;; confirman y que revierten, anidamiento, registros, y al menos cinco
;; programas mal tipados con prueba-rechazo o prueba-tipo. Por ejemplo:
;;
;; (prueba-tipo "tipo de un proc" "proc (x: int) x end" "(int -> int)")
;; (prueba-rechazo "suma de int y bool" "+(1, true)")

;; Transacciones
(prueba "atomic confirma"
  "let c = ref(1) in begin atomic set c := 2 onfail (m) unit end; deref(c) end end" "2")
(prueba "atomic devuelve el valor del cuerpo" "atomic 7 onfail (m) 0 end" "7")
(prueba "deref ve lo tentativo"
  "let c = ref(1) in atomic begin set c := 9; deref(c) end onfail (m) 0 end end" "9")
(prueba "abort revierte y el manejador recibe el mensaje"
  "let c = ref(1) in
   let r = atomic begin set c := 2; set c := 3; abort(\"no\") end onfail (m) m end
   in concat(r, to-string(deref(c))) end end" "no1")
(prueba "la hija aborta y revierte solo lo suyo"
  "let a = ref(1), b = ref(1) in
   begin
     atomic
       begin set a := 2;
             atomic begin set b := 99; abort(\"x\") end onfail (m) unit end
       end
     onfail (m) unit end;
     concat(to-string(deref(a)), to-string(deref(b)))
   end end" "21")
(prueba "la hija confirma y el padre aborta"
  "let a = ref(1) in
   begin
     atomic begin atomic set a := 2 onfail (m) unit end; abort(\"x\") end
     onfail (m) unit end;
     deref(a)
   end end" "1")
(prueba "abort en el manejador lo atrapa el padre"
  "let a = ref(1) in
   begin
     atomic
       begin set a := 2;
             atomic abort(\"hija\") onfail (m) abort(\"manejador\") end
       end
     onfail (m) concat(m, to-string(deref(a))) end
   end end" "manejador1")
(prueba "abort desde un procedimiento"
  "let a = ref(1) in
   let f = proc () begin set a := 5; abort(\"f\") end end
   in begin atomic apply f () onfail (m) unit end; deref(a) end end end" "1")
(prueba "celda creada dentro se descarta y el almacén sigue sirviendo"
  "let a = ref(1) in
   begin
     atomic let b = ref(2) in abort(\"x\") end onfail (m) unit end;
     let d = ref(3) in +(deref(a), deref(d)) end
   end end" "4")
(prueba-rechazo "abort fuera de atomic" "abort(\"solo\")")
(prueba-rechazo "abort con un mensaje que no es cadena" "atomic abort(1) onfail (m) 0 end")


;; Registros
(define contiene?
  (lambda (texto fragmento)
    (let ((n (string-length texto)) (m (string-length fragmento)))
      (let buscar ((i 0))
        (cond ((> (+ i m) n) #f)
              ((string=? (substring texto i (+ i m)) fragmento) #t)
              (else (buscar (+ i 1))))))))

;; El chequeador rechaza el programa y el mensaje contiene el fragmento.
(define prueba-mal-tipado
  (lambda (etiqueta texto fragmento)
    (let ((r (with-handlers ((exn:fail? (lambda (e) (string-append "ERROR: " (exn-message e)))))
               (begin (tipo-del-programa texto) "SIN ERROR"))))
      (if (and (empieza-con-error? r) (contiene? r fragmento))
          (begin (set! pasadas (+ pasadas 1))
                 (eopl:printf "  ok    ~a  [~a]~%" etiqueta r))
          (begin (set! fallidas (+ fallidas 1))
                 (eopl:printf "  FALLA ~a: se esperaba un error con ~s y llegó ~s~%"
                              etiqueta fragmento r))))))

;; Evalúa sin pasar por el chequeador, para probar los errores del evaluador.
(define evaluar-sin-chequeo
  (lambda (texto)
    (with-handlers ((exn:fail? (lambda (e) (string-append "ERROR: " (exn-message e)))))
      (let ((pgm (scan&parse texto)))
        (begin
          (inicializar-almacen!)
          (reiniciar-salida!)
          (cases programa pgm
            (un-programa (decls cuerpo)
              (begin
                (registrar-registros! decls)
                (valor->texto (value-of cuerpo (ambiente-vacio)))))))))))

(define prueba-error-evaluador
  (lambda (etiqueta texto fragmento)
    (let ((r (evaluar-sin-chequeo texto)))
      (if (and (empieza-con-error? r) (contiene? r fragmento))
          (begin (set! pasadas (+ pasadas 1))
                 (eopl:printf "  ok    ~a  [~a]~%" etiqueta r))
          (begin (set! fallidas (+ fallidas 1))
                 (eopl:printf "  FALLA ~a: se esperaba un error con ~s y llegó ~s~%"
                              etiqueta fragmento r))))))

(prueba "registro: acceso a un campo"
  "record P { nombre: string, edad: int }
   let p = new P { nombre = \"Ana\", edad = 30 } in field(p, edad) end" "30")
(prueba "registro: los campos van en cualquier orden"
  "record P { nombre: string, edad: int }
   let p = new P { edad = 30, nombre = \"Ana\" } in field(p, nombre) end" "Ana")
(prueba "registro: campo mutable"
  "record Caja { valor: ref(int) }
   let c = new Caja { valor = ref(1) } in
     begin set field(c, valor) := 8; deref(field(c, valor)) end
   end" "8")
(prueba "registro: dos registros declarados"
  "record A { x: int }
   record B { a: A, y: int }
   let b = new B { y = 2, a = new A { x = 5 } } in +(field(field(b, a), x), field(b, y)) end" "7")
(prueba "registro: se pasa a un procedimiento"
  "record P { x: int }
   let f = proc (p: P) field(p, x) end in apply f (new P { x = 9 }) end" "9")
(prueba "registro: la reversión no toca la identidad del registro"
  "record Cuenta { saldo: ref(int) }
   let c = new Cuenta { saldo = ref(100) } in
     begin
       atomic begin set field(c, saldo) := 0; abort(\"x\") end onfail (m) unit end;
       deref(field(c, saldo))
     end
   end" "100")
(prueba-rechazo "registro: falta un campo"
  "record P { a: int, b: int } new P { a = 1 }")
(prueba-rechazo "registro: sobra un campo"
  "record P { a: int } new P { a = 1, b = 2 }")
(prueba-rechazo "registro: campo repetido"
  "record P { a: int } new P { a = 1, a = 2 }")
(prueba-rechazo "registro: campo inexistente en field"
  "record P { a: int } let p = new P { a = 1 } in field(p, z) end")
(prueba-rechazo "registro: new de un registro no declarado" "new Z { a = 1 }")
(prueba-rechazo "registro: record sin campos" "record P { } 1")
(prueba-rechazo "registro: new sin campos" "record P { a: int } new P { }")
(prueba-rechazo "registro: declarado dos veces" "record P { a: int } record P { b: int } 1")
(prueba-rechazo "registro: campo repetido en la declaración" "record P { a: int, a: bool } 1")
(prueba-rechazo "registro: tipo de campo no declarado" "record P { a: Q } 1")

(prueba-error-evaluador "evaluador: falta un campo en new"
  "record P { a: int, b: int } new P { a = 1 }" "falta el campo")
(prueba-error-evaluador "evaluador: sobra un campo en new"
  "record P { a: int } new P { a = 1, b = 2 }" "no existe en el registro")
(prueba-error-evaluador "evaluador: campo repetido en new"
  "record P { a: int } new P { a = 1, a = 2 }" "más de una vez")
(prueba-error-evaluador "evaluador: field con campo inexistente"
  "record P { a: int } let p = new P { a = 1 } in field(p, z) end" "no tiene el campo")
(prueba-error-evaluador "evaluador: field sobre un valor que no es registro"
  "field(5, a)" "se esperaba registro")
(prueba-error-evaluador "evaluador: new de un registro no declarado"
  "new Z { a = 1 }" "no está declarado")

;; Tipos asignados por el chequeador
(prueba-tipo "tipo de un proc" "proc (x: int) x end" "(int -> int)")
(prueba-tipo "tipo de un proc sin parámetros" "proc () 1 end" "( -> int)")
(prueba-tipo "tipo de un proc con celda"
  "proc (r: ref(int), n: int) set r := n end" "(ref(int), int -> unit)")
(prueba-tipo "tipo de ref" "ref(true)" "ref(bool)")
(prueba-tipo "tipo de ref de ref" "ref(ref(1.5))" "ref(ref(float))")
(prueba-tipo "tipo de deref" "deref(ref(\"a\"))" "string")
(prueba-tipo "tipo de while" "while false do 1 end" "unit")
(prueba-tipo "tipo de un if con elif" "if true then 1 elif false then 2 else 3 end" "int")
(prueba-tipo "tipo de una comparación" "<(1, 2)" "bool")
(prueba-tipo "tipo de to-number con literal flotante" "to-number(\"3.5\")" "float")
(prueba-tipo "tipo de letrec"
  "letrec int fact (n: int) = if ==(n, 0) then 1 else *(n, apply fact (-(n, 1))) end
   in fact end" "(int -> int)")
(prueba-tipo "tipo de un atomic" "atomic 1 onfail (m) 2 end" "int")
(prueba-tipo "abort se adapta al tipo del manejador" "atomic abort(\"x\") onfail (m) 7 end" "int")
(prueba-tipo "abort se adapta a la rama contraria" "if true then abort(\"x\") else 1.5 end" "float")
(prueba-tipo "tipo de un registro"
  "record Cuenta { titular: string, saldo: ref(int) }
   new Cuenta { titular = \"Ana\", saldo = ref(1) }" "Cuenta")
(prueba-tipo "tipo de field"
  "record Cuenta { titular: string, saldo: ref(int) }
   let c = new Cuenta { titular = \"Ana\", saldo = ref(1) } in field(c, saldo) end" "ref(int)")

;; Programas mal tipados: el chequeador reporta qué esperaba y qué encontró
(prueba-mal-tipado "mal tipado: suma de int y bool"
  "+(1, true)" "se esperaba int y se encontró bool")
(prueba-mal-tipado "mal tipado: set con tipo equivocado (ejemplo 9)"
  "let bandera = ref(true) in set bandera := 1 end" "se esperaba bool y se encontró int")
(prueba-mal-tipado "mal tipado: deref de un entero"
  "deref(5)" "se esperaba ref(T) y se encontró int")
(prueba-mal-tipado "mal tipado: set sobre un entero"
  "set 1 := 2" "se esperaba ref(T) y se encontró int")
(prueba-mal-tipado "mal tipado: if con prueba entera"
  "if 1 then 2 else 3 end" "se esperaba bool y se encontró int")
(prueba-mal-tipado "mal tipado: ramas de distinto tipo"
  "if true then 1 else \"a\" end" "se esperaba int y se encontró string")
(prueba-mal-tipado "mal tipado: while con condición entera"
  "while 0 do 1 end" "se esperaba bool y se encontró int")
(prueba-mal-tipado "mal tipado: argumento equivocado"
  "apply proc (x: int) x end (true)" "se esperaba int y se encontró bool")
(prueba-mal-tipado "mal tipado: aridad de apply"
  "let f = proc (x: int) x end in apply f (1, 2) end"
  "se esperaba 1 argumento(s) y se encontró 2")
(prueba-mal-tipado "mal tipado: apply de un entero"
  "apply 5 (1)" "se esperaba un procedimiento")
(prueba-mal-tipado "mal tipado: abort con un entero"
  "atomic abort(1) onfail (m) 0 end" "se esperaba string y se encontró int")
(prueba-mal-tipado "mal tipado: cuerpo y manejador de distinto tipo"
  "atomic 1 onfail (m) \"x\" end" "se esperaba int y se encontró string")
(prueba-mal-tipado "mal tipado: el manejador recibe un string"
  "atomic 1 onfail (m) +(m, 1) end" "se esperaba int o float y se encontró string")
(prueba-mal-tipado "mal tipado: letrec devuelve otro tipo"
  "letrec int f (n: int) = true in 1 end" "se esperaba int y se encontró bool")
(prueba-mal-tipado "mal tipado: concat con un entero"
  "concat(\"a\", 1)" "se esperaba string y se encontró int")
(prueba-mal-tipado "mal tipado: resto con flotantes"
  "%(1.0, 2.0)" "se esperaba int y se encontró float")
(prueba-mal-tipado "mal tipado: igualdad entre int y bool"
  "==(1, true)" "se esperaba int y se encontró bool")
(prueba-mal-tipado "mal tipado: variable no ligada" "x" "no está ligada")
(prueba-mal-tipado "mal tipado: campo con tipo equivocado"
  "record P { a: int } new P { a = true }" "se esperaba int y se encontró bool")
(prueba-mal-tipado "mal tipado: falta un campo"
  "record P { a: int, b: int } new P { a = 1 }" "falta el campo b")
(prueba-mal-tipado "mal tipado: sobra un campo"
  "record P { a: int } new P { a = 1, b = 2 }" "no existe en el registro")
(prueba-mal-tipado "mal tipado: field de un campo inexistente"
  "record P { a: int } let p = new P { a = 1 } in field(p, z) end"
  "no declara el campo z")
(prueba-mal-tipado "mal tipado: field sobre un entero"
  "field(5, a)" "se esperaba un registro y se encontró int")
(prueba-mal-tipado "mal tipado: parámetro con registro no declarado"
  "proc (p: Q) 1 end" "el tipo Q no está declarado")
(prueba-mal-tipado "mal tipado: record sin campos"
  "record P { } 1" "al menos un campo")
(prueba-mal-tipado "mal tipado: new sin campos"
  "record P { a: int } new P { }" "no se dio ninguno")

;; Un programa mal tipado no se evalúa: print no escribe nada y no se toca el almacén.
(prueba-rechazo "mal tipado no se evalúa" "begin print(\"no debe salir\"); +(1, true) end")

;;; ==========================================================
;;; Resumen
;;; ==========================================================

(eopl:printf "~%==========================================~%")
(eopl:printf "  pasadas ~s, fallidas ~s~%" pasadas fallidas)
(eopl:printf "==========================================~%")