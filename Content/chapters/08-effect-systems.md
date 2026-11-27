---
title: Algebraic Effects & Handlers
subtitle: Separating What You Ask For from How It Is Interpreted
description: Why monads do not compose cleanly, how Plotkin & Power (2003) and Plotkin & Pretnar (2009) generalized exception handlers with resumable continuations, and how Racket prompts and Scala 3 capabilities bring direct-style effects to life.
tags: effect systems, algebraic effects, handlers, delimited continuations, Racket, Scala 3
era: 2003--2026
languages: Racket, Scala 3
status: finished
difficulty: advanced
dropcap: true
---

::: epigraph
An effect handler is to an algebraic operation what a `catch` block is to `throw`—except the handler receives the rest of the computation as a resumable function `k`.
— Gordon Plotkin & Matija Pretnar, *Handlers of Algebraic Effects* (2009)
:::

::: abstract
Monads gave functional programming a way to describe effects as values, but they have a notorious flaw: **monads do not compose**. Combining `State`, `Either`, and `Reader` requires stacking fragile monad transformers (`StateT`, `EitherT`) whose order changes semantics. **Algebraic effects and handlers** solve this at the root: a program performs abstract *operations* (`ask()`, `get()`, `fail()`, `choose()`), and an enclosing *handler* intercepts each operation along with its **delimited continuation $k$**, deciding whether to abort, resume once with a value, or resume many times.
:::

## The Composition Problem with Monads

If you have two monads $M_1$ and $M_2$, their composition $M_1[M_2[A]]$ is *not* in general a monad. You cannot write `flatMap` for `Option[List[A]]` and `List[Option[A]]` generically without extra structure (a distributive law). In practice, this forced programmers into deeply nested transformer stacks and noisy `lift` calls.

In 2003, Gordon Plotkin and John Power proposed shifting focus from the *monad* itself to the **algebraic operations** that generate it (like `read`, `write`, `raise`, `flip`). In 2009, Plotkin and Matija Pretnar added **effect handlers**: modular interpreters that give meaning to those operations from the outside.

---

## Delimited Continuations: The Engine Beneath Effect Handlers

How does a handler intercept an operation deep inside a call stack and then *resume* right where the program left off? With **delimited continuations** (`reset` and `shift`, introduced by Olivier Danvy and Andrzej Filinski in 1990).

- `reset` places a **delimiter** (a boundary) on the call stack—this is the scope of an effect handler.
- `shift k body` captures the stack up to the nearest `reset` as a normal function `k`, aborts to the `reset`, and runs `body`.

Consider how simple it is in **Racket** (`racket/control`):

```racket caption="Delimited continuations in Racket: resuming k twice!"
#lang racket
(require racket/control)

;; k is (lambda (v) (* 2 v))
(+ 1 (reset (* 2 (shift k (k (k 5))))))
;; (k 5) = 10, (k 10) = 20, (+ 1 20) = 21
```

Now watch what happens when you invoke `k` on *both* `#t` and `#f`—you get **nondeterministic choice (backtracking)** in three lines of Racket, with zero monad boilerplate!

```racket caption="A nondeterminism effect handler in Racket using shift/reset"
#lang racket
(require racket/control)

(define (amb xs)
  (shift k (append-map k xs)))

(define (run-amb thunk)
  (reset (list (thunk))))

;; Find all pairs (x, y) from {1,2,3} whose sum is 4
(run-amb (lambda ()
  (define x (amb '(1 2 3)))
  (define y (amb '(1 2 3)))
  (if (= (+ x y) 4)
      (list x y)
      (amb '()))))
;; => '((1 3) (2 2) (3 1))
```

Look at that code: `x` and `y` look like ordinary local variables—**direct style**—yet `amb` branches the entire future computation `k` over every element of the list!

---

## Direct-Style Capabilities & Effects in Scala 3

Modern Scala 3 approaches effect systems from the *type-system* side using **context functions** (`Cap ?=> A`) and **capability passing** (pioneered by Martin Odersky's Caprese research, `CanThrow`, and libraries like Ox and Kyo):

$$\text{program} : (\text{Raise}[E],\; \text{State}[S]) \mathbin{?\Rightarrow} A$$

Instead of wrapping return types in `EitherT[State[S, *], E, A]`, a function simply declares the **capabilities** it requires in its context parameters (`using`). Inside the body, you write direct-style code!

```scala caption="Direct-style Raise effect handler using Scala 3 context functions"
import scala.util.boundary, boundary.break

trait Raise[E]:
  def raise(e: E): Nothing

def raise[E](e: E)(using r: Raise[E]): Nothing = r.raise(e)

def handleRaise[E, A](body: Raise[E] ?=> A): Either[E, A] =
  boundary: label ?=>
    given Raise[E] with
      def raise(e: E): Nothing = break(Left(e))
    Right(body)

def safeDiv(a: Int, b: Int)(using Raise[String]): Int =
  if b == 0 then raise("division by zero") else a / b

val res = handleRaise:
  val x = safeDiv(10, 2)
  val y = safeDiv(x, 0)
  x + y
// => Left("division by zero")
```

Notice that `handleRaise` composes effortlessly with any other capability (`using Logger`, `using State[Int]`, `using Raise[DbError]`)—in *any* order, with zero monad transformers!

::: exercise racket-amb-handler :::

::: exercise scala-raise-effect :::
