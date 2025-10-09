#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef uint64_t Value;

typedef struct Heap Heap;
typedef struct SymTable SymTable;
typedef struct JitLink
    JitLink; // optional: helpers to resolve symbols during JIT
typedef struct Gc Gc;

typedef struct Ctx {
  Heap *heap;                // allocator/GC
  SymTable *syms;            // interning
  void *dynlib;              // platform dlopen handle(s) if you support dlopen
  JitLink *jit;              // JIT symbol registration/globals
  Value truev, falsev, nilv; // canonical singletons
  // Error/exception state:
  struct {
    Value tag;
    void *jmp;
  } except; // longjmp/SEH or your own
  // Threading:
  void *tls; // per-thread state if you go MT later
  // Module-level globals (optional simple map):
  void *globals; // name -> Value
} Ctx;

// Bootstrap / teardown
Ctx *lsc_init(void);
void lsc_shutdown(Ctx *);
