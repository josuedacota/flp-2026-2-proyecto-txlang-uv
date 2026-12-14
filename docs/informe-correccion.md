# Informe de corrección — Proyecto final: TxLang-UV

**Curso:** Fundamentos de Interpretación y Compilación de Lenguajes
de Programación — Universidad del Valle, Sede Tuluá.

**Integrantes del grupo:**

| Nombre | Código | Correo institucional |
|--------|--------|----------------------|
| Josue David Cocoma Tascon | 2477087 | josue.cocoma@correounivalle.edu.co |
| Juan Diego Montaño Vergara | 2477334 | juan.diego.montano@correounivalle.edu.co |

---

## 1. Marco formal

### 1.1 Corrección de programas recursivos

Sea $f : A \to B$ una función y $A$ un conjunto definido
recursivamente. Sea $P_f$ un programa recursivo en Racket que
pretende calcular $f$. Decimos que $P_f$ es correcto con respecto a
su especificación si se cumple:

$$
\forall a \in A \,:\, P_f(a) = f(a)
$$

La estrategia de demostración es la **inducción estructural**
sobre $A$:

- **Caso base:** para cada valor básico $a_0 \in A$ se verifica
  $P_f(a_0) = f(a_0)$.
- **Caso inductivo:** asumiendo la **hipótesis de inducción**
  $P_f(a') = f(a')$ para las subestructuras $a'$ que forman $a$, se
  demuestra $P_f(a) = f(a)$.

### 1.2 Corrección de programas iterativos

Para un programa iterativo se formalizan:

- Un estado $s$ con componentes relevantes.
- Un estado inicial $s_0$.
- Un estado final reconocido por un predicado $\text{es-final?}(s)$.
- Una **invariante** $\text{Inv}(s)$ que se mantiene entre pasos.
- Una transformación $\text{transformar}(s)$.

La corrección se argumenta demostrando:

1. $\text{Inv}(s_0)$ se cumple al inicio.
2. $\text{Inv}(s) \,\land\, \lnot\text{es-final?}(s)\Rightarrow
   \text{Inv}(\text{transformar}(s))$.
3. $\text{Inv}(s) \,\land\, \text{es-final?}(s)\Rightarrow
   \text{respuesta}(s) = f(\text{entrada})$.
4. El proceso termina (argumentar una función de cota estrictamente
   decreciente sobre $\mathbb{N}$).

---

## 2. Funciones analizadas

Notación: el almacén es $\sigma$, con $|\sigma|$ celdas ocupadas. El registro de una transacción es un par $(n, R)$: $n$ es $|\sigma|$ al entrar y $R$ una lista de pares (celda, valor anterior).

### 2.1 Corrección de `nueva-celda!`, `leer-celda` y `escribir-celda!`

**Especificación.**

- `nueva-celda!`: devuelve $\ell = |\sigma|$ y deja $\sigma' = \sigma[\ell \mapsto v]$, $|\sigma'| = |\sigma| + 1$.
- `leer-celda`: si $\ell < |\sigma|$ devuelve $\sigma(\ell)$; si no, error.
- `escribir-celda!`: si $\ell < |\sigma|$ deja $\sigma'(\ell) = v$ y $\sigma'(\ell') = \sigma(\ell')$ para $\ell' \neq \ell$. Si hay una transacción abierta $(n, R)$, $\ell < n$ y $\ell \notin R$, agrega $(\ell, \sigma(\ell))$ a $R$.

**Código.**

```racket
(define nueva-celda!
  (lambda (v)
    (begin
      (if (= almacen-tamano (vector-length almacen-celdas))
          (crecer-almacen!)
          #f)
      (vector-set! almacen-celdas almacen-tamano v)
      (set! almacen-tamano (+ almacen-tamano 1))
      (- almacen-tamano 1))))

(define leer-celda
  (lambda (i)
    (begin
      (verificar-celda 'deref i)
      (vector-ref almacen-celdas i))))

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
```

**Demostración.** Por casos.

- `nueva-celda!`: si el vector está lleno, `crecer-almacen!` copia las posiciones $0 \ldots |\sigma|-1$ a uno del doble de tamaño, sin cambiar su contenido. Luego escribe $v$ en la posición $|\sigma|$ y aumenta el contador.
- `leer-celda`: `verificar-celda` levanta el error exactamente cuando $\ell \geq |\sigma|$; en otro caso lee la posición $\ell$.
- `escribir-celda!`: la anotación se hace **antes** de `vector-set!`, así que el valor guardado es el previo a la escritura. `anotar` no cambia $R$ si $\ell$ ya estaba (se conserva el valor de la primera escritura) ni si $\ell \geq n$ (celda creada dentro). Después solo cambia la posición $\ell$.

**Terminación.** `copiar-vector!` recorre $i$ de $0$ a $|\sigma|$; la medida $|\sigma| - i$ decrece. Las demás no son recursivas (`assv` recorre una lista finita).

---

### 2.2 Corrección de `confirmar-transaccion!`

**Especificación.** No modifica $\sigma$. Descarta la transacción más interna; si hay una padre $(n_p, R_p)$, esta recibe las anotaciones de la hija $(n_h, R_h)$ para celdas $\ell < n_p$ que no tenía.

**Código.**

```racket
(define confirmar-transaccion!
  (lambda ()
    (let ((hija (car transacciones))
          (resto (cdr transacciones)))
      (set! transacciones
            (if (null? resto)
                '()
                (cons (heredar (car resto) hija) (cdr resto)))))))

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
```

**Demostración.** Inducción sobre la longitud de la lista `pendientes`.

- **Caso base** (vacía): devuelve el padre sin cambios.
- **Caso inductivo:** `anotar` agrega el primer par solo si $\ell < n_p$ y $\ell \notin R_p$. Si $\ell \in R_p$, el padre ya guarda un valor más antiguo, que es el correcto. Si $\ell \notin R_p$, el padre no escribió $\ell$ antes, así que el valor que vio la hija al entrar es el mismo que había al entrar el padre. Por hipótesis de inducción el resto se hereda bien.

**Terminación.** La lista `pendientes` se acorta en cada paso.

---

### 2.3 Corrección de `revertir-transaccion!`

**Especificación.** Con $(n, R)$ la transacción más interna: deja $\sigma'(\ell) = v$ para cada $(\ell, v) \in R$, $|\sigma'| = n$, y saca la transacción de la pila.

**Código.**

```racket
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
```

**Demostración.** $R$ se construye agregando al frente, así que `for-each` lo recorre de la primera escritura más reciente a la más antigua. Cada celda aparece una sola vez, por lo que ninguna restauración pisa otra. Luego el contador vuelve a $n$ y las celdas $\geq n$ dejan de existir.

**Terminación.** $R$ es finita.

---

### 2.4 Corrección de `evaluar-atomic` y `abort-exp`

**Especificación.** Si el cuerpo termina con valor $v$, el bloque vale $v$ y las escrituras quedan. Si ejecuta `abort(E)` con mensaje $s$, se revierte y el bloque vale el manejador evaluado en $\rho[m \mapsto s]$.

**Código.**

```racket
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
```

**Demostración.** Por casos sobre cómo termina el cuerpo.

- **Termina bien:** la continuación recibe `(list #t v)`; se confirma y se devuelve $v$.
- **Aborta:** `abort-exp` invoca `salida-actual`, la continuación del bloque más interno, con `(list #f s)`, lo que abandona el resto del cuerpo; se revierte y se evalúa el manejador.
- **Abort en el manejador:** antes de evaluarlo, `salida-actual` vuelve a ser la del padre (y la transacción hija ya no está en la pila), así que lo atrapa el padre.
- **Fuera de todo bloque:** `salida-actual` es `#f` y `abort-exp` levanta `eopl:error`.

**Terminación.** El bloque termina si terminan el cuerpo y el manejador; `while` y `letrec` permiten programas que no terminan.

---

### 2.5 Corrección de la especificación léxica y de `scan&parse`

**Especificación.** `scan&parse` convierte un texto en un árbol de sintaxis abstracta $a \in \text{programa}$ o reporta un error de análisis. El escáner parte el texto en tokens con la regla de la coincidencia más larga y descarta espacios y comentarios.

**Código.**

```racket
(define especificacion-lexica
  '((espacio (whitespace) skip)
    (comentario-linea ("//" (arbno (not #\newline))) skip)
    (comentario-bloque ("#|" (arbno (not #\|)) "|#") skip)
    (identificador (letter (arbno (or letter digit "-" "_" "?"))) symbol)
    (numero (digit (arbno digit)) number)
    (numero ("-" digit (arbno digit)) number)
    (flotante (digit (arbno digit) "." digit (arbno digit)) number)
    (flotante ("-" digit (arbno digit) "." digit (arbno digit)) number)
    (cadena ("\"" (arbno (not #\")) "\"") string)
    (caracter ("'" (not #\') "'") string)))
```

```racket
(define cadena->string
  (lambda (lexema)
    (substring lexema 1 (- (string-length lexema) 1))))
```

```racket
(define caracter->char
  (lambda (lexema)
    (string-ref lexema 1)))
```

**Demostración.** Por casos sobre el primer carácter que no se descarta.

- **Espacio o comentario.** Las reglas `espacio`, `comentario-linea` y `comentario-bloque` terminan en `skip` y no producen token. El comentario de línea consume hasta el salto de línea. El de bloque consume `#|`, una secuencia de caracteres distintos de `|` y la pareja `|#`. Por eso `#| a | b |#` no se reconoce: el `|` interior rompe la secuencia y el escáner falla (prueba `parser: | dentro de un comentario de bloque`).
- **Guion.** `-7` coincide con `numero` en dos caracteres y con el literal `-` en uno; gana el más largo, así que es un literal. En `-(5, -3)` el `-` va seguido de `(`, que no es dígito, y solo coincide el literal de la primitiva.
- **Dígito.** `3.14` coincide con `numero` en un carácter (`3`) y con `flotante` en cuatro; gana `flotante`. `42` solo coincide con `numero`.
- **Letra.** El lexema `let` coincide con `identificador` y con la palabra reservada en la misma longitud, y gana la palabra reservada. `letx` coincide con `identificador` en cuatro caracteres y con `let` en tres, así que es un identificador (prueba `parser: palabra reservada como identificador`).
- **Comilla doble o simple.** La regla de `cadena` consume hasta la siguiente `"`; la de `caracter` exige exactamente un carácter entre comillas simples.

Después del escáner, el analizador descendente de SLLGEN elige la producción mirando un solo símbolo. Esa elección es única porque la gramática se escribió con `field(e, campo)` y con `new` al frente, como explica el informe de AST.

**Representación interna de las cadenas.** Una cadena del programa es el lexema completo, con las comillas, guardado como cadena de Racket dentro de `cadena-exp`. `cadena->string` quita la primera y la última posición al evaluar, y `unparse` escribe el lexema tal cual, por lo que el texto vuelve a parsear. En tiempo de ejecución una cadena es `string-val` con un `string` de Racket sin comillas. El lenguaje no tiene secuencias de escape: una cadena no puede contener `"`, pero sí saltos de línea. `length` cuenta caracteres Unicode, no bytes. Un carácter es un `caracter-exp` con el lexema `'a'`, y `caracter->char` toma la posición 1.

**Terminación.** Cada token consume al menos un carácter o el escáner falla; el texto es finito.

---

### 2.6 Corrección de `unparse`

**Especificación.** Para todo árbol $a$ producido por el analizador, $\text{scan\&parse}(\text{unparse}(a)) = a$. Como consecuencia, $\text{unparse}$ es idempotente sobre el texto: $\text{unparse}(\text{scan\&parse}(\text{unparse}(a))) = \text{unparse}(a)$, que es lo que comprueban las pruebas `ida-y-vuelta`.

**Código.**

```racket
(define unir
  (lambda (textos sep)
    (cond ((null? textos) "")
          ((null? (cdr textos)) (car textos))
          (else (string-append (car textos) sep (unir (cdr textos) sep))))))
```

```racket
(define unparse
  (lambda (pgm)
    (cases programa pgm
      (un-programa (decls cuerpo)
        (unir (append (map unparse-decl decls) (list (unparse-expresion cuerpo)))
              "\n")))))
```

```racket
(define unparse-anotados
  (lambda (ids tipos)
    (unir (map (lambda (id t) (string-append (symbol->string id) ": " (unparse-tipo t)))
               ids tipos)
          ", ")))
```

```racket
(if-exp (prueba entonces pruebas-elif ramas-elif sino)
  (string-append
   "if " (unparse-expresion prueba) " then " (unparse-expresion entonces)
   (apply string-append
          (map (lambda (p r)
                 (string-append " elif " (unparse-expresion p)
                                " then " (unparse-expresion r)))
               pruebas-elif ramas-elif))
   " else " (unparse-expresion sino) " end"))
```

**Demostración.** Inducción estructural sobre $a$.

- **Casos base.** `lit-exp` escribe `number->string n`, que es un `numero` (con `-` si es negativo). `flotante-exp` escribe la representación del flotante, por ejemplo `3.14` o `1.0`, que es un `flotante`. `cadena-exp` y `caracter-exp` guardan el lexema y lo escriben sin cambios. `var-exp`, `true-exp`, `false-exp` y `unit-exp` escriben su palabra. Cada texto se reconoce como el mismo token.
- **Casos inductivos.** Cada constructor escribe exactamente la secuencia de símbolos de su producción, con el `unparse` de cada hijo en su lugar y los separadores (`,`, `;`, `elif`, `:=`) que la gramática exige. Por hipótesis de inducción cada hijo se parsea de vuelta a sí mismo, y como la producción elegida por el analizador queda determinada por su primer símbolo, se reconstruye el mismo constructor con los mismos hijos. En `if-exp`, el `map` sobre `pruebas-elif` y `ramas-elif` escribe un `elif ... then ...` por cada par, en orden. En `proc-exp`, `letrec-exp` y `registro-decl`, `unparse-anotados` escribe `id: tipo` para cada par.
- **Tipos.** `unparse-tipo` escribe `ref(T)` y `(T1, T2 -> T)` con la misma estructura recursiva que `tipo`.

Los comentarios y los espacios no están en el árbol, así que no vuelven; el árbol sí.

**Límite.** Un flotante muy grande o muy pequeño que Racket escribe con exponente (por ejemplo `1e21`) no es un `flotante` de la especificación léxica. Los literales que escribe un programa de TxLang-UV nunca tienen exponente, por lo que los árboles que produce el analizador no llegan a ese caso.

**Terminación.** La recursión es sobre subárboles estrictos de un árbol finito.

---

### 2.7 Corrección de las primitivas numéricas

**Especificación.** Para $a, b$ valores y $\oplus \in \{+, -, *, /, \%\}$:

| $a$ | $b$ | Resultado |
|---|---|---|
| entero $x$ | entero $y$ | $+,-,*$ exactos; $x / y = \text{quotient}(x, y)$ (trunca hacia cero); $x \% y = \text{remainder}(x, y)$ (con el signo de $x$); error si $y = 0$ |
| flotante $x$ | flotante $y$ | $+,-,*$ y $/$ reales; error si $y = 0$; $\%$ es error |
| cualquier otro par | | error con los dos tipos encontrados |

**Código.**

```racket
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
```

```racket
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
```

```racket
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
```

```racket
(define aplicar-aritmetica
  (lambda (p args)
    (let* ((xy (par-numerico p args))
           (x (car xy))
           (y (cadr xy)))
      (cases valor (car args)
        (int-val (n) (int-val (op-entera p x y)))
        (float-val (n) (float-val (op-flotante p x y)))
        (else (error-tipos p (car args) (cadr args)))))))
```

**Demostración.** Por casos sobre los constructores de $a$ y $b$.

- `par-numerico` verifica primero que haya exactamente dos argumentos. Si $a$ es `int-val` y $b$ es `int-val` devuelve los dos enteros; si ambos son `float-val` devuelve los dos flotantes; en cualquier otra combinación (entero con flotante, o algún valor que no es número) llama a `error-tipos`.
- `aplicar-aritmetica` despacha según el tipo de $a$. Con enteros llama a `op-entera`: `+`, `-` y `*` son las de Racket; en `/` y `%` el divisor se compara con cero antes de dividir. Con flotantes llama a `op-flotante`: la división también compara con cero, y `%` siempre es error.
- Casos límite: `/(7, 2)` $= 3$; `/(-7, 2)` $= -3$; `%(-7, 2)` $= -1$; `/(1, 0)`, `%(1, 0)` y `/(1.0, 0.0)` son errores; `+(1, 2.5)` y `%(5.0, 2.0)` son errores. Todos están en la batería de pruebas.

**Terminación.** No hay recursión; cada función hace un número fijo de pasos.

---

### 2.8 Corrección de las primitivas relacionales y booleanas

**Especificación.** `>`, `<`, `>=` y `<=` reciben dos números del mismo tipo y devuelven `bool`. `==` y `!=` reciben dos valores del mismo tipo entre int, float, string, char, bool, unit y ref; dos referencias son iguales si apuntan a la misma celda. `and`, `or` y `not` exigen booleanos. No hay cortocircuito: los argumentos se evalúan todos antes de llamar a la primitiva.

**Código.**

```racket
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
```

```racket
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
```

**Demostración.** `aplicar-orden` reutiliza `par-numerico`, de modo que hereda su análisis de casos: el orden de cadenas, o de un entero con un flotante, es un error. En `valores-iguales?` hay un caso por constructor de $a$; en cada uno, si $b$ tiene el mismo constructor se comparan los contenidos con la igualdad que le corresponde (`=`, `string=?`, `char=?`, `eq?`), y si no se llama a `error-cmp`. Los procedimientos y los registros caen en la rama `else` y son error. `==(1, 1.0)` es un error de tipos, no `false`. `and`, `or` y `not` extraen cada argumento con `valor->bool`, que falla si no es booleano; por eso `not(1)` es error.

**Terminación.** Sin recursión.

---

### 2.9 Corrección de las primitivas de cadenas, conversión y `print`

**Especificación.**

- `concat(s1, s2)` devuelve la concatenación y exige dos cadenas. `length(s)` devuelve el número de caracteres.
- `to-string(v)` devuelve el texto de $v$ tal como lo escribe `print`: cadenas y caracteres sin comillas, booleanos como `true` y `false`, `unit` como `unit`.
- `to-number(s)` devuelve un `int-val` si el texto es un entero y un `float-val` si es un número con punto; es error en otro caso.
- `print(v)` escribe `valor->texto` de $v$ con un salto de línea y devuelve `unit`.

**Código.**

```racket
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
```

```racket
(print-prim ()
  (begin (verificar-aridad p args 1)
         (eopl:printf "~a~%" (valor->texto (car args)))
         (unit-val)))
```

**Demostración.** `texto->numero` solo deja pasar textos no vacíos formados por dígitos, `-` y `.`; el resto es error antes de llamar a `string->number`. Después hay tres casos según el resultado de `string->number`:

- `#f`, como en `"1-2"`, `"."`, `"-"` o `"1.2.3"`: error.
- Un entero exacto, como en `"42"` o `"-7"`: `int-val`.
- Un real inexacto, como en `"3.5"`: `float-val`.

`print` llama a `valor->texto` y escribe con `eopl:printf`; el valor de la expresión es `(unit-val)`. Que `print` escriba y no pase por el almacén es la razón por la que su salida no se revierte dentro de un bloque `atomic` (sección 3.1).

**Terminación.** `texto->numero` recorre los caracteres del texto una vez; las demás no son recursivas.

---

### 2.10 Corrección de condicionales y ciclo

**Especificación.** `if` evalúa las pruebas en orden: la rama de la primera prueba verdadera es el valor, o la rama `else` si ninguna lo es. Una prueba que no evalúa a booleano es un error de `eopl:error`, no del condicional de Racket. `while c do b end` evalúa $c$; si es verdadera evalúa $b$ y repite; si es falsa devuelve `unit`.

**Código.**

```racket
(define evaluar-prueba
  (lambda (contexto exp amb)
    (let ((v (value-of exp amb)))
      (cases valor v
        (bool-val (b) b)
        (else (eopl:error contexto "la prueba debe ser bool y se encontró ~a"
                          (tipo-valor v)))))))
```

```racket
(define evaluar-condicional
  (lambda (pruebas ramas sino amb)
    (cond ((null? pruebas) (value-of sino amb))
          ((evaluar-prueba 'if (car pruebas) amb) (value-of (car ramas) amb))
          (else (evaluar-condicional (cdr pruebas) (cdr ramas) sino amb)))))
```

```racket
(define evaluar-ciclo
  (lambda (prueba cuerpo amb)
    (if (evaluar-prueba 'while prueba amb)
        (begin (value-of cuerpo amb)
               (evaluar-ciclo prueba cuerpo amb))
        (unit-val))))
```

**Demostración.**

- `evaluar-prueba` evalúa la expresión y analiza el valor: `bool-val b` devuelve $b$ y cualquier otro valor llama a `eopl:error` con el tipo encontrado.
- `evaluar-condicional`, por inducción sobre la longitud de `pruebas`. **Base:** con la lista vacía evalúa `sino`. **Paso:** evalúa la primera prueba; si es `#t` devuelve la primera rama; si es `#f` es el mismo problema con las listas sin su primer elemento, que cumple la hipótesis. Solo se evalúan las pruebas necesarias y solo una rama.
- `evaluar-ciclo` cumple la ecuación $\text{while}(c, b) = \text{if } c \text{ then } (b;\ \text{while}(c, b)) \text{ else unit}$, que se lee directamente del código. Cada vuelta evalúa $c$ en el almacén que dejó la vuelta anterior.

```mermaid
flowchart TD
  A["evaluar-prueba: valor de la condición"] --> B{"es bool-val?"}
  B -->|no| X["eopl:error"]
  B -->|"sí, true"| C["evaluar el cuerpo"]
  C --> A
  B -->|"sí, false"| D["devolver unit"]
```

**Terminación.** `evaluar-condicional` termina porque `pruebas` se acorta en cada llamada. `evaluar-ciclo` termina si existe una medida natural que decrece en cada vuelta. En `while >(deref(i), 0) do set i := -(deref(i), 1) end` esa medida es el contenido de la celda `i`, que es un natural al empezar y baja de a uno hasta cero. Con una condición que siempre es verdadera el ciclo no termina, y eso es inherente al lenguaje.

---

### 2.11 Corrección de los ambientes y de `let`

**Especificación.** El ambiente es un TAD con `ambiente-vacio`, `extender-ambiente`, `extender-ambiente-rec` y `buscar-ambiente`. $\text{buscar}(\rho[x_1 \mapsto v_1, \dots], x_i) = v_i$ si $x_i$ está en el marco más cercano; si no, busca en el padre; en el ambiente vacío es un error. `let` evalúa todas las expresiones en el ambiente exterior $\rho$ y el cuerpo en $\rho[x_i \mapsto v_i]$.

**Código.**

```racket
(define extender-ambiente
  (lambda (ids vals amb)
    (if (= (length ids) (length vals))
        (amb-extendido ids vals amb)
        (eopl:error 'extender-ambiente
                    "se esperaban ~s valores y llegaron ~s" (length ids) (length vals)))))
```

```racket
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
```

```racket
(let-exp (ids exps cuerpo)
  (begin
    (verificar-no-vacio 'let ids)
    (value-of cuerpo (extender-ambiente ids (evaluar-lista exps amb) amb))))
```

**Demostración.** `buscar-ambiente` por inducción sobre la estructura del ambiente. **Base** (`amb-vacio`): error. **Paso** (`amb-extendido`): si `posicion` encuentra el identificador devuelve el valor de esa posición, que es la del marco más cercano; si no, la hipótesis de inducción da el resultado de buscar en el padre. Si un identificador aparece repetido en un marco gana la primera posición. Para `let`, `evaluar-lista exps amb` usa `amb`, el ambiente exterior, para todas las expresiones; solo después se construye el marco con `extender-ambiente`. Por eso `let a = 1 in let a = 2, b = a in b end end` vale 1.

**Terminación.** La cadena de ambientes es finita y `buscar-ambiente` avanza al padre en cada llamada.

**Comparación con EOPL.** La representación es la del libro: un tipo de datos con las variantes vacío, extendido y extendido recursivo. Se diferencia en dos cosas. Cada marco tiene varias ligaduras (listas de identificadores y de valores) porque `let` y `proc` ligan varios a la vez; y el ambiente liga identificadores directamente a valores. Eso corresponde al lenguaje EXPLICIT-REFS de la sección 4.2.1 de EOPL, en el que una referencia es un valor más. En IMPLICIT-REFS (4.2.2) el ambiente liga identificadores a referencias, y cada variable es una celda. TxLang-UV no lo hace: el identificador nunca se reasigna y la mutación pasa por `ref`, `deref` y `set`.

---

### 2.12 Corrección de procedimientos, clausuras y `letrec`

**Especificación.** `proc` produce una clausura con sus parámetros, su cuerpo y el ambiente de definición $\rho_d$. `apply` evalúa el operador a una clausura y los argumentos a valores, y evalúa el cuerpo en $\rho_d[x_i \mapsto v_i]$, no en el ambiente del que llama (alcance léxico). `letrec` permite que las funciones de una misma declaración se llamen entre sí.

**Código.**

```racket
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
```

```racket
(letrec-exp (tipos-ret nombres idss tiposs cuerpos cuerpo)
  (begin
    (verificar-no-vacio 'letrec nombres)
    (value-of cuerpo (extender-ambiente-rec nombres idss cuerpos amb))))
```

```racket
(amb-extendido-rec (nombres params cuerpos padre)
  (let ((i (posicion id nombres)))
    (if i
        (proc-val (list-ref params i) (list-ref cuerpos i) amb)
        (buscar-ambiente padre id))))
```

**Demostración.**

- **Alcance léxico.** `proc-exp` construye `(proc-val ids cuerpo amb)` con el `amb` vigente al definir. `aplicar-procedimiento` evalúa el cuerpo en `(extender-ambiente ids args amb-def)`. El ambiente de quien llama no interviene. En la prueba `alcance léxico`, `f` suma el `x` de su definición (1) aunque se llame donde `x` vale 100, y el resultado es 2.
- **Aridad.** Si la cantidad de argumentos no coincide con la de parámetros, o si el operador no es una clausura, se reporta error con `eopl:error`.
- **`letrec`.** El marco recursivo no guarda clausuras, sino los parámetros y cuerpos de cada función. Al buscar un nombre del marco `R`, `buscar-ambiente` arma `(proc-val params cuerpo R)`: la clausura tiene como ambiente al propio marco `R`. Dentro del cuerpo, el nombre de cualquier función del marco se resuelve de nuevo en `R`. Por eso hay recursión simple (la función se encuentra a sí misma) y mutua (`par` encuentra a `impar` y al revés) sin mutar nada.

```mermaid
graph LR
  P1["proc-val par: ids n, cuerpo-par"] -->|amb| R["amb-extendido-rec: par, impar"]
  P2["proc-val impar: ids n, cuerpo-impar"] -->|amb| R
  R --> V["amb-vacio"]
  B1["buscar-ambiente R par"] -.->|construye| P1
  B2["buscar-ambiente R impar"] -.->|construye| P2
```

**Terminación.** Armar una clausura y extender un ambiente no son recursivos. La aplicación termina si termina el cuerpo; un `letrec` sin caso base no termina, por ejemplo `letrec int f (n: int) = apply f (n) in apply f (1) end`.

**Comparación con EOPL.** Es la técnica de `extend-env-rec` de la sección 3.4 de EOPL: la clausura se arma en la búsqueda con el mismo ambiente recursivo, sin vectores ni asignación. La diferencia es que el marco admite varias funciones, lo que da la recursión mutua del enunciado.

---

### 2.13 Corrección de `ref`, `deref` y `set`: el modelo de memoria

**Especificación.** El ambiente $\rho$ liga identificadores a valores. El almacén $\sigma$ liga ubicaciones a valores. Una referencia es un valor `ref-val` que lleva una ubicación. $\text{ref}(e)$ reserva una celda nueva con el valor de $e$ y devuelve su referencia. $\text{deref}(e)$ lee la celda a la que apunta el valor de $e$. $\text{set}\ e_1 := e_2$ escribe el valor de $e_2$ en esa celda y devuelve `unit`. Si $e$ no evalúa a una referencia es un error.

**Código.**

```racket
(ref-exp (e)
  (ref-val (nueva-celda! (value-of e amb))))
```

```racket
(deref-exp (e)
  (leer-celda (valor->ref (value-of e amb))))
```

```racket
(set-exp (e1 e2)
  (let* ((r (valor->ref (value-of e1 amb)))
         (v (value-of e2 amb)))
    (begin (escribir-celda! r v)
           (unit-val))))
```

```racket
(define valor->ref
  (lambda (v)
    (cases valor v
      (ref-val (i) i)
      (else (valor-error "ref" v)))))
```

**Demostración.** Por casos.

- `ref`: `nueva-celda!` guarda el valor en la posición $|\sigma|$ y devuelve ese índice (sección 2.1). El resultado `ref-val i` apunta a una celda recién creada que ninguna otra referencia comparte.
- `deref` y `set`: `valor->ref` extrae el índice de un `ref-val` y llama a `valor-error` con cualquier otro valor, de modo que `deref(5)` y `set 1 := 2` son errores. Luego `leer-celda` y `escribir-celda!` verifican que el índice exista.
- Alias: `let b = a in ...` copia el `ref-val`, no la celda. `a` y `b` apuntan a la misma celda, y una escritura por `b` se ve por `a` (prueba `alias de una celda`).
- En `set`, la referencia se evalúa antes que el valor, de izquierda a derecha.

**Terminación.** Sin recursión en las tres cláusulas.

**Qué cambia respecto de EOPL.** En EXPLICIT-REFS y en TxLang-UV la referencia es un valor y se manipula con operaciones explícitas. En IMPLICIT-REFS toda variable es una celda y `set x = e` cambia el contenido de la celda a la que el ambiente liga `x`. La comparación de los dos modelos para el paso de parámetros está en la sección 3.2.

---

### 2.14 Corrección de los registros

**Especificación.** `record R { c1: T1, ..., cn: Tn }` declara $R$ con $n \geq 1$ campos distintos. `new R { ... }` construye un valor de $R$ si se dan exactamente los campos $c_1, \dots, c_n$, cada uno una vez y en cualquier orden. `field(e, c)` devuelve el valor del campo $c$ de $e$; es un error si $e$ no es un registro o no tiene ese campo. Los registros son inmutables; lo que se muta son las celdas que guardan sus campos.

**Código.**

```racket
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
```

```racket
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
```

```racket
(define ordenar-valores
  (lambda (declarados dados vals)
    (map (lambda (c) (list-ref vals (posicion c dados))) declarados)))
```

```racket
(new-exp (nombre campos exps)
  (let ((declarados (campos-del-registro nombre)))
    (begin
      (verificar-campos nombre declarados campos)
      (record-val nombre declarados
                  (ordenar-valores declarados campos (evaluar-lista exps amb))))))
```

```racket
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
```

**Demostración.** Por casos.

- **Declaración.** `registrar-registro!` rechaza un nombre ya declarado y una lista de campos vacía; si no, guarda el par (nombre . campos) en el orden de la declaración.
- **Construcción.** `campos-del-registro` falla si $R$ no está declarado. `verificar-campos` calcula tres cosas sobre las listas $D$ (declarados) y $G$ (dados): el primer elemento repetido de $G$, el primero de $G$ que no está en $D$ y el primero de $D$ que no está en $G$. Si alguno existe es un error con un mensaje que nombra el campo. Si ninguno existe, $G$ no tiene repetidos y los dos conjuntos coinciden. Entonces `ordenar-valores` produce, para cada $c \in D$ en el orden declarado, el valor que ocupa en $G$ la posición de $c$; esa posición existe. El registro queda guardado en el orden de la declaración, así que el orden en que se escribieron los campos no se puede observar.
- **Acceso.** `record-campo` recorre campos y valores a la vez y devuelve el valor del primero que coincide; si llega al final, el mensaje dice que el registro no tiene el campo; si el valor no es un registro, `valor-error`.
- Las expresiones de los campos se evalúan de izquierda a derecha, en el orden en que se escribieron.

El chequeador de tipos (sección 2.15) rechaza antes de ejecutar los mismos casos de campos faltantes, sobrantes, repetidos o inexistentes. Las pruebas `evaluador: ...` ejercitan estas verificaciones del evaluador por separado, sin pasar por el chequeador.

**Terminación.** Todas las funciones recorren listas finitas.

---

### 2.15 Corrección del chequeador de tipos

**Marco formal.** Sea $\Gamma$ un ambiente de tipos (identificador $\to$ tipo) y $\Delta$ la tabla de registros (nombre $\to$ campos con sus tipos). El juicio $\Gamma \vdash e : T$ se lee "en $\Gamma$ la expresión $e$ tiene tipo $T$". El tipo $\bot$ es el de `abort`. La relación $T \sim T'$ (compatibles) vale si $T = T'$, o si alguno es $\bot$, o si son estructuralmente iguales salvo posiciones $\bot$. $T \sqcup T'$ es el tipo común de dos tipos compatibles, con $\bot \sqcup T = T$.

**Reglas.** Estas son las que implementa `tipo-de`.

$$\dfrac{}{\Gamma \vdash n : \mathtt{int}} \quad \dfrac{}{\Gamma \vdash f : \mathtt{float}} \quad \dfrac{}{\Gamma \vdash s : \mathtt{string}} \quad \dfrac{}{\Gamma \vdash c : \mathtt{char}} \quad \dfrac{}{\Gamma \vdash \mathtt{true},\mathtt{false} : \mathtt{bool}} \quad \dfrac{}{\Gamma \vdash \mathtt{unit} : \mathtt{unit}}$$

$$\dfrac{\Gamma(x) = T}{\Gamma \vdash x : T} \qquad \dfrac{n \ge 1 \quad \Gamma \vdash e_i : T_i \quad \Gamma[x_i \mapsto T_i] \vdash b : T}{\Gamma \vdash \mathtt{let}\ x_i = e_i\ \mathtt{in}\ b : T}$$

$$\dfrac{\Gamma \vdash e : T}{\Gamma \vdash \mathtt{ref}(e) : \mathtt{ref}(T)} \qquad \dfrac{\Gamma \vdash e : \mathtt{ref}(T)}{\Gamma \vdash \mathtt{deref}(e) : T} \qquad \dfrac{\Gamma \vdash e_1 : \mathtt{ref}(T) \quad \Gamma \vdash e_2 : T' \quad T \sim T'}{\Gamma \vdash \mathtt{set}\ e_1 := e_2 : \mathtt{unit}}$$

$$\dfrac{\Gamma \vdash e_1 : T_1 \ \cdots\ \Gamma \vdash e_n : T_n}{\Gamma \vdash \mathtt{begin}\ e_1; \dots; e_n\ \mathtt{end} : T_n} \qquad \dfrac{\Gamma \vdash c : \mathtt{bool} \quad \Gamma \vdash b : T'}{\Gamma \vdash \mathtt{while}\ c\ \mathtt{do}\ b\ \mathtt{end} : \mathtt{unit}}$$

$$\dfrac{\Gamma \vdash c_i : \mathtt{bool} \quad \Gamma \vdash r_i : T_i \quad \Gamma \vdash s : T_s \quad T = T_1 \sqcup \dots \sqcup T_k \sqcup T_s}{\Gamma \vdash \mathtt{if}\ c_1\ \mathtt{then}\ r_1\ \mathtt{elif} \dots \mathtt{else}\ s\ \mathtt{end} : T}$$

$$\dfrac{\Gamma \vdash e_1 : T \quad \Gamma \vdash e_2 : T \quad T \in \{\mathtt{int}, \mathtt{float}\}}{\Gamma \vdash \oplus(e_1, e_2) : T}\ (\oplus \in \{+,-,*,/\}) \qquad \dfrac{\Gamma \vdash e_1 : \mathtt{int} \quad \Gamma \vdash e_2 : \mathtt{int}}{\Gamma \vdash \%(e_1, e_2) : \mathtt{int}}$$

$$\dfrac{\Gamma \vdash e_1 : T \quad \Gamma \vdash e_2 : T \quad T \in \{\mathtt{int}, \mathtt{float}\}}{\Gamma \vdash \prec(e_1, e_2) : \mathtt{bool}}\ (\prec \in \{>,<,\ge,\le\}) \qquad \dfrac{\Gamma \vdash e_1 : T \quad \Gamma \vdash e_2 : T \quad T \text{ comparable}}{\Gamma \vdash {=}{=}(e_1, e_2) : \mathtt{bool}}$$

$$\dfrac{\Gamma \vdash e_1 : \mathtt{bool} \quad \Gamma \vdash e_2 : \mathtt{bool}}{\Gamma \vdash \mathtt{and}(e_1, e_2) : \mathtt{bool}} \qquad \dfrac{\Gamma \vdash e : \mathtt{bool}}{\Gamma \vdash \mathtt{not}(e) : \mathtt{bool}} \qquad \dfrac{\Gamma \vdash e_1 : \mathtt{string} \quad \Gamma \vdash e_2 : \mathtt{string}}{\Gamma \vdash \mathtt{concat}(e_1, e_2) : \mathtt{string}}$$

$$\dfrac{\Gamma \vdash e : \mathtt{string}}{\Gamma \vdash \mathtt{length}(e) : \mathtt{int}} \qquad \dfrac{\Gamma \vdash e : T}{\Gamma \vdash \mathtt{to\text{-}string}(e) : \mathtt{string}} \qquad \dfrac{\Gamma \vdash e : T}{\Gamma \vdash \mathtt{print}(e) : \mathtt{unit}}$$

$$\dfrac{\Gamma[x_i \mapsto T_i] \vdash b : T}{\Gamma \vdash \mathtt{proc}(x_i : T_i)\ b\ \mathtt{end} : (T_1, \dots, T_n \to T)} \qquad \dfrac{\Gamma \vdash f : (T_1, \dots, T_n \to T) \quad \Gamma \vdash a_i : T_i' \quad T_i \sim T_i'}{\Gamma \vdash \mathtt{apply}\ f\ (a_1, \dots, a_n) : T}$$

$$\dfrac{\Gamma' = \Gamma[f_j \mapsto (T_{j1}, \dots \to R_j)] \quad \Gamma'[x_{jk} \mapsto T_{jk}] \vdash b_j : R_j' \quad R_j \sim R_j' \quad \Gamma' \vdash b : T}{\Gamma \vdash \mathtt{letrec}\ R_j\ f_j(x_{jk} : T_{jk}) = b_j\ \mathtt{in}\ b\ \mathtt{end} : T}$$

$$\dfrac{\Gamma \vdash b : T_1 \quad \Gamma[m \mapsto \mathtt{string}] \vdash h : T_2 \quad T = T_1 \sqcup T_2}{\Gamma \vdash \mathtt{atomic}\ b\ \mathtt{onfail}\ (m)\ h\ \mathtt{end} : T} \qquad \dfrac{\Gamma \vdash e : \mathtt{string}}{\Gamma \vdash \mathtt{abort}(e) : \bot}$$

$$\dfrac{\Delta(R) = \{c_1 : T_1, \dots, c_n : T_n\} \quad \{g_i\} = \{c_i\},\ g_i \text{ distintos} \quad \Gamma \vdash e_i : T_i' \quad T_i \sim T_i'}{\Gamma \vdash \mathtt{new}\ R\ \{g_i = e_i\} : R} \qquad \dfrac{\Gamma \vdash e : R \quad \Delta(R)(c) = T}{\Gamma \vdash \mathtt{field}(e, c) : T}$$

`to-number(e)` exige $e : \mathtt{string}$ y tiene tipo `int`; si $e$ es un literal de cadena con punto, tiene tipo `float`.

**Código.**

```racket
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
```

```racket
(define exigir
  (lambda (contexto esperado encontrado)
    (if (unificar esperado encontrado)
        #t
        (error-esperado contexto (tipo->texto esperado) encontrado))))
```

```racket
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
```

```racket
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
```

```racket
(atomic-exp (cuerpo id manejador)
  (let* ((tc (tipo-de cuerpo ambt regs))
         (th (tipo-de manejador
                      (extender-ambiente-tipos (list id) (list (string-tipo)) ambt)
                      regs))
         (u (unificar tc th)))
    (if u
        u
        (error-esperado "atomic (manejador)" (tipo->texto tc) th))))
```

```racket
(abort-exp (e)
  (begin
    (exigir "abort" (string-tipo) (tipo-de e ambt regs))
    tipo-nunca))
```

```racket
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
```

```racket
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
          (else (error-esperado "field" "un registro" t))))))
```

```racket
(define chequear-programa
  (lambda (pgm)
    (cases programa pgm
      (un-programa (decls cuerpo)
        (let ((regs (construir-registros decls)))
          (begin
            (verificar-registros regs)
            (tipo-de cuerpo (ambt-vacio) regs)))))))
```

**Demostración.** Por casos sobre el constructor de $e$; en cada caso se muestra que la cláusula de `tipo-de` implementa la regla correspondiente.

- **Literales y variables.** Devuelven el tipo evidente; `var-exp` consulta el ambiente de tipos y reporta que la variable no está ligada si falta. El almacén no se consulta nunca.
- **`ref`, `deref`, `set`.** `ref-exp` construye `ref(T)`. `deref-exp` examina el tipo del operando: con `ref-tipo` devuelve el contenido y con otro tipo reporta "se esperaba ref(T) y se encontró ...". `set-exp` exige que el primer operando sea `ref(T)` y llama a `exigir` con $T$ y el tipo del segundo, que es la condición $T \sim T'$.
- **Compatibilidad.** `unificar` implementa $\sqcup$: si algún tipo es $\bot$ devuelve el otro; si no, compara constructor a constructor, bajando por `ref` y por los parámetros y el retorno de `proc-tipo`, y devuelve `#f` si difieren. `exigir` llama a `unificar` y, si da `#f`, reporta el tipo esperado y el encontrado.
- **`if` y `while`.** La prueba y cada `elif` se comparan con `bool`. Las ramas se reducen con `unificar` de izquierda a derecha; la primera que no es compatible con el acumulado produce el error "se esperaba $T$ y se encontró $T'$". `while` tiene tipo `unit`.
- **Primitivas.** `tipo-par-numerico` exige dos argumentos; toma como referencia el primero (o el segundo si el primero es $\bot$), exige que sea numérico (o `int` para `%`) y que el otro sea compatible. Las relacionales devuelven `bool`; `==` y `!=` aceptan además `bool`, `string`, `char`, `unit` y `ref`, y no aceptan procedimientos ni registros, igual que el evaluador.
- **`proc` y `apply`.** `proc` devuelve `proc-tipo` con los tipos declarados y el del cuerpo en el ambiente extendido. `apply` exige un tipo procedimiento, la misma cantidad de argumentos y compatibilidad uno a uno.
- **`letrec`.** El ambiente $\Gamma'$ contiene el tipo declarado de cada función antes de chequear los cuerpos, lo que permite la recursión simple y mutua; cada cuerpo se chequea en $\Gamma'$ extendido con sus parámetros y debe ser compatible con el tipo de retorno declarado.
- **`atomic` y `abort`.** El cuerpo y el manejador (con `m : string`) deben ser compatibles y el bloque tiene su tipo común. `abort` exige una cadena y devuelve $\bot$, que `unificar` adapta a lo que se espere: `atomic abort("x") onfail (m) 7 end` tiene tipo `int`.
- **Registros.** `verificar-campos-new` comprueba que haya campos, que ninguno se repita, que no sobre ninguno y que no falte ninguno; `verificar-tipos-campos` compara el tipo de cada expresión con el declarado. `field-exp` exige un tipo `nombre-tipo` de un registro declarado que tenga el campo, y devuelve el tipo declarado del campo. Antes de chequear la expresión, `verificar-registros` rechaza declaraciones repetidas, sin campos, con campos repetidos o con tipos de campo no declarados.

**Terminación.** `tipo-de` hace una llamada por cada subexpresión estricta y cada cláusula hace un número finito de pasos más, así que termina por inducción estructural sobre $e$. `unificar` termina porque cada llamada recursiva es sobre subtérminos estrictos de los tipos. `tipo-secuencia`, `unificar-ramas`, `tipos-de-lista` y `verificar-funciones-letrec` recorren listas finitas.

**Mensaje de error.** El chequeador se detiene en el primer error con `eopl:error`. El mensaje tiene la forma `contexto: se esperaba T y se encontró T'`, y `interpretar` lo ejecuta antes de reservar el almacén o evaluar nada, por lo que un programa mal tipado no se evalúa ni imprime.

`tipo-del-programa` devuelve el tipo en texto: `int`, `ref(bool)`, `(int -> int)`, `(ref(int), int -> unit)`, el nombre del registro, etcétera.


---

## 3. Propiedades adicionales

### 3.1 Invariante de la transacción

**Enunciado.** Sea $\sigma_0$ el almacén al entrar a un bloque `atomic`. Si el bloque aborta en un almacén $\sigma$, después de revertir el almacén es exactamente $\sigma_0$.

**Invariante.** Para la transacción $(n, R)$ del bloque, en todo momento de su cuerpo:

$$
n = |\sigma_0| \quad\land\quad \forall \ell < n : \big(\ell \in R \Rightarrow R(\ell) = \sigma_0(\ell)\big) \land \big(\ell \notin R \Rightarrow \sigma(\ell) = \sigma_0(\ell)\big)
$$

**Demostración** por inducción sobre el número $k$ de operaciones que modifican el almacén dentro del bloque.

- **Base** ($k = 0$): al abrir, $n = |\sigma_0|$, $R = \emptyset$ y $\sigma = \sigma_0$.
- **Paso, `nueva-celda!`:** agrega una celda $\geq n$; no toca ninguna $\ell < n$.
- **Paso, `escribir-celda!` sobre $\ell \geq n$:** no anota ni toca celdas anteriores.
- **Paso, `escribir-celda!` sobre $\ell < n$, $\ell \notin R$:** por hipótesis $\sigma(\ell) = \sigma_0(\ell)$, y ese es el valor que se anota.
- **Paso, `escribir-celda!` sobre $\ell < n$, $\ell \in R$:** $R$ no cambia y sigue guardando $\sigma_0(\ell)$.
- **Paso, transacción hija que aborta:** por el mismo argumento aplicado a la hija (inducción sobre la profundidad), el almacén vuelve al de la entrada de la hija y $R$ no cambió.
- **Paso, transacción hija que confirma:** si la hija escribió $\ell < n$ con $\ell \notin R$, entonces al entrar la hija $\sigma(\ell) = \sigma_0(\ell)$; ese valor está en $R_h$ y `heredar` lo copia a $R$. Si $\ell \in R$, se conserva. Por eso el invariante sigue valiendo aunque la hija haya confirmado y el padre aborte después.

**Conclusión.** Al revertir, las celdas de $R$ recuperan $\sigma_0(\ell)$, las demás $\ell < n$ nunca cambiaron y las $\ell \geq n$ desaparecen. Luego el almacén es $\sigma_0$. $\blacksquare$

La salida de `print` no hace parte de $\sigma$, por eso no se revierte.

### 3.2 Paso de referencias

Hay tres formas de pasar un efecto a un procedimiento. Todas se pueden mirar con el mismo programa: un procedimiento que duplica el contenido de la variable que recibe.

| Modelo | Qué recibe el procedimiento | ¿Se ve el efecto afuera? |
|---|---|---|
| Paso por valor (EOPL, IMPLICIT-REFS, 4.2) | una celda nueva con una copia del valor | no |
| Paso por referencia (EOPL, 4.3) | la misma celda que tiene la variable del que llama | sí, siempre que el argumento sea una variable |
| TxLang-UV | una copia del valor del argumento; si ese valor es una `ref`, la copia apunta a la misma celda | sí, y solo cuando el programador pasó una `ref` |

En EOPL el modo de paso lo decide el lenguaje, o la forma del argumento: en el paso por referencia de la sección 4.3, si el argumento es una variable se pasa su celda. En TxLang-UV el paso es siempre por valor, y lo que se copia puede ser una referencia. El ejemplo 7 del anexo:

```text
let celda = ref(10),
    duplicar = proc (r: ref(int)) set r := *(deref(r), 2) end
in begin apply duplicar (celda); apply duplicar (celda); deref(celda) end end
```

devuelve 40: `duplicar` recibe el `ref-val` que liga `celda`, y `set` escribe en la celda a la que ese valor apunta. La consecuencia en el lenguaje es que el tipo del parámetro dice si el procedimiento puede escribir (`ref(int)`) o solo leer (`int`), y que no hay aliasing por accidente: una variable ordinaria nunca se comparte. El costo es que el programador escribe `deref` y `ref` donde EOPL los hace implícitos.

#### 3.2.1 Solidez del chequeador (esbozo)

Se escribe $\Sigma$ para el tipo de cada celda del almacén y $\sigma \models \Sigma$ cuando el valor de cada celda $\ell$ tiene el tipo $\Sigma(\ell)$.

**Enunciado.** Si $\emptyset \vdash e : T$, la evaluación de $e$ desde un almacén $\sigma \models \Sigma$ termina con un valor $v$ y un almacén $\sigma'$, y no hay error de ejecución de la lista de abajo, entonces existe $\Sigma' \supseteq \Sigma$ tal que $\sigma' \models \Sigma'$ y $v$ tiene tipo compatible con $T$.

**Esbozo de la demostración.** Inducción sobre la derivación de la evaluación; los casos que interesan son:

- `ref(e)`: la celda nueva tiene el tipo de $e$ y se extiende $\Sigma$ con él.
- `set e1 := e2`: la regla exige $e_2 : T$ cuando $e_1 : \mathtt{ref}(T)$, y la celda ya tenía tipo $T$ en $\Sigma$, así que $\Sigma$ no cambia. Ninguna escritura cambia el tipo de una celda.
- `deref(e)`: el valor leído de una celda $\ell$ con $\Sigma(\ell) = T$ tiene tipo $T$ por $\sigma \models \Sigma$.
- `apply`: el cuerpo se chequeó con los tipos declarados de los parámetros, y los argumentos son compatibles con ellos.
- `atomic`: si el cuerpo termina, vale la hipótesis de inducción. Si aborta, se restaura un almacén que ya cumplía $\Sigma_0$ (invariante de la sección 3.1) y el valor del bloque es el del manejador, que se chequeó con `m : string`; `abort` solo entrega a la continuación una cadena. El tipo $\bot$ de `abort(e)` es seguro porque esa expresión nunca produce un valor.

**Lo que el chequeador no garantiza.** Quedan como errores de ejecución, que el evaluador reporta con `eopl:error`: la división o el resto por cero, `to-number` de un texto que no es numérico, `abort` fuera de un bloque `atomic` (el chequeador le da tipo $\bot$ en cualquier contexto) y la no terminación. Además, `to-number` con un argumento que no es un literal se tipa como `int`; si el texto tiene punto el resultado es un flotante y una suma posterior con un entero falla en ejecución. Por eso el enunciado es un esbozo y no una demostración completa.

---

### 3.3 No quedan referencias colgantes tras revertir

**Enunciado.** Si un bloque `atomic` aborta, ningún valor alcanzable por el programa después de revertir contiene una referencia a una celda creada dentro del bloque.

**Demostración.** Sea $n$ el tamaño del almacén al entrar. Las celdas creadas dentro tienen índice $\geq n$. Después de revertir, el programa continúa con el manejador y con el ambiente $\rho$ de la entrada del bloque. Los valores que ve el manejador son:

- Los de $\rho$, que existían antes del bloque y solo contienen referencias a celdas $< n$, o a celdas que el programa ya había guardado.
- El mensaje `m`, que es una cadena.
- El contenido de las celdas $< n$, que por la sección 3.1 vuelve a ser exactamente el que tenían al entrar, así que no puede apuntar a celdas $\geq n$ (cuando se escribieron, no existían).

El valor que calculaba el cuerpo se descarta, porque el valor del bloque es el del manejador. Los registros y las clausuras creados dentro solo pueden salir por esos tres caminos. $\blacksquare$


---

## 4. Referencias

- Friedman, D. P., & Wand, M. *Essentials of Programming Languages*, 3.ª ed., MIT Press, 2008. Secciones 3.4 (`letrec`), 4.2 (referencias explícitas e implícitas), 4.3 (paso de parámetros) y 7.3 (chequeo de tipos).
- Enunciado del proyecto final TxLang-UV, secciones 2.1 a 2.6.
