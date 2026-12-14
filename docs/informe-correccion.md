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

{{Parte 2 (Juan Diego): value-of del núcleo, primitivas, registros y chequeador de tipos, una subsección por función.}}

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

{{Parte 2 (Juan Diego): paso por referencia contrastado con paso por valor, y solidez del chequeador.}}

---

## 4. Referencias

- Friedman, D. P., & Wand, M. *Essentials of Programming Languages*, 3.ª ed., MIT Press, 2008. Sección 4.2.
- Enunciado del proyecto final TxLang-UV, secciones 2.3 y 2.4.
