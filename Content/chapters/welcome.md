---
title: LambdaBook
subtitle: A First-Principles & Historical Workbook on Functional Programming
description: From Church's 1936 calculus and McCarthy's 1960 S-functions to monoids, monads, algebraic effect handlers, and actor processes—built by hand in Scheme, Racket, Elixir, and Scala 3.
tags: functional programming, lambda calculus, S-functions, monoids, effect systems, history
era: 1936--2026
languages: Scheme, Racket, Elixir, Scala 3
status: finished
difficulty: first principles
dropcap: true
---

::: abstract
Most introductions to functional programming treat its ideas as timeless abstractions handed down from category theory, or as a bag of syntax tricks in a single language. This book takes the opposite approach: every concept is introduced in the historical problem that forced someone to invent it, derived from first principles with its mathematics intact, and immediately built in an executable exercise.

We work across three distinct functional traditions—**Scheme & Racket** (the Lisp lineage of S-expressions, closures, and delimited continuations), **Elixir** (the Erlang/BEAM lineage of pattern matching, immutable pipelines, and actor concurrency), and **Scala 3** (the typed algebraic lineage of ADTs, type classes, and direct-style effect capabilities). Each language illuminates a different facet of the same underlying mathematics.
:::

Functional programming did not begin as a software engineering methodology. It began in 1936 as a question in mathematical logic: *what does it mean for a function to be effectively computable?* Alonzo Church answered with a notation of three syntactic rules—variables, abstraction, and application—that turned out to be as expressive as Alan Turing's tape machine. Twenty-four years later, John McCarthy needed a notation to reason about symbolic computation at MIT and discovered that a tiny evaluator over nested pairs, written in seven primitive *S-functions*, could interpret itself.

Over the next six decades, the same impulse—*turn implicit machine conventions into explicit, composable mathematical values*—produced lexical closures, algebraic data types, monoids, monads, algebraic effect handlers, and lightweight actor processes. When you read these ideas in sequence, they stop looking like esoteric vocabulary and start looking like the inevitable architecture of programs that compose.

---

## How This Book Works

Every chapter pairs three things on the same page: historical narrative, formal notation, and runnable exercises. You do not need to leave the book to test an idea.

| Tradition | Languages Used | What It Illuminates |
|---|---|---|
| **Symbolic / Lisp** | Scheme (built-in), Racket | S-expressions, meta-circular `eval`, lexical closures, tail calls, delimited continuations (`shift`/`reset`) |
| **Concurrent / BEAM** | Elixir | Pattern matching, immutable data pipelines, `with` composition, actors and supervision as effects |
| **Algebraic / Typed** | Scala 3 | Sum & product types (`enum`), monoids & type classes (`given`/`using`), monads, capabilities & effect handlers |

::: note "Keyboard & Reading Shortcuts"
Press `j` and `k` to scroll smoothly through a chapter, `⌃j` and `⌃k` (or `⌘[` and `⌘]`) to move between chapters, `⌘<` and `⌘>` for history, `⌘+` / `⌘-` / `⌘0` to scale text, `⌘\` to toggle the sidebar, and `⇧⌘R` to slide open the multi-language REPL beside any page.
:::

## The Curriculum

1. **Part I — Foundations (1936–1978):** The untyped $\lambda$-calculus, McCarthy's S-expressions and S-functions, and Steele & Sussman's discovery that `lambda` is the ultimate control structure.
2. **Part II — Algebraic Structures:** Algebraic data types and pattern matching, semigroups and monoids as the algebra of parallel aggregation, and functors and applicatives.
3. **Part III — Sequencing & Effects:** Moggi and Wadler's monads, Plotkin and Power's algebraic effects and handlers (via Racket continuations and Scala 3 capabilities), and Armstrong's actor processes on the BEAM.
4. **Part IV — Evaluation & Types:** Call-by-need laziness, infinite streams and codata, and the Curry–Howard correspondence from $\lambda_\to$ to System F and Scala 3's type classes.

Begin with Chapter 1, or open the built-in REPL (`⇧⌘R`) and evaluate your first $\lambda$-expression.
