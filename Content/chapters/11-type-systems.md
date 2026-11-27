---
title: Types, Polymorphism & Proofs
subtitle: From Church's Simply Typed Calculus to Curry–Howard and Scala 3
description: Why Alonzo Church added types in 1940 to banish paradoxes, how Curry and Howard discovered that types are logical propositions and programs are proofs, and how System F and Scala 3 type classes turn theorems into reusable code.
tags: type theory, Curry-Howard, System F, parametricity, type classes, Scala 3
era: 1940--2026
languages: Scala 3
status: finished
difficulty: advanced
dropcap: true
---

::: epigraph
Propositions as Types is not a metaphor; it is an isomorphism between intuitionistic logic and typed lambda calculi.
— Philip Wadler, *Propositions as Types* (2015)
:::

::: abstract
In 1940, Alonzo Church introduced the **simply typed $\lambda$-calculus** ($\lambda_\to$) to rule out self-application like $\Omega = (\lambda x.\, x\, x)(\lambda x.\, x\, x)$. Astonishingly, the typing rules he wrote down turned out to be identical—symbol for symbol—to Gerhard Gentzen's rules of natural deduction in logic. That discovery, the **Curry–Howard correspondence**, explains why parametric polymorphism gives you "theorems for free" and why Scala 3's `given`/`using` system is literally automated proof search.
:::

## The Simply Typed Lambda Calculus ($\lambda_\to$)

We write $\Gamma \vdash e : \tau$ to mean *"under typing assumptions $\Gamma$, expression $e$ has type $\tau$."* The entire type system has just three inference rules:

$$\frac{x : \tau \in \Gamma}{\Gamma \vdash x : \tau} \quad (\text{Var}) \qquad
\frac{\Gamma, x : \tau_1 \vdash e : \tau_2}{\Gamma \vdash (\lambda x : \tau_1.\, e) : \tau_1 \to \tau_2} \quad (\text{Abs}) \qquad
\frac{\Gamma \vdash e_1 : \tau_1 \to \tau_2 \quad \Gamma \vdash e_2 : \tau_1}{\Gamma \vdash e_1 \; e_2 : \tau_2} \quad (\text{App})$$

Now erase the terms $e$ and read only the types:

- $(\text{Abs})$ is **Implication Introduction**: assuming $A$, if you can prove $B$, then $A \Rightarrow B$.
- $(\text{App})$ is **Modus Ponens**: from $A \Rightarrow B$ and $A$, conclude $B$.

| Programming (Types) | Logic (Propositions) |
|---|---|
| Product type `(A, B)` | Conjunction $A \land B$ |
| Sum type `Either[A, B]` | Disjunction $A \lor B$ |
| Function type `A => B` | Implication $A \Rightarrow B$ |
| `Unit` (1 inhabitant) | Truth $\top$ |
| `Nothing` (0 inhabitants) | Falsity $\bot$ |
| Generic `def f[A](...)` (System F) | Universal quantification $\forall A.\, P(A)$ |

---

## System F and Parametricity ("Theorems for Free")

In 1972 (Jean-Yves Girard) and 1974 (John Reynolds), logicians independently invented **System F**—the polymorphic $\lambda$-calculus—which allows functions to abstract over *types* themselves:

$$\text{id} : \forall A.\, A \to A$$

Because a polymorphic function cannot inspect the concrete representation of $A$, its type severely constrains what it can possibly do. There is only **one** pure total function of type `def f[A](x: A): A`—the identity function! There are only **two** pure functions of type `def f[A](x: A, y: A): A`—return the first or return the second!

---

## Type Classes as Automated Proof Search in Scala 3

In Scala 3, `given` instances are **axioms** and `using` clauses are **proof obligations**. When you write:

```scala caption="Type-level proof search with given/using in Scala 3"
trait Eq[A]:
  def eqv(x: A, y: A): Boolean

given Eq[Int] with
  def eqv(x: Int, y: Int) = x == y

given listEq[A](using eqA: Eq[A]): Eq[List[A]] with
  def eqv(xs: List[A], ys: List[A]) =
    xs.length == ys.length && xs.zip(ys).forall((a, b) => eqA.eqv(a, b))
```

When you ask for `summon[Eq[List[List[Int]]]]`, the Scala 3 compiler runs a backward-chaining Prolog-like proof search: to prove `Eq[List[List[Int]]]`, apply `listEq` twice and discharge the leaf with `Eq[Int]`!

::: exercise scala-typeclass-ord :::
