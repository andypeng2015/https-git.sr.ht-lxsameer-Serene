// LSC --- lxsameer's Serene Compiler.
// Implementation-level details, kept out of the language specification: the
// specification describes Serene's design, while these notes describe how the
// compiler realises it.

#set page(paper: "a4", margin: auto)
#set heading(numbering: "1.")

= Implementation Considerations

== JIT Compilation

During type checking, expressions can be JIT-compiled for fast normalization:
- Compile $e$ to native code
- Execute to get normal form
- Reify back to term representation

== Closure Representation

At runtime, closures capture their environment:

```
Closure = {
  code: Function,
  env: Environment
}
```

== Pattern Matching Compilation

Pattern matches compile to decision trees:
1. Test constructor tags
2. Branch to appropriate case
3. Extract fields
4. Bind pattern variables
