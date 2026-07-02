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

#let title-page(title: [], body) = {
  // Full-bleed, purple-dominant cover with a diagonal gradient for depth.
  set page(
    fill: gradient.linear(
      rgb("#7a3690"), rgb("#5e246d"), rgb("#2e1038"),
      angle: 155deg,
    ),
    margin: 0pt,
  )

  // Soft corner accents (amber + light purple) for a modern, layered feel.
  place(top + right, dx: 110pt, dy: -110pt, circle(radius: 150pt, fill: rgb(255, 179, 0, 30)))
  place(bottom + left, dx: -120pt, dy: 120pt, circle(radius: 170pt, fill: rgb(255, 255, 255, 18)))

  set text(fill: white)
  place(center + horizon, dy: -18pt)[
    #align(center)[
      #image("serene.svg", width: 120pt)
      #v(34pt)
      #text(size: 40pt, weight: 800, fill: white)[#title]
      #v(10pt)
      #text(size: 15pt, weight: "medium", fill: rgb("#ffb300"))[A modern, dependently typed Lisp]
      #v(10pt)
      #line(length: 64pt, stroke: 2pt + rgb(255, 255, 255, 70))
    ]
  ]

  place(bottom + center, dy: -48pt)[
    #text(size: 12pt, fill: rgb("#e0cfe8"))[
      Sameer Rahmani #h(10pt) · #h(10pt) #pubdate.display("[month repr:long] [day], [year]")
    ]
  ]

  // Reset for the table of contents and the body.
  pagebreak()
  set page(fill: none, margin: auto)
  set text(fill: black)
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
#set heading(numbering: "1.")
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
#include "memory_manager.typ"
#include "fibers.typ"
