# LambdaBook

A first-principles and historical macOS workbook on functional programming—from Church's 1936 $\lambda$-calculus and McCarthy's 1960 S-functions to monoids, monads, algebraic effect handlers, actor processes, and type theory—built in **Scheme**, **Racket**, **Elixir**, and **Scala 3**.

## Design

- **Structure & Shortcuts** from SearchBook: parts, numbered chapters with in-chapter section navigation, progress tracking, `j`/`k` scrolling, `⌃j`/`⌃k` and `⌘[`/`⌘]` chapter stepping, `⌘<`/`⌘>` history, `⌘+`/`⌘-`/`⌘0` text scaling, `⌘\` sidebar toggle, and `⇧⌘R` slide-out REPL.
- **Window & Chrome** inspired by Tiro: borderless paper-to-the-edges window, subtle margin sidebar, quiet monochrome pills, no icon clutter.
- **Reading Typography** inspired by Gwern.net: monochrome ink-on-paper serif prose, centered small-caps chapter titles with epistemic metadata, boxed abstracts, opening dropcaps, right-aligned small-caps top headings, uppercase dotted-rule subheadings, collapsible "iceberg" derivations, astronomical section breaks, clickable footnotes, and native LaTeX equation rendering via SwiftMath.
- **Interleaved Exercises & Multi-Language REPL**: every chapter embeds runnable exercises directly in the prose, backed by an instant built-in tail-call-optimized Scheme evaluator plus local Racket, Elixir, and Scala 3 execution.

## Build & Run

```sh
swift test                    # run parser, Scheme evaluator, and content integrity tests
scripts/bundle.sh --run       # build release build/LambdaBook.app and open it
```
