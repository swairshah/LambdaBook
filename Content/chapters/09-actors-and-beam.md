---
title: Processes as Effects
subtitle: The Actor Model, Erlang, and Elixir on the BEAM
description: Carl Hewitt's 1973 Actor model and Joe Armstrong's fault-tolerant Erlang thesis—why isolated heaps, asynchronous message passing, and supervision trees turn concurrency and failure into first-class functional architecture.
tags: actors, BEAM, Elixir, concurrency, GenServer, supervision, Joe Armstrong
era: 1973--2026
languages: Elixir
status: finished
difficulty: intermediate
dropcap: true
---

::: epigraph
If you have a language with pure immutable data and isolated processes that communicate only by copying messages, you don't need locks—and when one process crashes, the rest of the world keeps turning.
— Joe Armstrong, *Making Reliable Distributed Systems in the Presence of Software Errors* (2003)
:::

::: abstract
While the typed functional tradition tamed state and failure inside a single thread using monads and effect handlers, Ericsson's Computer Science Laboratory faced a different crisis in 1986: telephone switches that had to run with **99.9999999% uptime** while handling hundreds of thousands of simultaneous calls. Their answer—Erlang, and later **Elixir** on the BEAM virtual machine—treats **isolated processes** as the fundamental unit of state, concurrency, and error recovery.
:::

## State Without Shared Mutation

How can a purely functional language with immutable data maintain long-lived mutable state (like a shopping cart or a chat room) without `var` or locks?

Recall Chapter 3: **tail recursion**! A BEAM process holds its state as the *argument* to a tail-recursive loop function. To "mutate" state, the process receives a message and tail-calls itself with the *new* immutable state:

```elixir caption="A stateful counter built purely from tail recursion and message passing"
defmodule Counter do
  def start(initial \\ 0) do
    spawn(fn -> loop(initial) end)
  end

  defp loop(count) do
    receive do
      {:inc, n} ->
        loop(count + n)
      {:get, caller} ->
        send(caller, {:count, count})
        loop(count)
      :stop ->
        :ok
    end
  end
end
```

Look closely at what just happened:

1. **No shared memory:** Each process has its own tiny heap (starting at ~2 KB) and its own garbage collector.
2. **Mailbox serialization:** Messages arrive in the process's mailbox and are handled one at a time via pattern matching. Data races are structurally impossible.
3. **Preemptive scheduling:** The BEAM scheduler counts *reductions* (~4,000 function calls per slice) and preempts processes fairly, so one busy loop can never starve a million others.

---

## "Let It Crash" and Supervision Trees

In conventional software, error handling is tangled into every line of business logic (`try/catch` everywhere). Joe Armstrong realized that **you cannot write bug-free code**, and defensive exception catching often leaves corrupted state behind.

Instead, BEAM processes can be **linked** or **monitored**. If a worker process encounters an unexpected state, it simply crashes. Its **Supervisor**—a separate process whose sole job is watching workers—receives the exit signal and restarts the worker from a known-good initial state. Failure recovery becomes a clean, declarative tree structure rather than defensive spaghetti.

::: note "Actors as an Effect System"
Compare Chapter 8 (Algebraic Effects) with Chapter 9 (Actors): sending a message `{:get, self()}` and waiting in `receive` is operationally identical to performing an effect operation and letting another process act as its **handler**!
:::

::: exercise elixir-actor-kv :::
