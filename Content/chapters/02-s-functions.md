---
title: S-Expressions & S-Functions
subtitle: McCarthy's 1960 Discovery
description: John McCarthy's landmark paper introduced symbolic expressions, seven primitive S-functions, and a universal eval function that fits on half a page—giving birth to Lisp and homoiconicity.
tags: Lisp, S-expressions, S-functions, McCarthy, meta-circular evaluator, homoiconicity
era: 1958--1962
languages: Scheme, Racket
status: finished
difficulty: foundational
dropcap: true
---

::: epigraph
Another way to show that LISP was neater than Turing machines was to write a universal LISP function and show that it is briefer and more comprehensible than the description of a universal Turing machine.
— John McCarthy, *History of LISP* (1978)
:::

::: abstract
In April 1960, John McCarthy published *Recursive Functions of Symbolic Expressions and Their Computation by Machine, Part I*. He had set out to design a mathematical notation for list processing—**M-expressions** operating on **S-expressions**—and accidentally discovered something far deeper: when programs are represented as S-expressions themselves, a complete interpreter for the language can be written in seven elementary **S-functions**.
:::

Church's $\lambda$-calculus proved that functions suffice for computation, but encoding lists and trees as nested lambdas was impractical for building real AI programs in 1958. John McCarthy at MIT needed a language for symbolic reasoning—differentiating algebraic expressions, proving theorems, manipulating formulas. He defined a tiny, uniform data structure called the **S-expression** (Symbolic Expression).

## What Is an S-Expression?

An S-expression is defined inductively by just two rules:

1. Every **atomic symbol** (like `A`, `LAMBDA`, `42`, `NIL`) is an S-expression.
2. If $e_1$ and $e_2$ are S-expressions, then the ordered pair $(e_1 \cdot e_2)$ is an S-expression.

Lists are simply right-nested pairs terminated by the empty list `()` (`NIL`):

$$(a \; b \; c) \;\equiv\; (a \cdot (b \cdot (c \cdot \text{NIL})))$$

Because every tree can be built from binary pairs, S-expressions are a **universal representation for syntax trees**. McCarthy initially intended humans to write code in an Algol-like syntax called *M-expressions* (e.g., `car[cons[A; B]]`) and only use S-expressions for data. When his graduate student Steve Russell noticed that `eval` could be hand-compiled directly into IBM 704 machine code, programmers started writing S-expressions directly—and never switched back.[^russell]

[^russell]: McCarthy later recalled: "Steve Russell said, look, why don't I program this `eval`... and I said to him, ho, ho, you're confusing theory with practice, this `eval` is intended for reading, not for computing. But he went ahead and did it." That single afternoon created the first working Lisp interpreter.

---

## McCarthy's Seven Primitive S-Functions

McCarthy defined **S-functions** as partial functions from S-expressions to S-expressions, built from **five elementary operations** plus two special forms (`quote` and `cond`):

| S-Function | Meaning | Example |
|---|---|---|
| `quote` | Returns an expression unevaluated | `(quote (a b))` $\to$ `(a b)` |
| `atom?` | True if argument is an atom (not a pair) | `(atom? 'x)` $\to$ `#t` |
| `eq?` | True if two atoms are identical | `(eq? 'a 'a)` $\to$ `#t` |
| `car` | First element of a pair (*Contents of Address Register*) | `(car '(a b c))` $\to$ `a` |
| `cdr` | Rest of a pair (*Contents of Decrement Register*) | `(cdr '(a b c))` $\to$ `(b c)` |
| `cons` | Constructs a new pair | `(cons 'a '(b c))` $\to$ `(a b c)` |
| `cond` | Conditional branching over `(test result)` pairs | `(cond ((null? x) 0) (else 1))` |

Every other list function—`append`, `reverse`, `map`, `assoc`, `subst`—is defined by structural recursion over these seven primitives. For example, environment lookup (`assoc`) searches a list of `(key . value)` pairs:

```scheme caption="Environment lookup from McCarthy's 1960 paper"
(define (assoc key env)
  (cond ((null? env) '())
        ((eq? (car (car env)) key) (cdr (car env)))
        (else (assoc key (cdr env)))))
```

---

## The Meta-Circular Evaluator: `eval` and `apply`

Here is the moment Alan Kay called *"the Maxwell's equations of software."* Because programs are S-expressions, we can write an S-function `my-eval` that takes *any* quoted expression `e` and an environment `env` and computes its value:

$$\text{eval}(e, \rho) = \begin{cases}
\rho(e) & \text{if } e \text{ is a symbol} \\
v & \text{if } e = (\texttt{quote}\; v) \\
\text{eval}(e_i, \rho) & \text{if } e = (\texttt{cond}\; (p_1\; e_1)\dots) \text{ for first true } p_i \\
\langle \text{closure}, \vec{x}, b, \rho \rangle & \text{if } e = (\texttt{lambda}\; \vec{x}\; b) \\
\text{apply}(\text{eval}(f, \rho), [\text{eval}(a_1, \rho), \dots]) & \text{if } e = (f\; a_1 \dots a_k)
\end{cases}$$

Look at how small the entire evaluator is in Scheme:

```scheme caption="A miniature meta-circular evaluator"
(define (my-eval exp env)
  (cond
    ((number? exp) exp)
    ((eq? exp 'true) #t)
    ((eq? exp 'false) #f)
    ((atom? exp) (assoc exp env))
    ((eq? (car exp) 'quote) (cadr exp))
    ((eq? (car exp) 'if)
     (if (my-eval (cadr exp) env)
         (my-eval (caddr exp) env)
         (my-eval (car (cdr (cdr (cdr exp)))) env)))
    ((eq? (car exp) 'lambda)
     (list 'closure (cadr exp) (caddr exp) env))
    (else
     (my-apply (my-eval (car exp) env)
               (map (lambda (arg) (my-eval arg env)) (cdr exp))))))
```

::: note "Homoiconicity and Macros"
Because code and data share the exact same S-expression representation (**homoiconicity**), a program can transform another program's syntax tree before `eval` ever sees it. In Racket, this evolved into hygienic syntax-object macros (`define-syntax`); in Elixir, the same idea reappears as `quote`/`unquote` ASTs!
:::

::: exercise s-function-eval :::
