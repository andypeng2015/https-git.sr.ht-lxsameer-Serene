# Stage-0 interpreter/compiler
This is the first implementation of the Serene language. The goal of `lscz` (Lxsameer's Serene Compiler - zero) program is
to compile Serene code, to C. We compile `lscz` to webassembly, and commit the `wasm` file to the git repo. This way, we can
bootstrap Serene at any given time and commit with the included `lscz`.

To bootstrap the Serene compiler, we need a first working stage-0 compiler, to compile the rest of the compiler. This Go implementation
will become redundant later on, since Serene would be able to compile itself to webassembly. So code-wise, the goal is to get
to the finish line as soon as possible and use serene to generate stage0. So, we can cut corners. Don't expect best practices
in this dir. :D
