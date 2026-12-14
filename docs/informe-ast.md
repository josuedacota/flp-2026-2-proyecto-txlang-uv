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

```bnf
<expresion> ::= "ref" "(" <expresion> ")"                ref-exp(e)
            ::= "deref" "(" <expresion> ")"              deref-exp(e)
            ::= "set" <expresion> ":=" <expresion>       set-exp(e1, e2)
            ::= "atomic" <expresion> "onfail" "(" <identificador> ")" <expresion> "end"
                                                         atomic-exp(cuerpo, id, manejador)
            ::= "abort" "(" <expresion> ")"              abort-exp(e)
```

{{Parte 2 (Juan Diego): resto de la gramática y especificación léxica.}}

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

{{Parte 2 (Juan Diego): 3 ejemplos por cada uno de los demás puntos del proyecto.}}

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
