---
name: textlint
description: Lint Japanese or English prose (Markdown drafts, articles, book chapters, docs) with textlint and the @mizchi/textlint-rule-preset-human presets, which flag stock phrasing — progress narration, template closings, empty emphasis, clustered negation frames — and, in the diagnostics presets, uniform paragraph and section shape, low material density, and flat event logs. Runs from a pinned toolchain kept in a cache directory, so nothing is installed into the project. Trigger on "/textlint", "lint this draft", "run textlint", "check this article for stock phrases", or after writing or revising a prose document the user will publish.
---

# textlint

Lints prose with [textlint](https://github.com/textlint/textlint) and
[@mizchi/textlint-rule-preset-human](https://github.com/mizchi/textlint-rule-preset-human).
The preset does not decide whether a text was written by a person or a model.
It reports surface patterns and structural uniformity, and what to do about
each one is a writing decision.

## Run

```bash
~/.agents/skills/textlint/scripts/textlint.sh [--preset NAME] [textlint options] FILE...
```

`--preset` comes first when given. Everything after it goes to textlint
unchanged (`--format json`, `--fix`, globs in quotes).

| Preset | Text | Use |
|---|---|---|
| `ja-cleanup` (default) | Japanese | Low false-positive surface rules. Findings are meant to be fixed. |
| `ja-diagnostics` | Japanese | `ja-cleanup` plus paragraph shape, sentence and section length variation, material density, flat-log checks. Advisory. |
| `ja-mizchi` | Japanese | Personal tech-blog voice: drops rules that misfire on one-sentence paragraphs and uneven sections. |
| `ja-pulp` | Japanese | Narratives, diaries, experiment logs: strict on flat logs, permissive on hyperbole. |
| `en-cleanup` | English | Surface boilerplate, empty intensifiers, corporate verbs. Findings are meant to be fixed. |
| `en-diagnostics` | English | `en-cleanup` plus paragraph shape, sentence variation, voice, material density. Advisory. |

Pick the preset from the language of the file and what was asked. A check
before publishing is `*-cleanup`. A review of how the draft reads is
`*-diagnostics`. Use `ja-mizchi` or `ja-pulp` only when the user names that
voice or the text is plainly that genre. Lint a mixed-language set in one run
per language.

The first run installs the pinned versions from this skill's `package.json`
and `package-lock.json` into `${XDG_CACHE_HOME:-~/.cache}/agent-skills/textlint`
(a few seconds, needs the network), and later runs reuse it. The script reads
no `.textlintrc` from the project. Exit status is 0 when clean, 1 when there
are findings, 2 when textlint or the script itself failed.

If the project has its own textlint setup (a `.textlintrc*` file and textlint
in its dependencies), run the project's own command for the project's rules,
and use this script only for the preset on top of it.

## Reading the output

Each line is `line:column  severity  [rule-case] message  rule-id`. Every
finding is reported as `error`, in the diagnostics presets too, so severity
says nothing about importance. Tell them apart by kind:

- **Located findings** point at a phrase on its own line and column.
- **Document-level findings** are reported at `1:1` and carry a measurement
  against a threshold (a ratio of one-sentence paragraphs, numbers and proper
  nouns per thousand characters). They describe the whole file.

Expect false positives where the text quotes a bad phrase on purpose: a style
guide listing phrases to avoid, a code block's surrounding commentary, a
quotation. Leave those alone and say so.

## Acting on findings

1. **Report first.** Give the count per rule and the findings that matter,
   with their lines. When the user only asked for a lint, stop there.
2. **Fix located findings by rewriting the sentence, when asked to fix.**
   Delete the phrase if the sentence loses nothing, or replace it with the
   concrete thing it stood in for: the number, the name, the reason. Swapping
   in a synonym that the rule does not know leaves the problem in place and
   only hides it from the linter.
3. **Do not rewrite to move a document-level number.** Splitting paragraphs
   or sprinkling figures to clear a threshold makes the text worse while the
   lint goes quiet. Report the measurement and what it suggests about the
   draft (few concrete facts, every section the same length), and let the
   user decide. If they ask for changes, add real material or cut, and say
   when the material has to come from them.
4. **Use `--fix` only when the user asked for fixes to be applied.** Only a
   few rules have an autofix (a corporate verb to its plain form, for one).
   It edits the file in place.
5. **Re-run after editing** and report what is left and why it was left.

For Japanese text, write the replacements under the `japanese-tech-writing`
skill's rules when that skill is available.

## Updating the pinned versions

Edit the versions in this skill's `package.json`, then regenerate the lockfile
in the skill directory, which creates no `node_modules`:

```bash
npm install --package-lock-only --ignore-scripts
```

The next run of the script sees the changed lockfile and reinstalls.
