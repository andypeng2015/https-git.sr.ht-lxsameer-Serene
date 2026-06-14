// Serene Language Specification
// Author: Sameer Rahmani
// Date: March 21, 2025

#import "@preview/curryst:0.6.0": rule, prooftree
#import "@preview/codly:1.3.0": *
#import "@preview/codly-languages:0.1.10": *

#let pubdate = datetime(year: 2025, month: 3, day: 21)
#set document(
    title: "Serene Language Specification",
    author: "Sameer Rahmani",
    date: pubdate,
)

#set page(paper: "a4", margin: auto)
//#set text(font: "TeX Gyre Pagella", size: 11pt)
#set raw(theme: auto)
#set par(
  spacing: 1em,
  first-line-indent: (amount: 1em, all: false),
  leading: 0.65em, // space between lines within a paragraph
  justify: true,
  linebreaks: "optimized", // Knuth-Plass line breaking,
)

#show heading: set block(above: 2em, below: 1em)
#show heading.where(level: 2): set block(above: 2em, below: 1em)
#show heading.where(level: 3): set block(above: 1.5em, below: 0.6em)
#show heading.where(level: 1): it => {
  pagebreak(weak: true)
  v(3cm)                          // drop down the page
    text(size: 1.6em, weight: "bold", it.body)
  v(2cm)
}

#set quote(block: true)

#show heading.where(level: 1): it => pagebreak(weak: true) + it
#show link: set text(fill: black)

#show: codly-init.with()

#codly(
    languages: (
        ..codly-languages,
        clojure: (
            name: "Serene",
            color: rgb("#5e246d"),
        ),
    )
)

#let title-page(title:[], email:[], osid:[], body) = {
  set page(fill: rgb("#5e246d"), margin: (top: 1.5in, rest: 2in))

  text(white, size: 14pt)[

  #line(start: (0%, 0%), end: (8.5in, 0%), stroke: (thickness: 2pt, paint: white))
  #align(horizon + left)[
    #text(size: 24pt, title)\
  ]

    #align(bottom + left)[#pubdate.display()]
    ]

  pagebreak()
  set page(fill: none, margin: auto)
  align(horizon, outline(indent: auto))

  pagebreak()
  body

}

#show: body => title-page(
  title: [Serene Language Report],
  body
)


#let part-counter = counter("part")

#let part-page(title, subtitle: none) = {
    part-counter.step()
    pagebreak()
    v(1fr)
    context align(center)[
        #text(size: 14pt, fill: luma(120))[Part #part-counter.display()]
        #v(0.5em)
        #text(size: 24pt, weight: "bold")[#title]
        #if subtitle != none {
            v(0.5em)
            text(size: 12pt, fill: luma(100))[#subtitle]
        }
    ]
    v(1fr)
    pagebreak()
}

// #v(1fr)
// #align(center)[
//     _To the love of my life,_ \
//     _who always had faith in me,_ \
//     _even when I didn't believe in myself_
// ]
// #v(1fr)

// #pagebreak()

#include "preface.typ"
#part-page("The Language")
#include "principles_and_values.typ"
#include "lang_description.typ"
#part-page("Theory")
#include "theory.typ"
// #include "type_system.typ"
// #include "chapter_4.typ"
// #include "chapter_5.typ"
// #include "macro.typ"
// #include "io_effects.typ"
// #include "ffi.typ"
// #include "abi.typ"
#part-page("lxsameer's Serene Compiler")
 #include "fibers.typ"
