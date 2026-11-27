---
title: Closures, Scope & Tail Calls
subtitle: The Lambda Papers (1975–1978)
description: How Guy Steele and Gerald Sussman invented Scheme, resolved the Funarg problem with lexical closures, proved that tail calls are GOTOs with arguments, and uncovered continuation-passing style.
tags: Scheme, closures, lexical scope, tail call optimization, CPS, Lambda Papers
era: 1975--1978
languages: Scheme, Racket, Elixir
status: finished
difficulty: foundational
dropcap: true
---

::: epigraph
In short, we have demonstrated that `LAMBDA` is indeed the ultimate imperative, the ultimate declarative, and the ultimate `GOTO`.
— Guy L. Steele Jr., *Debunking the "Expensive Procedure Call" Myth* (1977)
:::

::: abstract
Early Lisps used **dynamic scoping**: a free variable inside a function was looked up in the *caller's* environment rather than the environment where the function was written. In 1975, Gerald Sussman and Guy Steele built **Scheme** to experiment with Carl Hewitt's Actor model and discovered that actors and lexically scoped closures were identical. Along the way, they proved that a tail-recursive function call requires zero stack growth—turning recursion into iteration without mutable loop variables.
:::

## The Funarg Problem and Lexical Closures

Suppose you write a function `make-adder` that takes a number `n` and returns a new function that adds `n` to its argument:

```scheme
(define (make-adder n)
  (lambda (x) (+ x n)))

(define add10 (make-adder 10))
(let ((n 999))
  (add10 5)) ; What should this return: 15 or 1004?
```

Under **dynamic scoping** (used in Lisp 1.5 and Emacs Lisp for decades), `add10` looks up `n` on the active call stack and finds `999`, returning `1004`! Worse, returning a function that refers to a local variable `n` whose stack frame has already popped causes a dangling reference—historically called the **upward funarg problem**.

The solution, first formalized by Peter Landin (1964) and made central by Scheme (1975), is the **lexical closure**: a runtime pair $\langle \lambda x.\, e, \; \rho \rangle$ consisting of the function's code *and* a pointer to the lexical environment $\rho$ active at the moment the `lambda` was evaluated.

In Elixir, closures behave identically:

```elixir caption="Lexical closures in Elixir"
make_adder = fn n ->
  fn x -> x + n end
end

add10 = make_adder.(10)
n = 999
add10.(5) # => 15 (captures n = 10 lexically)
```

---

## Tail Calls Are Jumps with Arguments

Why did 1970s programmers believe recursion was slower than `for` loops? Because naive compilers pushed a new stack frame for *every* procedure call, even when the caller had nothing left to do after the callee returned.

Consider two implementations of factorial:

```scheme caption="Stack-growing vs. tail-recursive factorial"
;; NOT tail-recursive: multiplication (* n ...) waits on the stack
(define (fact-rec n)
  (if (= n 0) 1 (* n (fact-rec (- n 1)))))

;; Tail-recursive: the recursive call IS the final answer
(define (fact-iter n acc)
  (if (= n 0) acc (fact-iter (- n 1) (* n acc))))
```

In `fact-iter`, the call `(fact-iter (- n 1) (* n acc))` is in **tail position**: its return value is immediately returned by the enclosing function with no pending work. Therefore, the runtime does not need to push a new stack frame; it simply overwrites the current arguments and jumps to the start of `fact-iter`—executing in $O(1)$ stack space!

Both Scheme/Racket and Elixir (on the BEAM virtual machine) guarantee **Proper Tail Call Optimization (TCO)**. That is why an Elixir server process can run an infinite `receive` loop for years without ever overflowing its stack.

::: collapse "Formal Definition of Tail Position"
An expression $e$ is in tail position with respect to a enclosing body $B$ if:
- $e$ is $B$ itself.
- If $(\texttt{if}\; p\; c\; a)$ is in tail position, then $c$ and $a$ are in tail position (but $p$ is *not*).
- If $(\texttt{begin}\; e_1 \dots e_k)$ is in tail position, then $e_k$ is in tail position (but $e_1 \dots e_{k-1}$ are *not*).
- Arguments to a procedure call $(f\; a_1 \dots a_k)$ are *never* in tail position.
:::

---

## Continuation-Passing Style (CPS)

What if a computation is *not* naturally tail-recursive, like traversing a binary tree? You can make *any* program tail-recursive by reifying "what to do next" as an explicit function argument $k$, called a **continuation**:

$$f(x) \quad \longmapsto \quad f_{\text{cps}}(x, k)$$

Instead of returning a value $v$, $f_{\text{cps}}$ invokes $k(v)$ in tail position:

```scheme caption="Factorial in Continuation-Passing Style"
(define (fact-cps n k)
  (if (= n 0)
      (k 1)
      (fact-cps (- n 1) (lambda (v) (k (* n v))))))

(fact-cps 5 (lambda (ans) ans)) ; => 120
```

Notice what just happened: the implicit call stack moved into heap-allocated closures (`lambda (v) ...`). Every call is now a tail call. And once "the rest of the computation" is a first-class value $k$, you can call it zero times (exceptions), once (normal return), or *multiple times* (backtracking and algebraic effects—which we will build in Chapter 8!).

::: exercise tail-recursive-sum :::
