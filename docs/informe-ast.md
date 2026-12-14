# Informe de AST — Proyecto final: TxLang-UV

**Curso:** Fundamentos de Interpretación y Compilación de Lenguajes
de Programación — Universidad del Valle, Sede Tuluá.

**Integrantes del grupo:**

| Nombre | Código | Correo institucional |
|--------|--------|----------------------|
| Josue David Cocoma Tascon | 2477087 | josue.cocoma@correounivalle.edu.co |
| Juan Diego Montaño Vergara | 2477334 | juan.diego.montano@correounivalle.edu.co |

---

## 1. Gramática considerada

### 1.1 Especificación léxica

| Token | Expresión | Ejemplos |
|---|---|---|
| `espacio` | espacios en blanco (se descartan) | |
| `comentario-linea` | `//` seguido de cualquier carácter menos el salto de línea (se descarta) | `// nota` |
| `comentario-bloque` | `#\|` seguido de caracteres distintos de `\|` y cerrado con `\|#` (se descarta) | `#\| nota \|#` |
| `identificador` | letra seguida de letras, dígitos, `-`, `_` o `?` | `saldo`, `to-x`, `ok?` |
| `numero` | dígitos, con un `-` opcional adelante | `42`, `-7` |
| `flotante` | dígitos, punto y dígitos, con un `-` opcional adelante | `3.14`, `-0.5` |
| `cadena` | `"` seguido de cualquier carácter menos `"` y cerrado con `"` | `"hola"` |
| `caracter` | `'` seguido de un solo carácter distinto de `'` y cerrado con `'` | `'a'` |

Las palabras reservadas y los símbolos son los literales de la gramática. A igual longitud de lexema, la palabra reservada gana sobre `identificador`, de modo que `let` es la palabra reservada y `letx` es un identificador. El `-` de un número solo se une a los dígitos que lo siguen: en `-(a, b)` es la primitiva y en `-7` es parte del literal.

### 1.2 Gramática

Cada producción lleva al final el nombre del constructor que SLLGEN genera para el árbol.

```bnf
<programa>      ::= { <decl-registro> }* <expresion>                    un-programa(decls, cuerpo)

<decl-registro> ::= "record" <identificador> "{" { <identificador> ":" <tipo> }*(,) "}"
                                                                       registro-decl(nombre, campos, tipos)

<tipo>          ::= "int"                                              int-tipo
                ::= "float"                                            float-tipo
                ::= "bool"                                             bool-tipo
                ::= "string"                                           string-tipo
                ::= "char"                                             char-tipo
                ::= "unit"                                             unit-tipo
                ::= "ref" "(" <tipo> ")"                               ref-tipo(t)
                ::= "(" { <tipo> }*(,) "->" <tipo> ")"                 proc-tipo(args, ret)
                ::= <identificador>                                    nombre-tipo(id)

<expresion>     ::= <numero>                                           lit-exp(n)
                ::= <flotante>                                         flotante-exp(n)
                ::= <cadena>                                           cadena-exp(s)
                ::= <caracter>                                         caracter-exp(c)
                ::= "true" | "false" | "unit"                          true-exp | false-exp | unit-exp
                ::= <identificador>                                    var-exp(id)
                ::= "let" { <identificador> "=" <expresion> }*(,) "in" <expresion> "end"
                                                                       let-exp(ids, exps, cuerpo)
                ::= "ref" "(" <expresion> ")"                          ref-exp(e)
                ::= "deref" "(" <expresion> ")"                        deref-exp(e)
                ::= "set" <expresion> ":=" <expresion>                 set-exp(e1, e2)
                ::= "begin" <expresion> { ";" <expresion> }* "end"     begin-exp(e1, es)
                ::= "if" <expresion> "then" <expresion>
                    { "elif" <expresion> "then" <expresion> }* "else" <expresion> "end"
                                                                       if-exp(prueba, entonces, pruebas-elif, ramas-elif, sino)
                ::= "while" <expresion> "do" <expresion> "end"         while-exp(prueba, cuerpo)
                ::= <primitiva> "(" { <expresion> }*(,) ")"            prim-exp(p, args)
                ::= "proc" "(" { <identificador> ":" <tipo> }*(,) ")" <expresion> "end"
                                                                       proc-exp(ids, tipos, cuerpo)
                ::= "apply" <expresion> "(" { <expresion> }*(,) ")"    apply-exp(rator, rands)
                ::= "letrec" { <tipo> <identificador> "(" { <identificador> ":" <tipo> }*(,) ")" "=" <expresion> }*
                    "in" <expresion> "end"
                                                                       letrec-exp(tipos-ret, nombres, idss, tiposs, cuerpos, cuerpo)
                ::= "atomic" <expresion> "onfail" "(" <identificador> ")" <expresion> "end"
                                                                       atomic-exp(cuerpo, id, manejador)
                ::= "abort" "(" <expresion> ")"                        abort-exp(e)
                ::= "new" <identificador> "{" { <identificador> "=" <expresion> }*(,) "}"
                                                                       new-exp(nombre, campos, exps)
                ::= "field" "(" <expresion> "," <identificador> ")"    field-exp(e, campo)

<primitiva>     ::= "+" | "-" | "*" | "/" | "%"                        suma-prim, resta-prim, mult-prim, div-prim, mod-prim
                ::= ">" | "<" | ">=" | "<=" | "==" | "!="              mayor-prim, menor-prim, mayor-igual-prim,
                                                                       menor-igual-prim, igual-prim, diferente-prim
                ::= "and" | "or" | "not"                               and-prim, or-prim, not-prim
                ::= "concat" | "length"                                concat-prim, length-prim
                ::= "to-string" | "to-number"                          to-string-prim, to-number-prim
                ::= "print"                                            print-prim
```

Decisiones gramaticales:

- El acceso a un campo se escribe `field(e, campo)` y no con punto, porque `<expresion> "." <identificador>` es recursiva por la izquierda y SLLGEN, que es descendente con un símbolo de anticipación, no la admite.
- La construcción lleva `new` adelante. Sin esa palabra, `Cuenta { ... }` y la variable `Cuenta` empiezan igual y el analizador no podría decidir hasta ver el símbolo siguiente.
- `begin`, `if`, `while`, `proc`, `let`, `letrec` y `atomic` cierran con `end`; así no hay ambigüedad de "else colgante" ni de dónde termina una secuencia.
- `separated-list` admite la lista vacía en la gramática. El evaluador y el chequeador rechazan después un `let` sin ligaduras, un `letrec` sin funciones, un `record` sin campos y un `new` sin campos.
- Las anotaciones de tipo viven en el árbol (`proc-exp`, `letrec-exp`, `registro-decl`); el evaluador las ignora y el chequeador las usa.

---

## 2. Ejemplos de AST

### Transacciones y anidamiento (parte 1)

### Ejemplo 1 — Atomic que confirma

**Expresión concreta:**

```scheme
atomic set c := 2 onfail (m) unit end
```

**AST:**

```mermaid
graph TD
  n0["atomic-exp"]
  n1["set-exp"]
  n2["var-exp c"]
  n1 --> n2
  n3["lit-exp 2"]
  n1 --> n3
  n0 --> n1
  n4["identificador m"]
  n0 --> n4
  n5["unit-exp"]
  n0 --> n5
```

**Explicación:** El nodo atomic-exp tiene cuerpo, identificador y manejador.

---

### Ejemplo 2 — Abort con reversión

**Expresión concreta:**

```scheme
atomic begin set c := 2; abort("no") end onfail (m) m end
```

**AST:**

```mermaid
graph TD
  n0["atomic-exp"]
  n1["begin-exp"]
  n2["set-exp"]
  n3["var-exp c"]
  n2 --> n3
  n4["lit-exp 2"]
  n2 --> n4
  n1 --> n2
  n5["abort-exp"]
  n6["cadena-exp no"]
  n5 --> n6
  n1 --> n5
  n0 --> n1
  n7["identificador m"]
  n0 --> n7
  n8["var-exp m"]
  n0 --> n8
```

**Explicación:** El cuerpo es un begin-exp cuyo último hijo es abort-exp.

---

### Ejemplo 3 — Manejador con varias expresiones

**Expresión concreta:**

```scheme
atomic abort("x") onfail (e) begin print(e); -1 end end
```

**AST:**

```mermaid
graph TD
  n0["atomic-exp"]
  n1["abort-exp"]
  n2["cadena-exp x"]
  n1 --> n2
  n0 --> n1
  n3["identificador e"]
  n0 --> n3
  n4["begin-exp"]
  n5["prim-exp"]
  n6["print-prim"]
  n5 --> n6
  n7["var-exp e"]
  n5 --> n7
  n4 --> n5
  n8["lit-exp -1"]
  n4 --> n8
  n0 --> n4
```

**Explicación:** El literal -1 es un solo token, no la primitiva resta.

---

### Ejemplo 4 — Anidamiento: la hija aborta

**Expresión concreta:**

```scheme
atomic atomic abort("h") onfail (m) unit end onfail (m) unit end
```

**AST:**

```mermaid
graph TD
  n0["atomic-exp"]
  n1["atomic-exp"]
  n2["abort-exp"]
  n3["cadena-exp h"]
  n2 --> n3
  n1 --> n2
  n4["identificador m"]
  n1 --> n4
  n5["unit-exp"]
  n1 --> n5
  n0 --> n1
  n6["identificador m"]
  n0 --> n6
  n7["unit-exp"]
  n0 --> n7
```

**Explicación:** El cuerpo del padre es otro atomic-exp.

---

### Ejemplo 5 — Anidamiento: la hija confirma y el padre aborta

**Expresión concreta:**

```scheme
atomic begin atomic set a := 2 onfail (m) unit end; abort("x") end onfail (m) unit end
```

**AST:**

```mermaid
graph TD
  n0["atomic-exp"]
  n1["begin-exp"]
  n2["atomic-exp"]
  n3["set-exp"]
  n4["var-exp a"]
  n3 --> n4
  n5["lit-exp 2"]
  n3 --> n5
  n2 --> n3
  n6["identificador m"]
  n2 --> n6
  n7["unit-exp"]
  n2 --> n7
  n1 --> n2
  n8["abort-exp"]
  n9["cadena-exp x"]
  n8 --> n9
  n1 --> n8
  n0 --> n1
  n10["identificador m"]
  n0 --> n10
  n11["unit-exp"]
  n0 --> n11
```

**Explicación:** La hija y el abort son hermanos dentro del begin-exp.

---

### Ejemplo 6 — Anidamiento: abort en el manejador

**Expresión concreta:**

```scheme
atomic atomic abort("h") onfail (m) abort(m) end onfail (e) e end
```

**AST:**

```mermaid
graph TD
  n0["atomic-exp"]
  n1["atomic-exp"]
  n2["abort-exp"]
  n3["cadena-exp h"]
  n2 --> n3
  n1 --> n2
  n4["identificador m"]
  n1 --> n4
  n5["abort-exp"]
  n6["var-exp m"]
  n5 --> n6
  n1 --> n5
  n0 --> n1
  n7["identificador e"]
  n0 --> n7
  n8["var-exp e"]
  n0 --> n8
```

**Explicación:** El abort del manejador hijo lo atrapa el padre.

---

### Léxico y literales

### Ejemplo 7 — Entero con signo y flotante

**Expresión concreta:**

```scheme
+(3.14, -7)
```

**AST:**

```mermaid
graph TD
  n0["prim-exp"]
  n1["suma-prim"]
  n0 --> n1
  n2["flotante-exp 3.14"]
  n0 --> n2
  n3["lit-exp -7"]
  n0 --> n3
```

**Explicación:** `3.14` es un solo token `flotante` y `-7` es un solo token `numero`, porque la regla léxica exige un dígito después del `-`. El `+` inicial no puede ser un número, así que el escáner lo entrega como la primitiva.

---

### Ejemplo 8 — Carácter y cadena

**Expresión concreta:**

```scheme
let c = 'x', s = "hola mundo" in unit end
```

**AST:**

```mermaid
graph TD
  n0["let-exp"]
  n1["identificador c"]
  n0 --> n1
  n2["caracter-exp 'x'"]
  n0 --> n2
  n3["identificador s"]
  n0 --> n3
  n4["cadena-exp hola mundo"]
  n0 --> n4
  n5["unit-exp"]
  n0 -->|cuerpo| n5
```

**Explicación:** El `let` guarda los identificadores y las expresiones en listas paralelas. `caracter-exp` y `cadena-exp` conservan el lexema con sus comillas; `cadena->string` y `caracter->char` las quitan al evaluar. En el diagrama se omiten las comillas de la cadena.

---

### Ejemplo 9 — Los comentarios no dejan rastro en el árbol

**Expresión concreta:**

```scheme
// saldo inicial
#| comentario
   de varias lineas |#
if true then 1 else 2 end
```

**AST:**

```mermaid
graph TD
  n0["if-exp"]
  n1["true-exp"]
  n0 -->|prueba| n1
  n2["lit-exp 1"]
  n0 -->|entonces| n2
  n3["lit-exp 2"]
  n0 -->|sino| n3
```

**Explicación:** El escáner descarta el comentario de línea y el de bloque (`skip`), de modo que el árbol es el mismo que el del `if` sin comentarios. El comentario de bloque no admite el carácter `|` en su interior, y el escáner rechaza el programa si aparece.

---

### Primitivas numéricas

### Ejemplo 10 — Suma y producto anidados

**Expresión concreta:**

```scheme
+(1, *(2, 3))
```

**AST:**

```mermaid
graph TD
  n0["prim-exp"]
  n1["suma-prim"]
  n0 --> n1
  n2["lit-exp 1"]
  n0 --> n2
  n3["prim-exp"]
  n4["mult-prim"]
  n3 --> n4
  n5["lit-exp 2"]
  n3 --> n5
  n6["lit-exp 3"]
  n3 --> n6
  n0 --> n3
```

**Explicación:** `prim-exp` guarda la primitiva y la lista de argumentos. El argumento `*(2, 3)` es otro `prim-exp`; se evalúa primero y la suma recibe `1` y `6`.

---

### Ejemplo 11 — Resto de una resta

**Expresión concreta:**

```scheme
%(-(10, 1), 4)
```

**AST:**

```mermaid
graph TD
  n0["prim-exp"]
  n1["mod-prim"]
  n0 --> n1
  n2["prim-exp"]
  n3["resta-prim"]
  n2 --> n3
  n4["lit-exp 10"]
  n2 --> n4
  n5["lit-exp 1"]
  n2 --> n5
  n0 --> n2
  n6["lit-exp 4"]
  n0 --> n6
```

**Explicación:** `-(10, 1)` es la primitiva resta con dos argumentos, no un literal negativo. Vale `9` y el resto entre `9` y `4` es `1`. `%` solo acepta enteros.

---

### Ejemplo 12 — División de flotantes

**Expresión concreta:**

```scheme
/(1.0, 4.0)
```

**AST:**

```mermaid
graph TD
  n0["prim-exp"]
  n1["div-prim"]
  n0 --> n1
  n2["flotante-exp 1.0"]
  n0 --> n2
  n3["flotante-exp 4.0"]
  n0 --> n3
```

**Explicación:** Con operandos flotantes `/` es la división real y da `0.25`. Con dos enteros sería la división entera (`quotient`). Si el divisor vale cero el intérprete reporta error.

---

### Primitivas relacionales y booleanas

### Ejemplo 13 — Comparación simple

**Expresión concreta:**

```scheme
<(1, 2)
```

**AST:**

```mermaid
graph TD
  n0["prim-exp"]
  n1["menor-prim"]
  n0 --> n1
  n2["lit-exp 1"]
  n0 --> n2
  n3["lit-exp 2"]
  n0 --> n3
```

**Explicación:** Una primitiva relacional con dos argumentos numéricos; devuelve `true`.

---

### Ejemplo 14 — Conjunción de condiciones

**Expresión concreta:**

```scheme
and(>=(x, 0), not(==(x, 5)))
```

**AST:**

```mermaid
graph TD
  n0["prim-exp"]
  n1["and-prim"]
  n0 --> n1
  n2["prim-exp"]
  n3["mayor-igual-prim"]
  n2 --> n3
  n4["var-exp x"]
  n2 --> n4
  n5["lit-exp 0"]
  n2 --> n5
  n0 --> n2
  n6["prim-exp"]
  n7["not-prim"]
  n6 --> n7
  n8["prim-exp"]
  n9["igual-prim"]
  n8 --> n9
  n10["var-exp x"]
  n8 --> n10
  n11["lit-exp 5"]
  n8 --> n11
  n6 --> n8
  n0 --> n6
```

**Explicación:** `and` recibe dos argumentos ya evaluados (no hay cortocircuito). `not` es una primitiva de un solo argumento.

---

### Ejemplo 15 — Disyunción con diferente

**Expresión concreta:**

```scheme
or(!=(1, 2), false)
```

**AST:**

```mermaid
graph TD
  n0["prim-exp"]
  n1["or-prim"]
  n0 --> n1
  n2["prim-exp"]
  n3["diferente-prim"]
  n2 --> n3
  n4["lit-exp 1"]
  n2 --> n4
  n5["lit-exp 2"]
  n2 --> n5
  n0 --> n2
  n6["false-exp"]
  n0 --> n6
```

**Explicación:** `!=` compara dos valores del mismo tipo y `or` combina booleanos. El resultado es `true`.

---

### Primitivas de cadenas, conversión y `print`

### Ejemplo 16 — Concatenación

**Expresión concreta:**

```scheme
concat("ho", "la")
```

**AST:**

```mermaid
graph TD
  n0["prim-exp"]
  n1["concat-prim"]
  n0 --> n1
  n2["cadena-exp ho"]
  n0 --> n2
  n3["cadena-exp la"]
  n0 --> n3
```

**Explicación:** `concat` exige dos cadenas y produce `hola`.

---

### Ejemplo 17 — Conversión de texto a número

**Expresión concreta:**

```scheme
to-number(concat("4", "2"))
```

**AST:**

```mermaid
graph TD
  n0["prim-exp"]
  n1["to-number-prim"]
  n0 --> n1
  n2["prim-exp"]
  n3["concat-prim"]
  n2 --> n3
  n4["cadena-exp 4"]
  n2 --> n4
  n5["cadena-exp 2"]
  n2 --> n5
  n0 --> n2
```

**Explicación:** Primero se concatena `42` y luego `to-number` lo convierte en el entero `42`. Si el texto no es numérico el evaluador reporta error.

---

### Ejemplo 18 — Impresión de una conversión

**Expresión concreta:**

```scheme
begin print(to-string(length("hola"))); unit end
```

**AST:**

```mermaid
graph TD
  n0["begin-exp"]
  n1["prim-exp"]
  n2["print-prim"]
  n1 --> n2
  n3["prim-exp"]
  n4["to-string-prim"]
  n3 --> n4
  n5["prim-exp"]
  n6["length-prim"]
  n5 --> n6
  n7["cadena-exp hola"]
  n5 --> n7
  n3 --> n5
  n1 --> n3
  n0 --> n1
  n8["unit-exp"]
  n0 --> n8
```

**Explicación:** `length` da `4`, `to-string` lo vuelve la cadena `4` y `print` la escribe en la consola y devuelve `unit`. El `begin` devuelve el último valor, `unit`.

---

### Condicionales y ciclo

### Ejemplo 19 — if con elif

**Expresión concreta:**

```scheme
if <(x, 0) then -1 elif ==(x, 0) then 0 else 1 end
```

**AST:**

```mermaid
graph TD
  n0["if-exp"]
  n1["prim-exp"]
  n2["menor-prim"]
  n1 --> n2
  n3["var-exp x"]
  n1 --> n3
  n4["lit-exp 0"]
  n1 --> n4
  n0 -->|prueba| n1
  n5["lit-exp -1"]
  n0 -->|entonces| n5
  n6["prim-exp"]
  n7["igual-prim"]
  n6 --> n7
  n8["var-exp x"]
  n6 --> n8
  n9["lit-exp 0"]
  n6 --> n9
  n0 -->|elif-prueba| n6
  n10["lit-exp 0"]
  n0 -->|elif-rama| n10
  n11["lit-exp 1"]
  n0 -->|sino| n11
```

**Explicación:** El `if-exp` guarda la primera prueba y su rama, las listas de pruebas y ramas `elif`, y la rama `else`. Se evalúan las pruebas en orden hasta que una es `true`.

---

### Ejemplo 20 — Ciclo while

**Expresión concreta:**

```scheme
while >(deref(i), 0) do set i := -(deref(i), 1) end
```

**AST:**

```mermaid
graph TD
  n0["while-exp"]
  n1["prim-exp"]
  n2["mayor-prim"]
  n1 --> n2
  n3["deref-exp"]
  n4["var-exp i"]
  n3 --> n4
  n1 --> n3
  n5["lit-exp 0"]
  n1 --> n5
  n0 -->|condición| n1
  n6["set-exp"]
  n7["var-exp i"]
  n6 -->|referencia| n7
  n8["prim-exp"]
  n9["resta-prim"]
  n8 --> n9
  n10["deref-exp"]
  n11["var-exp i"]
  n10 --> n11
  n8 --> n10
  n12["lit-exp 1"]
  n8 --> n12
  n6 -->|valor| n8
  n0 -->|cuerpo| n6
```

**Explicación:** `while-exp` tiene la condición y el cuerpo. La condición se vuelve a evaluar en cada vuelta y el ciclo termina cuando `deref(i)` llega a cero. Devuelve `unit`.

---

### Ejemplo 21 — Dos elif seguidos

**Expresión concreta:**

```scheme
if a then 1 elif b then 2 elif c then 3 else 4 end
```

**AST:**

```mermaid
graph TD
  n0["if-exp"]
  n1["var-exp a"]
  n0 -->|prueba| n1
  n2["lit-exp 1"]
  n0 -->|entonces| n2
  n3["var-exp b"]
  n0 -->|elif-prueba| n3
  n4["lit-exp 2"]
  n0 -->|elif-rama| n4
  n5["var-exp c"]
  n0 -->|elif-prueba| n5
  n6["lit-exp 3"]
  n0 -->|elif-rama| n6
  n7["lit-exp 4"]
  n0 -->|sino| n7
```

**Explicación:** Los `elif` se acumulan en las listas `pruebas-elif` y `ramas-elif`, en el orden en que aparecen. No hay recursión en la sintaxis: la cadena se aplana.

---

### `let`, variables y ambientes

### Ejemplo 22 — let con dos ligaduras

**Expresión concreta:**

```scheme
let a = 1, b = 2 in +(a, b) end
```

**AST:**

```mermaid
graph TD
  n0["let-exp"]
  n1["identificador a"]
  n0 --> n1
  n2["lit-exp 1"]
  n0 --> n2
  n3["identificador b"]
  n0 --> n3
  n4["lit-exp 2"]
  n0 --> n4
  n5["prim-exp"]
  n6["suma-prim"]
  n5 --> n6
  n7["var-exp a"]
  n5 --> n7
  n8["var-exp b"]
  n5 --> n8
  n0 -->|cuerpo| n5
```

**Explicación:** Las dos ligaduras se evalúan en el ambiente exterior y el cuerpo en el ambiente extendido con `a` y `b`.

---

### Ejemplo 23 — Las ligaduras no se ven entre sí

**Expresión concreta:**

```scheme
let x = 1 in let x = 2, y = x in y end end
```

**AST:**

```mermaid
graph TD
  n0["let-exp"]
  n1["identificador x"]
  n0 --> n1
  n2["lit-exp 1"]
  n0 --> n2
  n3["let-exp"]
  n4["identificador x"]
  n3 --> n4
  n5["lit-exp 2"]
  n3 --> n5
  n6["identificador y"]
  n3 --> n6
  n7["var-exp x"]
  n3 --> n7
  n8["var-exp y"]
  n3 -->|cuerpo| n8
  n0 -->|cuerpo| n3
```

**Explicación:** En el `let` interno, `y = x` se evalúa en el ambiente donde `x` vale `1`, no en el que acaba de ligar `x` a `2`. El resultado es `1`.

---

### Ejemplo 24 — Un alias de celda

**Expresión concreta:**

```scheme
let a = ref(1) in let b = a in deref(b) end end
```

**AST:**

```mermaid
graph TD
  n0["let-exp"]
  n1["identificador a"]
  n0 --> n1
  n2["ref-exp"]
  n3["lit-exp 1"]
  n2 --> n3
  n0 --> n2
  n4["let-exp"]
  n5["identificador b"]
  n4 --> n5
  n6["var-exp a"]
  n4 --> n6
  n7["deref-exp"]
  n8["var-exp b"]
  n7 --> n8
  n4 -->|cuerpo| n7
  n0 -->|cuerpo| n4
```

**Explicación:** `b` queda ligado al mismo valor `ref-val` que `a`, así que las dos apuntan a la misma celda. Un `set` sobre `b` se vería a través de `a`.

---

### `ref`, `deref` y `set`

### Ejemplo 25 — Un contador

**Expresión concreta:**

```scheme
let c = ref(0) in begin set c := +(deref(c), 1); deref(c) end end
```

**AST:**

```mermaid
graph TD
  n0["let-exp"]
  n1["identificador c"]
  n0 --> n1
  n2["ref-exp"]
  n3["lit-exp 0"]
  n2 --> n3
  n0 --> n2
  n4["begin-exp"]
  n5["set-exp"]
  n6["var-exp c"]
  n5 -->|referencia| n6
  n7["prim-exp"]
  n8["suma-prim"]
  n7 --> n8
  n9["deref-exp"]
  n10["var-exp c"]
  n9 --> n10
  n7 --> n9
  n11["lit-exp 1"]
  n7 --> n11
  n5 -->|valor| n7
  n4 --> n5
  n12["deref-exp"]
  n13["var-exp c"]
  n12 --> n13
  n4 --> n12
  n0 -->|cuerpo| n4
```

**Explicación:** El `let` liga `c` a la referencia. El `set` lee la celda con `deref`, suma uno y escribe. El identificador no cambia; cambia el contenido de la celda.

---

### Ejemplo 26 — Referencia a una referencia

**Expresión concreta:**

```scheme
ref(ref(1))
```

**AST:**

```mermaid
graph TD
  n0["ref-exp"]
  n1["ref-exp"]
  n2["lit-exp 1"]
  n1 --> n2
  n0 --> n1
```

**Explicación:** El `ref` interno reserva la celda `0` con `1`. El externo reserva la celda `1` con la referencia a la `0`. Su tipo es `ref(ref(int))`.

---

### Ejemplo 27 — Duplicar el contenido

**Expresión concreta:**

```scheme
let r = ref(10) in set r := *(deref(r), 2) end
```

**AST:**

```mermaid
graph TD
  n0["let-exp"]
  n1["identificador r"]
  n0 --> n1
  n2["ref-exp"]
  n3["lit-exp 10"]
  n2 --> n3
  n0 --> n2
  n4["set-exp"]
  n5["var-exp r"]
  n4 -->|referencia| n5
  n6["prim-exp"]
  n7["mult-prim"]
  n6 --> n7
  n8["deref-exp"]
  n9["var-exp r"]
  n8 --> n9
  n6 --> n8
  n10["lit-exp 2"]
  n6 --> n10
  n4 -->|valor| n6
  n0 -->|cuerpo| n4
```

**Explicación:** `set` tiene dos hijos: la expresión que debe evaluar a una referencia y la que da el valor nuevo. Devuelve `unit` y deja `20` en la celda.

---

### Procedimientos, clausuras y `letrec`

### Ejemplo 28 — Un procedimiento con dos parámetros

**Expresión concreta:**

```scheme
proc (x: int, y: int) +(x, y) end
```

**AST:**

```mermaid
graph TD
  n0["proc-exp"]
  n1["identificador x"]
  n0 --> n1
  n2["int-tipo"]
  n0 --> n2
  n3["identificador y"]
  n0 --> n3
  n4["int-tipo"]
  n0 --> n4
  n5["prim-exp"]
  n6["suma-prim"]
  n5 --> n6
  n7["var-exp x"]
  n5 --> n7
  n8["var-exp y"]
  n5 --> n8
  n0 -->|cuerpo| n5
```

**Explicación:** `proc-exp` guarda los identificadores, sus tipos y el cuerpo. Al evaluarse captura el ambiente de definición en una clausura.

---

### Ejemplo 29 — Aplicar un procedimiento anónimo

**Expresión concreta:**

```scheme
apply proc (x: int) *(x, 2) end (21)
```

**AST:**

```mermaid
graph TD
  n0["apply-exp"]
  n1["proc-exp"]
  n2["identificador x"]
  n1 --> n2
  n3["int-tipo"]
  n1 --> n3
  n4["prim-exp"]
  n5["mult-prim"]
  n4 --> n5
  n6["var-exp x"]
  n4 --> n6
  n7["lit-exp 2"]
  n4 --> n7
  n1 -->|cuerpo| n4
  n0 -->|operador| n1
  n8["lit-exp 21"]
  n0 -->|argumento| n8
```

**Explicación:** El operador es directamente un `proc-exp`. `apply-exp` evalúa el operador a una clausura, los argumentos a valores y evalúa el cuerpo en el ambiente de la clausura extendido con `x = 21`.

---

### Ejemplo 30 — Recursión mutua con letrec

**Expresión concreta:**

```scheme
letrec bool par (n: int) = if ==(n, 0) then true else apply impar (-(n, 1)) end
       bool impar (n: int) = if ==(n, 0) then false else apply par (-(n, 1)) end
in apply par (4) end
```

**AST:**

```mermaid
graph TD
  n0["letrec-exp"]
  n1["función par"]
  n2["bool-tipo"]
  n1 -->|tipo de retorno| n2
  n3["identificador n"]
  n1 --> n3
  n4["int-tipo"]
  n1 --> n4
  n5["if-exp"]
  n6["prim-exp"]
  n7["igual-prim"]
  n6 --> n7
  n8["var-exp n"]
  n6 --> n8
  n9["lit-exp 0"]
  n6 --> n9
  n5 -->|prueba| n6
  n10["true-exp"]
  n5 -->|entonces| n10
  n11["apply-exp"]
  n12["var-exp impar"]
  n11 -->|operador| n12
  n13["prim-exp"]
  n14["resta-prim"]
  n13 --> n14
  n15["var-exp n"]
  n13 --> n15
  n16["lit-exp 1"]
  n13 --> n16
  n11 -->|argumento| n13
  n5 -->|sino| n11
  n1 -->|cuerpo| n5
  n0 --> n1
  n17["función impar"]
  n18["bool-tipo"]
  n17 -->|tipo de retorno| n18
  n19["identificador n"]
  n17 --> n19
  n20["int-tipo"]
  n17 --> n20
  n21["if-exp"]
  n22["prim-exp"]
  n23["igual-prim"]
  n22 --> n23
  n24["var-exp n"]
  n22 --> n24
  n25["lit-exp 0"]
  n22 --> n25
  n21 -->|prueba| n22
  n26["false-exp"]
  n21 -->|entonces| n26
  n27["apply-exp"]
  n28["var-exp par"]
  n27 -->|operador| n28
  n29["prim-exp"]
  n30["resta-prim"]
  n29 --> n30
  n31["var-exp n"]
  n29 --> n31
  n32["lit-exp 1"]
  n29 --> n32
  n27 -->|argumento| n29
  n21 -->|sino| n27
  n17 -->|cuerpo| n21
  n0 --> n17
  n33["apply-exp"]
  n34["var-exp par"]
  n33 -->|operador| n34
  n35["lit-exp 4"]
  n33 -->|argumento| n35
  n0 -->|cuerpo del letrec| n33
```

**Explicación:** `letrec-exp` tiene una función por cada declaración: tipo de retorno, nombre, parámetros con sus tipos y cuerpo. Los dos nombres quedan visibles en los dos cuerpos porque se buscan en el mismo ambiente recursivo.

---

### Registros

### Ejemplo 31 — Declaración de un registro

**Expresión concreta:**

```scheme
record Cuenta { titular: string, saldo: ref(int) }
unit
```

**AST:**

```mermaid
graph TD
  n0["un-programa"]
  n1["registro-decl Cuenta"]
  n2["identificador titular"]
  n1 --> n2
  n3["string-tipo"]
  n1 --> n3
  n4["identificador saldo"]
  n1 --> n4
  n5["ref-tipo"]
  n6["int-tipo"]
  n5 --> n6
  n1 --> n5
  n0 -->|declaración| n1
  n7["unit-exp"]
  n0 -->|expresión| n7
```

**Explicación:** `un-programa` guarda la lista de declaraciones y la expresión principal. `registro-decl` tiene el nombre y dos listas paralelas, los campos y sus tipos. El tipo `ref(int)` es un `ref-tipo` que envuelve a `int-tipo`.

---

### Ejemplo 32 — Construcción con new

**Expresión concreta:**

```scheme
new Cuenta { saldo = ref(100), titular = "Ana" }
```

**AST:**

```mermaid
graph TD
  n0["new-exp Cuenta"]
  n1["identificador saldo"]
  n0 --> n1
  n2["ref-exp"]
  n3["lit-exp 100"]
  n2 --> n3
  n0 --> n2
  n4["identificador titular"]
  n0 --> n4
  n5["cadena-exp Ana"]
  n0 --> n5
```

**Explicación:** `new-exp` guarda el nombre del registro y los campos con sus expresiones tal como se escribieron. Los campos pueden ir en cualquier orden: el evaluador los reordena según la declaración. Faltar o sobrar un campo es error.

---

### Ejemplo 33 — Escribir en el campo mutable

**Expresión concreta:**

```scheme
set field(c, saldo) := -(deref(field(c, saldo)), 50)
```

**AST:**

```mermaid
graph TD
  n0["set-exp"]
  n1["field-exp"]
  n2["var-exp c"]
  n1 --> n2
  n3["identificador saldo"]
  n1 --> n3
  n0 -->|referencia| n1
  n4["prim-exp"]
  n5["resta-prim"]
  n4 --> n5
  n6["deref-exp"]
  n7["field-exp"]
  n8["var-exp c"]
  n7 --> n8
  n9["identificador saldo"]
  n7 --> n9
  n6 --> n7
  n4 --> n6
  n10["lit-exp 50"]
  n4 --> n10
  n0 -->|valor| n4
```

**Explicación:** `field-exp` tiene la expresión y el nombre del campo. El registro es inmutable; lo que se escribe es la celda `ref(int)` que guarda el campo `saldo`.

---

### Anotaciones de tipo y chequeo

### Ejemplo 34 — Parámetro de tipo referencia

**Expresión concreta:**

```scheme
proc (r: ref(int), n: int) set r := n end
```

**AST:**

```mermaid
graph TD
  n0["proc-exp"]
  n1["identificador r"]
  n0 --> n1
  n2["ref-tipo"]
  n3["int-tipo"]
  n2 --> n3
  n0 --> n2
  n4["identificador n"]
  n0 --> n4
  n5["int-tipo"]
  n0 --> n5
  n6["set-exp"]
  n7["var-exp r"]
  n6 -->|referencia| n7
  n8["var-exp n"]
  n6 -->|valor| n8
  n0 -->|cuerpo| n6
```

**Explicación:** Cada parámetro lleva su `tipo` como subárbol. El chequeador liga `r : ref(int)` y `n : int`, comprueba que `set` recibe `ref(T)` con `T = int` y asigna al `proc` el tipo `(ref(int), int -> unit)`.

---

### Ejemplo 35 — Parámetro de tipo procedimiento

**Expresión concreta:**

```scheme
proc (f: (int -> int), x: int) apply f (x) end
```

**AST:**

```mermaid
graph TD
  n0["proc-exp"]
  n1["identificador f"]
  n0 --> n1
  n2["proc-tipo"]
  n3["int-tipo"]
  n2 -->|parámetro| n3
  n4["int-tipo"]
  n2 -->|retorno| n4
  n0 --> n2
  n5["identificador x"]
  n0 --> n5
  n6["int-tipo"]
  n0 --> n6
  n7["apply-exp"]
  n8["var-exp f"]
  n7 -->|operador| n8
  n9["var-exp x"]
  n7 -->|argumento| n9
  n0 -->|cuerpo| n7
```

**Explicación:** El tipo `(int -> int)` es un `proc-tipo` con la lista de tipos de los parámetros y el tipo de retorno. La aplicación exige que `f` tenga tipo procedimiento y que `x : int` coincida con su parámetro. El `proc` completo tiene tipo `((int -> int), int -> int)`.

---

### Ejemplo 36 — Tipos de un registro

**Expresión concreta:**

```scheme
record Par { a: ref(int), f: (int, bool -> unit) }
1
```

**AST:**

```mermaid
graph TD
  n0["un-programa"]
  n1["registro-decl Par"]
  n2["identificador a"]
  n1 --> n2
  n3["ref-tipo"]
  n4["int-tipo"]
  n3 --> n4
  n1 --> n3
  n5["identificador f"]
  n1 --> n5
  n6["proc-tipo"]
  n7["int-tipo"]
  n6 -->|parámetro| n7
  n8["bool-tipo"]
  n6 -->|parámetro| n8
  n9["unit-tipo"]
  n6 -->|retorno| n9
  n1 --> n6
  n0 -->|declaración| n1
  n10["lit-exp 1"]
  n0 -->|expresión| n10
```

**Explicación:** Una declaración puede mezclar tipos básicos, referencias y procedimientos. Un campo también puede tener como tipo el nombre de otro registro (`nombre-tipo`); el chequeador comprueba que ese registro esté declarado.

---


---

## 3. Traza de evaluación

**Expresión** (con $\rho_0 = [a = \text{ref}\,0,\ b = \text{ref}\,1]$ y $\sigma = [1, 1]$):

```scheme
atomic begin set a := 2;
             atomic begin set b := 99; abort("la hija falla") end onfail (m) print(m) end;
             set b := +(deref(b), 10) end
onfail (m) print("aqui no deberia entrar") end
```

| Paso | Operación | Almacén | Registro padre | Registro hija |
|---|---|---|---|---|
| 1 | abre padre | [1, 1] | n=2, {} | |
| 2 | set a := 2 | [2, 1] | {0→1} | |
| 3 | abre hija | [2, 1] | {0→1} | n=2, {} |
| 4 | set b := 99 | [2, 99] | {0→1} | {1→1} |
| 5 | abort: revierte hija | [2, 1] | {0→1} | |
| 6 | manejador: print(m) | [2, 1] | {0→1} | |
| 7 | set b := +(deref(b), 10) | [2, 11] | {0→1, 1→1} | |
| 8 | confirma padre | [2, 11] | | |

```mermaid
graph LR
  E1["ρ1: m = string 'la hija falla'"] -->|extiende| E0["ρ0: a = ref 0, b = ref 1"]
  E0 -->|extiende| V[empty-env]
```

---

## 4. Estado del almacén en una transacción

**Programa:**

```text
let saldo = ref(100) in
begin
  atomic
    begin set saldo := -(deref(saldo), 150);
          let copia = ref(deref(saldo)) in abort("fondos insuficientes") end
    end
  onfail (m) -1 end;
  deref(saldo)
end end
```

**Antes de entrar al bloque:**

```mermaid
graph LR
  subgraph almacen_0 [Almacén al entrar]
    c0["0: 100"]
  end
```

**Dentro del bloque, con las escrituras hechas:**

```mermaid
graph LR
  subgraph almacen_1 [Almacén dentro del bloque]
    d0["0: -50"]
    d1["1: -50 (creada adentro)"]
  end
  subgraph diario [Registro de la transacción, n = 1]
    r0["0 → 100"]
  end
  classDef nuevo fill:#fff3cd,stroke:#b8860b;
  class d0,d1 nuevo;
```

**Después de revertir:**

```mermaid
graph LR
  subgraph almacen_2 [Almacén tras revertir]
    e0["0: 100"]
  end
```

**Explicación:** el bloque escribió la celda 0 y creó la celda 1. El registro guardó el 100 y el tamaño de entrada (1). Al revertir, la celda 0 recupera el 100 y la celda 1 desaparece. El programa devuelve 100.

---

## 5. Referencias

- Friedman, D. P., & Wand, M. *Essentials of Programming Languages*, 3.ª ed., MIT Press, 2008. Sección 4.2 (almacén).
- Enunciado del proyecto final TxLang-UV, sección 2.4.
