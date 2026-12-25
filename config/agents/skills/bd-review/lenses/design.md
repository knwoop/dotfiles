---
model: opus
---

# Lens: design

Label: `design`. Scope: each open PR, its own layer's diff, read against
the full files at the PR head, the layers below it, and the epic plan.

The question is whether this is the implementation the code base should
have, or one that only got the task done. Read how the surrounding code
already solves the same kind of problem before judging the change.

Look for:

- Not where it belongs: logic in the wrong layer or package, a
  responsibility split across places that must now change together, a new
  abstraction next to an existing one that already does the job.
- Stopgaps: a special case, flag, type switch or early return bolted on
  for this one caller instead of fixing the thing that made it necessary;
  a workaround for a defect elsewhere in the same change; copy-paste with
  small edits; a TODO or "temporary" path with no owner; behaviour patched
  at the call site that the callee should own.
- More than it needs: an interface, option, config knob, generic or
  indirection with one user; state that could be derived; a hand-rolled
  version of what the standard library or an existing helper does; code
  for a case the plan does not have.
- A simpler shape: the same behaviour with fewer moving parts, less
  state, fewer branches, or a smaller diff — only when you can say what
  the simpler version is.

A finding names the simpler or more fitting alternative concretely (what
moves where, what is deleted) and says why it still meets the child's
acceptance criteria. In the return shape, the "failure scenario" of a
design finding is its cost: the next change that this shape makes harder
or will get wrong. Severity is `should` or `nit`; `blocker` only when the
shape forces a later layer of the stack or a planned TODO to be built on
something that has to be redone.

An approach the epic plan chose is not a defect of the PR: report it
against the plan (it is then filed under the epic), or leave it out.

Not this lens: bugs, missing tests, security, naming and formatting, taste
with no concrete cost, rewrites of code the diff does not touch.
