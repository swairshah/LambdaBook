---
title: Algebraic Data & Pattern Matching
subtitle: Counting Types Like High-School Algebra
description: From Burstall's 1969 structural induction and Hope's pattern matching to Scala 3 enums and Elixir tagged tuples—why sum and product types obey the laws of elementary arithmetic.
tags: ADT, sum types, product types, pattern matching, Scala 3, Elixir
era: 1969--2021
languages: Scala 3, Elixir
status: finished
difficulty: intermediate
dropcap: true
---

::: epigraph
Make illegal states unrepresentable.
— Yaron Minsky (popularizing a principle rooted in ML and Hope)
:::

::: abstract
In 1969, Rod Burstall showed that data structures defined by disjoint alternatives and tuples admit proofs by **structural induction**—and his team at Edinburgh built **Hope** (1980), the first language with algebraic data types and pattern matching. The word *algebraic* is literal: types form a semiring where tuples are multiplication and tagged unions are addition.
:::

## The Arithmetic of Types

Every finite type $A$ has a cardinality $|A|$: the number of distinct inhabitants (values) it can hold.

- The empty type `Nothing` has $|0| = 0$ values.
- The unit type `Unit` has $|1| = 1$ value (`()`).
- `Boolean` has $|2| = 2$ values (`true`, `false`).

Now consider how we build larger types from smaller ones:

1. **Product Types** (tuples, records, `case class`): A pair $(A, B)$ holds *both* an $A$ and a $B$. Its cardinality is the product:
   $$|A \times B| = |A| \cdot |B|$$
2. **Sum Types** (tagged unions, `enum`): A value of $A + B$ holds *either* an $A$ or a $B$, tagged so we know which. Its cardinality is the sum:
   $$|A + B| = |A| + |B|$$
3. **Function Types** ($A \to B$): Every element of $A$ chooses one of $|B|$ outputs, so:
   $$|A \to B| = |B|^{|A|}$$

Even recursive types obey algebra! A linked list of `A` is either empty (`1`) or a pair of an `A` and another list (`A * L`):

$$L = 1 + A \cdot L \implies L = \frac{1}{1 - A} = 1 + A + A^2 + A^3 + \cdots$$

Expanding the geometric series literally enumerates all possible lists: the empty list ($1$), 1-element lists ($A$), 2-element lists ($A^2$), and so on!

---

## Sum Types and Exhaustive Matching in Scala 3

In Scala 3, algebraic data types are expressed concisely with `enum`. Consider a small arithmetic expression tree:

```scala caption="An algebraic expression tree and evaluator in Scala 3"
enum Expr:
  case Lit(value: Int)
  case Add(left: Expr, right: Expr)
  case Mul(left: Expr, right: Expr)

def eval(e: Expr): Int = e match
  case Expr.Lit(v)    => v
  case Expr.Add(l, r) => eval(l) + eval(r)
  case Expr.Mul(l, r) => eval(l) * eval(r)
```

Because `Expr` is a closed sum type, the Scala 3 compiler checks **exhaustiveness**: if you later add `case Neg(inner: Expr)` and forget to handle it in `eval`, the compiler warns you immediately.

---

## Pattern Matching in Elixir

Elixir is dynamically typed, yet it embraces the exact same algebraic discipline through **tagged tuples** (`{:ok, value}`, `{:error, reason}`, `{:add, left, right}`) and multi-clause function heads:

```elixir caption="Structural recursion with pattern-matched function heads in Elixir"
defmodule Expr do
  def eval({:lit, n}), do: n
  def eval({:add, l, r}), do: eval(l) + eval(r)
  def eval({:mul, l, r}), do: eval(l) * eval(r)
end

Expr.eval({:mul, {:add, {:lit, 2}, {:lit, 3}}, {:lit, 4}}) # => 20
```

Notice how Elixir's pattern matching is not just a `switch` statement—it *destructures* arbitrarily nested data and binds variables in one atomic step, with optional guard clauses (`when n > 0`).

::: exercise expr-eval-scala :::

::: exercise expr-eval-elixir :::
