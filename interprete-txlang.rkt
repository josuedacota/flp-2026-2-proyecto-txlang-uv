#lang eopl
;Autores: Josue David Cocoma Tascon 2477087, Juan Diego Montaño Vergara 2477334

#|
  Interpretador de TxLang-UV.
  Proyecto final del curso Fundamentos de Interpretación y Compilación de
  Lenguajes de Programación, Universidad del Valle.

  Fachada: reúne los ocho módulos de src/ y los vuelve a exportar.

  Decisiones del léxico:
  - Un entero con signo es un solo token: "-7" es numero, pero "-(a, b)" es
    la primitiva - porque el token numero exige un dígito después del "-".
  - Las palabras reservadas son los literales de la gramática; SLLGEN les da
    prioridad sobre identificador cuando el largo del lexema es el mismo.
  - Los separated-list admiten lista vacía en la gramática; la aridad de cada
    primitiva y de cada let se valida al evaluar.
|#

(require "src/sintaxis.rkt")
(require "src/unparse.rkt")
(require "src/ambiente.rkt")
(require "src/almacen.rkt")
(require "src/valores.rkt")
(require "src/tipos.rkt")
(require "src/interprete.rkt")
(require "src/interfaz.rkt")

(provide (all-from-out "src/sintaxis.rkt")
         (all-from-out "src/unparse.rkt")
         (all-from-out "src/ambiente.rkt")
         (all-from-out "src/almacen.rkt")
         (all-from-out "src/valores.rkt")
         (all-from-out "src/tipos.rkt")
         (all-from-out "src/interprete.rkt")
         (all-from-out "src/interfaz.rkt"))
