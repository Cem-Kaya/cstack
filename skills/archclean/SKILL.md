---
name: archclean
description: Trigger this if the user says 'archclean' or 'arch clean'.
---

# Archclean

Audit the architecture for clean structure, single sources of truth, and strong
module boundaries.

Look over the system, module, or diff the user points to. If nothing is named,
start from the current diff and its callers; if there is no diff, inspect the
relevant subsystem and state what you covered.

Evaluate the code directly against these questions:

- **Don't Repeat Yourself:** Are constants, rules, and behaviors defined once in
  the module that owns them, or duplicated across files and callers? Separate
  real duplicated rules from similar code that changes for independent reasons.
- **Declarative over procedural:** Are constants, mappings, states, and
  behaviors represented declaratively in a single place, or scattered across
  procedural branches and multiple pieces of procedure? Only prefer a
  declarative structure when it makes the rule clearer and easier to change.
- **Resistant to band-aid patches:** When the next bug or requirement shows up,
  does the design make the clean fix obvious, or does it tempt one-off patches
  that proliferate complexity and special cases?
- **Module barriers:** Do callers go through clean module interfaces, or are
  fixes and features reaching past module boundaries, mutating internals, or
  working around invariants?

Keep bare `archclean` read-only. Inspect the code and report what you find.

For each real finding, cite the file and line, explain what drifts or breaks on
the next change, and propose the smallest structural fix at the owning boundary.
Lead with a clear verdict. If the architecture is already clean, say so. Do not
invent issues or abstractions just to have something to report.

If the user asks to fix or clean up what you find (for example `archclean fix`),
make only the minimal changes that consolidate duplicated rules, replace
scattered procedure with a single declarative definition, or restore a bypassed
module boundary. Verify existing behavior and run relevant checks after your
edits.

Do not let cleanup turn into a rewrite or result in scope creep. It is your job
to fight to keep scope limited.
