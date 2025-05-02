# Design goals and choices

This is a list of unordered design goals and choices that we made (so far). It will become official with the first release.

* Values in Serene are normal forms
* Serene is eager
* All lisp symbols are constructors
* Serene is dependently typed
* Evaluations == normalizing expressions
* A lisp on top of Pie, Sigma, and identity types.
* Correctness over performance
* Mathematical simplicity (lower information entropy) over idiotic simplicity
* Abstraction, Abstraction, and Abstraction
* Russel's universes are the defaults and Tarski universes should be available
* Constructors and Type constructors should be just functions


## Functions
* Functions are curried by default

### Function parameters
* By default the evaluator pass the arguments as expressions not as values (It's not
  going, to evaluate them). Functions will evaluate

## Lists
* List evaluation rule:
  Evaluate the first element, if it was something callable like a function
  call the function and pass the rest of the element to the function as arguments.
  Evaluator will look at the parameter definition, as long as it does not start with a
  `'` (single quote) it will evaluate the argument, If it starts with a single quote then
  the argument will be passed to the function as it is.

# Yet to verify choices

* Macros vs Fexprs
