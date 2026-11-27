---
title: Laziness, Streams & Codata
subtitle: Computing with Infinite Structures
description: Call-by-value vs. call-by-name vs. call-by-need, building memoized thunks in Scheme/Racket, Elixir Streams, Scala LazyLists, and why infinite streams are the dual of finite data.
tags: laziness, streams, codata, thunks, Racket, Elixir, Scala 3
era: 1960--2026
languages: Scheme, Racket, Elixir, Scala 3
status: finished
difficulty: intermediate
dropcap: true
---

::: epigraph
A stream is a delayed list—a promise to compute the next element only when someone asks for it.
— Harold Abelson & Gerald Jay Sussman, *SICP* (1985)
:::

::: abstract
In eager (call-by-value) languages like Scheme, Elixir, and Scala, arguments are evaluated *before* a function runs. That makes performance predictable, but it forbids representing infinite sequences directly. By wrapping the tail of a pair in a zero-argument closure (a **thunk**), we recover on-demand evaluation—unlocking infinite streams, single-pass pipeline fusion, and the mathematical duality between finite *data* and potentially infinite *codata*.
:::

## Three Evaluation Strategies

When evaluating $(\lambda x.\, e_1)\; e_2$, a language runtime has three classical choices:

| Strategy | When is $e_2$ evaluated? | How many times? |
|---|---|---|
| **Call-by-Value (Eager)** | Before entering the body of $\lambda x.\, e_1$ | Once |
| **Call-by-Name** | Each time $x$ is referenced inside $e_1$ | $0, 1, \text{ or many}$ |
| **Call-by-Need (Lazy)** | On the *first* reference to $x$, then memoized | $0 \text{ or } 1$ |

In Scheme and Racket, we can build call-by-need from scratch with a 0-argument closure (`lambda () ...`):

```scheme caption="Infinite streams built from closures in Scheme"
(define (stream-cons head tail-thunk) (cons head tail-thunk))
(define (stream-head s) (car s))
(define (stream-tail s) ((cdr s)))

(define (integers-from n)
  (stream-cons n (lambda () (integers-from (+ n 1)))))

(define (stream-take n s)
  (if (= n 0)
      '()
      (cons (stream-head s) (stream-take (- n 1) (stream-tail s)))))

(stream-take 5 (integers-from 1)) ; => (1 2 3 4 5)
```

---

## Streams in Elixir and `LazyList` in Scala 3

Why do Elixir and Scala both provide lazy stream types even though they are eager languages? **Pipeline fusion.**

When you write `[1..10_000_000] |> Enum.map(...) |> Enum.filter(...) |> Enum.take(5)`, `Enum` allocates two 10-million-element intermediate lists before taking 5 items. Switching `Enum` to `Stream` fuses the entire pipeline into a single pull-based pass that computes only the first 5 matching elements:

```elixir caption="Infinite Fibonacci stream in Elixir"
fibs =
  Stream.unfold({0, 1}, fn {a, b} -> {a, {b, a + b}} end)

fibs |> Enum.take(10)
# => [0, 1, 1, 2, 3, 5, 8, 13, 21, 34]
```

And in Scala 3, `LazyList` memoizes its evaluated prefix (call-by-need), allowing self-referential definitions like the classic Fibonacci recurrence:

```scala caption="Self-referential infinite Fibonacci LazyList in Scala 3"
lazy val fibs: LazyList[BigInt] =
  BigInt(0) #:: BigInt(1) #:: fibs.zip(fibs.tail).map(_ + _)

println(fibs.take(10).toList)
```

::: collapse "Data vs. Codata"
Finite **data** (like `List` or `Tree`) is defined by how it is *constructed* (constructors) and consumed by structural recursion (folds). Potentially infinite **codata** (like `Stream` or an actor process) is defined by how it is *observed* (destructors: `head` and `tail`) and produced by **corecursion** (`unfold`). As long as every step produces a new `head` before recursing into `tail` (*productivity*), a corecursive definition is completely well-founded even though it never terminates!
:::

::: exercise scheme-stream-fib :::
