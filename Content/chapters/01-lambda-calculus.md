---
title: The Lambda Calculus
subtitle: Computation from Three Rules
description: Alonzo Church's 1936 formal system of anonymous functions—α-conversion, β-reduction, Church encodings of booleans and numerals, and the Y combinator for recursion without names.
tags: lambda calculus, Church, β-reduction, combinators, fixed points
era: 1932--1941
languages: Scheme, Racket
status: finished
difficulty: foundational
dropcap: true
---

::: epigraph
There may, indeed, be other applications of the system than its use as a logic.
— Alonzo Church, *A Set of Postulates for the Foundation of Logic* (1932)
:::

::: abstract
Before there were electronic computers, Alonzo Church constructed a formal language whose only values are single-argument functions. Every data structure—booleans, pairs, natural numbers, even recursion itself—can be encoded purely as functions. Understanding these encodings strips away the illusion that numbers, loops, and conditionals are primitive: they are all just structured function application.
:::

In the early 1930s, Alonzo Church at Princeton was trying to build a foundation for mathematics based not on sets, as Russell and Zermelo had done, but on *functions*. His logical system turned out to be inconsistent (the Kleene–Rosser paradox), but the computational core inside it—the **$\lambda$-calculus**—survived intact. In 1936, Church used it to prove that the *Entscheidungsproblem* (Hilbert's decision problem) has no algorithmic solution, months before Alan Turing published his paper on Turing machines.[^church-turing]

[^church-turing]: Turing proved in an appendix to his 1936 paper *On Computable Numbers* that every $\lambda$-definable function is computable by a Turing machine and vice versa. He subsequently moved to Princeton to complete his PhD under Church.

## Syntax and Reduction

The entire grammar of the untyped $\lambda$-calculus fits on a single line. A term $e$ is one of three things:

$$e ::= x \;\mid\; \lambda x.\, e \;\mid\; e_1 \; e_2$$

Here $x$ is a **variable**, $\lambda x.\, e$ is an **abstraction** (an anonymous function taking parameter $x$ and returning $e$), and $e_1 \; e_2$ is **application** (applying function $e_1$ to argument $e_2$). Application associates to the left ($f \; x \; y$ means $(f \; x) \; y$), and the body of a $\lambda$ extends as far to the right as possible.

Computation happens by a single rewrite rule, **$\beta$-reduction**, which substitutes the argument for the bound parameter:

$$(\lambda x.\, e_1)\; e_2 \;\longrightarrow_\beta\; e_1[x := e_2]$$

To avoid accidental variable capture during substitution, we also permit **$\alpha$-conversion**, which renames bound variables consistently ($\lambda x.\, x \equiv_\alpha \lambda y.\, y$), and **$\eta$-equivalence**, which says two functions are equal if they behave identically on all inputs ($\lambda x.\, f \; x \equiv_\eta f$ when $x$ is not free in $f$).

### Currying: Multi-Argument Functions from Single-Argument Ones

Notice that $\lambda x.\, e$ takes only *one* parameter. How do we represent a two-argument function like addition? By returning another function—a technique discovered by Moses Schönfinkel (1924) and popularized by H. B. Curry:

$$\text{add} = \lambda x.\, \lambda y.\, x + y$$

Applying $\text{add}$ to $3$ yields the function $\lambda y.\, 3 + y$; applying *that* to $4$ yields $7$. In Scheme, we write this directly:

```scheme caption="Curried addition in Scheme"
(define add (lambda (x) (lambda (y) (+ x y))))
((add 3) 4) ; => 7
```

---

## Church Encodings: Data as Behavior

If functions are all we have, how can we represent *true*, *false*, or the number *3*? Church's insight was to identify a value with **the way it is used** (its *eliminator*).

### Booleans as Choice

What does a boolean *do*? It chooses between two alternatives. So we define `TRUE` as the function that takes two arguments and returns the first, and `FALSE` as the function that returns the second:

$$\text{TRUE} = \lambda t.\, \lambda f.\, t \qquad \text{FALSE} = \lambda t.\, \lambda f.\, f$$

Then `IF` is almost embarrassingly simple—it just applies the boolean to the two branches:

$$\text{IF} = \lambda b.\, \lambda t.\, \lambda f.\, b \; t \; f$$

### Church Numerals as Iteration

What does a natural number $n$ *do*? It applies a transformation $f$ to a starting value $x$ exactly $n$ times:

$$\begin{aligned}
c_0 &= \lambda f.\, \lambda x.\, x \\
c_1 &= \lambda f.\, \lambda x.\, f \; x \\
c_2 &= \lambda f.\, \lambda x.\, f \; (f \; x) \\
c_n &= \lambda f.\, \lambda x.\, f^n(x)
\end{aligned}$$

Addition of two Church numerals $m$ and $n$ simply applies $f$ first $n$ times to $x$, then $m$ more times:

$$\text{PLUS} = \lambda m.\, \lambda n.\, \lambda f.\, \lambda x.\, m \; f \; (n \; f \; x)$$

Multiplication is even cleaner—it is just function composition! Applying $f$ $n$ times, and doing *that* $m$ times, applies $f$ exactly $m \cdot n$ times:

$$\text{MULT} = \lambda m.\, \lambda n.\, \lambda f.\, m \; (n \; f)$$

::: collapse "Why does Church multiplication equal composition?"
Expand $(\text{MULT} \; c_2 \; c_3) \; f \; x$:
1. $c_3 \; f = \lambda y.\, f(f(f(y)))$ — a function that applies $f$ three times.
2. $c_2 \; (c_3 \; f) = \lambda x.\, (c_3 \; f)((c_3 \; f)(x))$ — applies "apply $f$ three times" twice.
3. Result: $f(f(f(f(f(f(x)))))) = c_6 \; f \; x$.

This is not a coincidence: the map $n \mapsto c_n$ is a **monoid homomorphism** from $(\mathbb{N}, +, 0)$ to endofunctions under composition, and multiplication is composition of endofunction-transformers. We will return to monoids in Chapter 5.
:::

::: exercise church-numerals :::

---

## Recursion Without Names: The Fixed-Point Combinator

In the pure $\lambda$-calculus, functions have no names—there is no `define` to call yourself by name. Yet we can still write recursive functions! The key is self-application. Consider the famous divergent term $\Omega$:

$$\Omega = (\lambda x.\, x \; x)\; (\lambda x.\, x \; x) \;\longrightarrow_\beta\; (\lambda x.\, x \; x)\; (\lambda x.\, x \; x)$$

$\Omega$ reproduces itself forever. By inserting a function $f$ into the self-replication, Curry constructed the **$Y$ combinator**:

$$Y = \lambda f.\, (\lambda x.\, f \; (x \; x))\; (\lambda x.\, f \; (x \; x))$$

Notice what happens when we $\beta$-reduce $Y \; g$:

$$Y \; g \;\longrightarrow_\beta\; (\lambda x.\, g \; (x \; x))\; (\lambda x.\, g \; (x \; x)) \;\longrightarrow_\beta\; g \; (Y \; g)$$

$Y \; g$ is a **fixed point** of $g$: it hands $g$ a handle to *itself* without ever naming $g$ globally.

### The Applicative-Order Trap (Z Combinator)

In a **call-by-value** language like Scheme, Racket, Elixir, or Scala, evaluating $(x \; x)$ eagerly inside $Y$ loops forever before $f$ ever gets a chance to run! The fix is $\eta$-expansion: wrap $(x \; x)$ in a $\lambda v.$ so it only unfolds when actually called. This gives the **applicative-order fixed-point combinator $Z$**:

$$Z = \lambda f.\, (\lambda x.\, f \; (\lambda v.\, (x \; x) \; v))\; (\lambda x.\, f \; (\lambda v.\, (x \; x) \; v))$$

```scheme caption="Factorial via the Z combinator—zero named recursion"
(define Z
  (lambda (f)
    ((lambda (x) (f (lambda (v) ((x x) v))))
     (lambda (x) (f (lambda (v) ((x x) v)))))))

(define fact
  (Z (lambda (self)
       (lambda (n)
         (if (= n 0) 1 (* n (self (- n 1))))))))

(fact 6) ; => 720
```

::: exercise z-combinator-fib :::
