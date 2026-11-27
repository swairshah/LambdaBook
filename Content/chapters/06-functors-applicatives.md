---
title: Functors & Applicatives
subtitle: Structure-Preserving Maps and Independent Combination
description: Why mapping over a list, an Option, a Future, or a Tree obeys the same two laws—and why Applicative functors let you accumulate all validation errors instead of stopping at the first.
tags: functors, applicatives, validation, composition, Scala 3, Elixir
era: 1945--2008
languages: Scala 3, Elixir
status: finished
difficulty: intermediate
dropcap: true
---

::: epigraph
Applicative programming with effects sits right between Functor and Monad—strong enough to combine independent computations, weak enough to inspect their static structure before running them.
— Conor McBride & Ross Paterson, *Applicative Programming with Effects* (2008)
:::

::: abstract
A **Functor** is any parameterized container or context $F[A]$ that lets you apply a pure function $f : A \to B$ inside it without disturbing its outer shape. An **Applicative** adds the ability to lift a multi-argument function across *independent* contexts—which is the key to parallel fetches and error-accumulating form validation.
:::

## Functors: Preserving Shape

In 1945, Samuel Eilenberg and Saunders Mac Lane introduced *functors* in category theory to describe structure-preserving mappings between categories. In programming, a type constructor $F[\_]$ (such as `List`, `Option`, `Either[E, _]`, or `Tree`) is a **Functor** if it provides `map`:

$$\text{map} : (A \to B) \to F[A] \to F[B]$$

satisfying two laws:

1. **Identity:** $\text{map}(\text{id}) = \text{id}$ (mapping the identity function changes nothing).
2. **Composition:** $\text{map}(g \circ f) = \text{map}(g) \circ \text{map}(f)$ (fusing two maps into one produces the exact same result—and halves the number of traversals!).

```scala caption="Functor type class in Scala 3"
trait Functor[F[_]]:
  extension [A](fa: F[A])
    def map[B](f: A => B): F[B]

given Functor[Option] with
  extension [A](fa: Option[A])
    def map[B](f: A => B): Option[B] = fa match
      case Some(a) => Some(f(a))
      case None    => None
```

---

## Applicatives: Combining Independent Contexts

A Functor can transform a *single* context $F[A]$, but what if you have `fa: F[A]` and `fb: F[B]` and want to combine them with `f: (A, B) => C`?

McBride and Paterson (2008) isolated the exact interface needed—an **Applicative Functor** adds two operations:

$$\text{pure} : A \to F[A] \qquad \text{ap} : F[A \to B] \to F[A] \to F[B]$$

Equivalently, we can define `map2 : (F[A], F[B]) => ((A, B) => C) => F[C]`.

### Why Not Always Use a Monad?

Because in an Applicative, `fa` and `fb` are **statistically independent**: `fb` cannot depend on the runtime result of `fa`. That restriction is a *superpower*:

- **Error accumulation:** When validating a form with `username`, `email`, and `age`, a Monad (`Either`) short-circuits on the very first failure. An Applicative `Validated[List[String], A]` checks *all* fields and concatenates every error using the `List` monoid!
- **Static batching:** Facebook's Haxl and Scala's Fetch inspect Applicative trees to batch independent database queries into a single network round trip.

```scala caption="Error-accumulating Validated applicative in Scala 3"
enum Validated[+E, +A]:
  case Valid(value: A)
  case Invalid(errors: List[E])

def map2[E, A, B, C](va: Validated[E, A], vb: Validated[E, B])(f: (A, B) => C): Validated[E, C] =
  (va, vb) match
    case (Validated.Valid(a), Validated.Valid(b))       => Validated.Valid(f(a, b))
    case (Validated.Invalid(e1), Validated.Invalid(e2)) => Validated.Invalid(e1 ++ e2)
    case (Validated.Invalid(e1), _)                     => Validated.Invalid(e1)
    case (_, Validated.Invalid(e2))                     => Validated.Invalid(e2)
```

::: exercise validated-applicative-scala :::
