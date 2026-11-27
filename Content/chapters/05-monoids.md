---
title: Semigroups & Monoids
subtitle: The Algebra of Aggregation and Parallelism
description: Why two simple axioms—associativity and an identity element—underpin parallel reductions, MapReduce, streaming analytics, and conflict-free replicated data types.
tags: monoids, semigroups, associativity, parallelism, homomorphisms, Scala 3, Elixir
era: 1950--2026
languages: Scala 3, Elixir
status: finished
difficulty: intermediate
dropcap: true
---

::: epigraph
A monoid is a design pattern so general that once you recognize it, you see it everywhere—and every time you see it, you get parallelism, incremental updates, and composition for free.
— Folklore of algebraic programming
:::

::: abstract
What do integer addition, string concatenation, boolean `and`, matrix multiplication, and merging two JSON logs have in common? They are all **monoids**: a set equipped with an associative binary operation and a neutral identity element. That two-axiom contract is precisely what lets you split a billion-element computation across a thousand cores and combine the partial answers in any grouping.
:::

## The Two Axioms

A **semigroup** $(S, \bullet)$ is a set $S$ together with a binary operation $\bullet : S \times S \to S$ that is **associative**:

$$(a \bullet b) \bullet c = a \bullet (b \bullet c) \quad \forall a, b, c \in S$$

A **monoid** $(M, \bullet, e)$ is a semigroup that also possesses an **identity element** $e \in M$:

$$e \bullet a = a = a \bullet e \quad \forall a \in M$$

Note that a monoid does *not* have to be commutative! String concatenation (`"ab" + "c" == "a" + "bc"`, identity `""`) is associative but `"a" + "b" != "b" + "a"`.

| Set $M$ | Operation $\bullet$ | Identity $e$ | Commutative? |
|---|---|---|---|
| $\mathbb{Z}$ | $+$ | $0$ | Yes |
| $\mathbb{Z}$ | $\times$ | $1$ | Yes |
| $\text{String}$ | concatenation | `""` | No |
| $\text{List}[A]$ | `++` | `Nil` | No |
| $\text{Map}[K, V]$ (where $V$ is a Monoid) | merge values with $\bullet_V$ | `{}` | If $V$ is |
| Endofunctions $A \to A$ | composition $\circ$ | $\text{id}$ | No |

---

## Why Associativity Unlocks Parallelism

Consider folding a sequence $x_1, x_2, x_3, x_4$ from left to right:

$$(((e \bullet x_1) \bullet x_2) \bullet x_3) \bullet x_4$$

This sequential dependency chain takes $O(n)$ depth. Because $\bullet$ is associative, we are legally permitted to **re-parenthesize** the expression into a balanced binary tree:

$$(x_1 \bullet x_2) \bullet (x_3 \bullet x_4)$$

The two halves can now run on separate CPU cores—or separate machines in a cluster—and the identity element $e$ guarantees that even an empty shard has a well-defined result! This is the exact mathematical engine behind Google's MapReduce, Spark's `aggregate`, and Twitter's Algebird.[^steele]

[^steele]: Guy Steele gave a famous ICFP 2009 talk, *Organizing Functional Code for Parallel Execution; or, foldl and foldr Considered Slightly Harmful*, arguing that associative `foldMap` over monoids should replace sequential `foldl` whenever parallelism matters.

### Monoid Homomorphisms

A function $h : M \to N$ between two monoids is a **monoid homomorphism** if it preserves structure:

$$h(a \bullet_M b) = h(a) \bullet_N h(b) \qquad \text{and} \qquad h(e_M) = e_N$$

For example, `length : List[A] -> (Int, +, 0)` is a monoid homomorphism: `length(xs ++ ys) == length(xs) + length(ys)` and `length([]) == 0`. Whenever a statistic can be phrased as a monoid homomorphism (like computing mean and variance via Welford's/Chan's parallel monoid `(count, sum, sumSq)`), it can be computed in a single streaming pass or in parallel!

---

## Encoding Monoids in Scala 3 and Elixir

In Scala 3, `trait` + `given`/`using` lets us attach a `Monoid` instance to any type without modifying the type itself—and even derive a `Monoid[(A, B)]` automatically whenever `A` and `B` are monoids:

```scala caption="Composable Monoids with Scala 3 given instances"
trait Monoid[A]:
  def empty: A
  def combine(x: A, y: A): A

given Monoid[Int] with
  def empty = 0
  def combine(x: Int, y: Int) = x + y

given pairMonoid[A, B](using ma: Monoid[A], mb: Monoid[B]): Monoid[(A, B)] with
  def empty = (ma.empty, mb.empty)
  def combine(x: (A, B), y: (A, B)) =
    (ma.combine(x._1, y._1), mb.combine(x._2, y._2))

def foldMap[A, B](xs: List[A])(f: A => B)(using m: Monoid[B]): B =
  xs.foldLeft(m.empty)((acc, a) => m.combine(acc, f(a)))
```

In Elixir, we can model monoids either via a `defprotocol` or as explicit module/struct algebras, making the choice of monoid (e.g., sum vs. product on integers) crystal clear:

```elixir caption="Parallel-friendly fold_map in Elixir"
defmodule Monoid do
  def fold_map(enum, empty, combine, f) do
    Enum.reduce(enum, empty, fn x, acc -> combine.(acc, f.(x)) end)
  end
end

# Compute (count, sum) in a single pass using the product monoid
Monoid.fold_map([10, 20, 30], {0, 0}, fn {c1, s1}, {c2, s2} -> {c1 + c2, s1 + s2} end, &{1, &1})
# => {3, 60}
```

::: exercise monoid-stats-scala :::

::: exercise monoid-map-merge-elixir :::
