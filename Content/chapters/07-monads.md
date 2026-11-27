---
title: "Monads: Programmable Semicolons"
subtitle: Moggi (1991) and Wadler (1992)
description: How Eugenio Moggi used Kleisli triples to give semantics to computational effects, how Philip Wadler turned them into a programming pattern, and how Scala 3 for-comprehensions and Elixir with-blocks express them cleanly.
tags: monads, Kleisli, flatMap, Moggi, Wadler, Scala 3, Elixir
era: 1989--1995
languages: Scala 3, Elixir
status: finished
difficulty: intermediate
dropcap: true
---

::: epigraph
To represent a notion of computation, distinguish between values of type $A$ and computations of type $T(A)$.
— Eugenio Moggi, *Notions of Computation and Monads* (1991)
:::

::: abstract
A **Monad** is not a burrito, a box, or a mystical design pattern. It is the answer to one concrete problem: *how do you compose functions of shape $A \to M[B]$ and $B \to M[C]$ when the second step depends on the value produced by the first?* Every monad is literally a custom definition of the semicolon (`;`) that threads an implicit context—failure, state, configuration, or nondeterminism—between steps.
:::

## The Historical Problem: Composing Effectful Functions

Pure functions $f : A \to B$ and $g : B \to C$ compose effortlessly via $(g \circ f)(x) = g(f(x))$.
Now suppose your functions can *fail*, or need *read-only config*, or thread *mutable state*. Their types are no longer $A \to B$, but:

$$f : A \to M[B] \qquad \text{and} \qquad g : B \to M[C]$$

Ordinary composition no longer type-checks because $f$ produces an $M[B]$ while $g$ expects a plain $B$. In 1989–1991, Eugenio Moggi noticed that *every* major computational effect—partiality (`Option`), exceptions (`Either`), mutable state (`S => (A, S)`), environments (`R => A`), nondeterminism (`List`), and continuations—shares the exact same algebraic interface: a **Kleisli triple** $(M, \text{pure}, \text{flatMap})$:

$$\text{pure} : A \to M[A] \qquad \text{flatMap} : M[A] \to (A \to M[B]) \to M[B]$$

With `flatMap`, we define **Kleisli composition** ($>=>$, also called the fish operator):

$$(f \mathbin{>=>} g)(x) = \text{flatMap}(f(x), g)$$

### The Three Monad Laws

They are just the **monoid laws** for Kleisli composition!

1. **Left identity:** $\text{pure} \mathbin{>=>} f = f$
2. **Right identity:** $f \mathbin{>=>} \text{pure} = f$
3. **Associativity:** $(f \mathbin{>=>} g) \mathbin{>=>} h = f \mathbin{>=>} (g \mathbin{>=>} h)$

::: collapse "Why associativity of flatMap matters in practice"
Associativity means you can refactor a nested pipeline—extracting any contiguous block of steps into a helper function—without changing its meaning. If a purported `flatMap` violates associativity, extracting a helper function silently changes program behavior.
:::

---

## State Without Mutation: The State Monad in Scala 3

How do you thread mutable state (like a random-number generator seed or a unique ID counter) through pure functions? You represent a stateful computation as a function `S => (A, S)` that takes the old state and returns a value paired with the *new* state:

```scala caption="The State monad built from scratch in Scala 3"
final case class State[S, +A](run: S => (A, S)):
  def map[B](f: A => B): State[S, B] =
    State(s =>
      val (a, s2) = run(s)
      (f(a), s2)
    )

  def flatMap[B](f: A => State[S, B]): State[S, B] =
    State(s =>
      val (a, s2) = run(s)
      f(a).run(s2)
    )

object State:
  def pure[S, A](a: A): State[S, A] = State(s => (a, s))
  def get[S]: State[S, S] = State(s => (s, s))
  def put[S](s: S): State[S, Unit] = State(_ => ((), s))
```

Scala's `for ... yield` desugars directly into `flatMap` and `map`, giving imperative-looking syntax over pure state transitions!

---

## Monadic Pipelines in Elixir: `with`

Elixir does not have a global `Monad` type class, yet its `with` special form is a first-class monadic bind for `{:ok, value}` / `{:error, reason}` tagged tuples:

```elixir caption="Short-circuiting Either-style composition in Elixir"
defmodule Checkout do
  def parse_int(str) do
    case Integer.parse(str) do
      {n, ""} -> {:ok, n}
      _       -> {:error, :not_an_integer}
    end
  end

  def positive(n) when n > 0, do: {:ok, n}
  def positive(_), do: {:error, :must_be_positive}

  def compute_total(qty_str, price_str) do
    with {:ok, qty}   <- parse_int(qty_str),
         {:ok, qty}   <- positive(qty),
         {:ok, price} <- parse_int(price_str),
         {:ok, price} <- positive(price) do
      {:ok, qty * price}
    end
  end
end
```

If any `<-` clause fails to match `{:ok, _}`, `with` immediately short-circuits and returns the unmatched `{:error, reason}` tuple—the exact semantics of the `Either` monad.

::: exercise state-monad-scala :::

::: exercise elixir-with-pipeline :::
