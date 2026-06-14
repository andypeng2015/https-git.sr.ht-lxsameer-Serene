+++
title = "Multi-threaded fiber scheduler"
date = 2026-06-13
+++

The runtime now has an M:N, work-stealing fiber scheduler: stackful,
cooperative fibers multiplexed across OS-thread workers, each with its own local
run queue and work stealing between them. See the [runtime API](/runtime/) and
the [language report](/serene-report.pdf) for details.
