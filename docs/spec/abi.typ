= ABI Specification (Implementation specific)

TL;DR: #link("https://llvm.org/docs/LangRef.html#calling-conventions")[FastCC] is the choice of calling convention for Serene.

== Overview

This document defines the *Application Binary Interface (ABI)* between
the Serene runtime, its JIT compiler, and AOT-compiled modules.
It establishes calling conventions, function signatures, and interop
rules to ensure consistency across JIT, AOT, and FFI contexts.

== 1. Core Concepts

- *Word size:* 64-bit (even on 32-bit targets such as WASI32)
- *Value representation:* 64-bit tagged word (`uint64_t`)
- *Opaque context:* All functions receive a pointer to `Ctx`, which holds
  heap, GC, symbol table, and runtime state.

== 2. Function Signatures

All Serene functions compiled to LLVM IR use the following uniform
signature:

```llvm
  %Value @fn(%Ctx* %ctx, %Value* %argv, i32 %argc)
```

#table(
  columns: (auto, auto, auto),
  inset: 8pt,
  align: left,
  table.header([*Argument*], [*Type*], [*Description*]),
  [`%ctx`], [`%Ctx*`], [Pointer to runtime context],
  [`%argv`], [`%Value*`], [Pointer to argument array],
  [`%argc`], [`i32`], [Number of arguments],
  [return], [`%Value`], [Tagged return value],
)

== 3. Calling Conventions

#table(
  columns: (auto, auto, auto),
  inset: 8pt,
  align: left,
  table.header([*Category*], [*Convention*], [*Purpose*]),
  [Internal functions], [`fastcc`], [Enables `musttail` tail calls, register-passing, and uniform frames.],
  [FFI functions], [`ccc` (C default)], [Interop with C and system libraries.],
  [Cold paths], [`coldcc`], [Optional, for rare error or slow paths.],
)

== 4. Tail Call Rules

- Use `musttail` for calls in syntactic tail position.
- Caller and callee must share the *exact* signature and calling convention.
- The tail call must be immediately followed by `ret` of its result.

Example:

```llvm
  musttail call fastcc i64 @callee(%Ctx* %ctx, %Value* %argv, i32 %argc)
  ret i64 %retval
```

== 5. Error Semantics

- No C++ exceptions may cross the ABI boundary.
- Errors are signalled either by:
  1. Returning a tagged error `Value`, or
  2. Calling `lsc_raise(Ctx*, const char*)` (C-ABI, noreturn).

== 6. FFI Boundary

Two canonical shapes:

=== Lisp $arrow.r$ C

C-ABI function:

```c
Value lsc_c_function(Ctx* ctx, Value* argv, uint32_t argc);
```

Used to wrap standard C functions. The runtime handles boxing/unboxing.

=== C $arrow.r$ Lisp

C-ABI trampoline:

```c
Value lsc_apply_c(Ctx* ctx, Value fun, Value* argv, uint32_t argc);
```

This applies a Lisp closure from C, calling its `fastcc` code pointer internally.

== 7. Data Layout

- Target triple and data layout are inherited from LLVM JIT configuration.
- All heap objects are 8-byte aligned; low 3 bits are free for tagging.
- `Value` = `uint64_t` with tagging as per runtime specification.

== 8. Tail-Call Verification Test

Implement and run a simple function to confirm `musttail` works correctly:

```lisp
(defun loop (n)
  (if (= n 0)
      0
      (loop (- n 1))))
```

The generated IR should not grow stack depth for large `n`.

== 9. Frozen Decisions

#table(
  columns: (auto, auto),
  inset: 8pt,
  align: left,
  table.header([*Aspect*], [*Value*]),
  [Internal signature], [`(Ctx*, Value*, u32) -> Value`],
  [Internal CC], [`fastcc`],
  [Value type], [`uint64_t` (tagged)],
  [Error rule], [`lsc_raise` or tagged error object],
  [FFI rule], [`C ABI` for all foreign calls/entries],
  [Tail call discipline], [`musttail` when types/CC match],
  [Exception model], [Non-throwing, explicit error returns],
)

== 10. Example in C

```c
typedef uint64_t Value;
typedef struct Ctx Ctx;
typedef Value (*LscFn)(Ctx*, Value*, uint32_t); // internal (fastcc in IR)

Value lsc_apply_c(Ctx* ctx, Value fun, Value* argv, uint32_t argc);
__attribute__((noreturn)) void lsc_raise(Ctx*, const char* msg);
```
