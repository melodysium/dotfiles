---
name: ai-disclosure-header
description: Adds fixed disclosure lines to the very top of any AI-authored text placed somewhere a human would normally expect human-curated writing — PR descriptions, PR comments, work ticket descriptions, work ticket comments, wiki pages, and similar. One line flags that the visible text itself is AI-generated (always true, since this agent wrote it); one flags how much human involvement went into the underlying work the text describes (a code change, an investigation, research, a design decision, etc); and a usage line reports the model, harness, tokens and estimated cost behind it (computed by a script, usually only on the main body of a change). Consult this whenever drafting or finalizing text on one of these surfaces through this agent, right before writing the rest of the content. Do not skip it for small or opportunistic edits — the header applies regardless of size or surface.
---

# AI disclosure header

Every piece of text this agent writes onto one of the covered surfaces gets two
header lines prepended (plus a third usage line where "Line 3" below says so), above
anything else in the body (summary, description,
comment text, etc). These are disclosure metadata about provenance, not part of
the content itself, so they stay separate from and unaffected by any other style
guidance (e.g. `change-description-style`) applied to the rest of the text.

## Covered surfaces

- PR descriptions
- PR comments
- Work ticket descriptions
- Work ticket comments
- Wiki pages
- GitHub issues, issue comments, and PRs (e.g. upstream open-source contributions)

**Learning (2026-10-16, Melody):** we bias too much toward two lines. Where the
text and the underlying work have the same provenance (e.g. a comment Melody and
this agent drafted together), one line suffices:

```
AI disclaimer: 🤖+🧑 AI + human collaboration, full human review and editing before posting
```

Use the two-line form below only when the text's authorship and the work's
human involvement really differ. Default to one line on public surfaces
(like GitHub) and when in doubt, show Melody the draft header.

If a new surface comes up that isn't listed here but fits the same pattern (AI
text landing somewhere a human reader would assume a human wrote it), apply the
same two-line convention and ask Melody whether to add it to this list.

## Line 1: always the same, label varies by surface

```
<Surface label>: 🤖 AI-generated
```

This line is unconditional — the trigger is simply that an LLM agent authored
the visible text, which is true every time this skill runs. Use the label that
matches the surface:

| Surface | Line 1 label |
|---|---|
| PR description | `PR summary` |
| PR comment | `PR comment` |
| Work ticket description | `Ticket description` |
| Work ticket comment | `Ticket comment` |
| Wiki page | `Page content` |

**Short labels for small comments (2026-11-04, Melody).** For brevity in smaller
communications like PR comments, shorten both labels: line 1 becomes
`comment: 🤖 AI-generated` and line 2 becomes `changes: <value>` (instead of
`PR comment:` / `Underlying work:`). Melody rewrote her PR 404 reply header this way.
It probably applies to other comment surfaces too (ticket comments); confirm with her
the first time. PR descriptions and other long-form text keep the full labels above.

## Line 2: reflects human involvement in the underlying *work*, not the text

```
Underlying work: <one of the three values below>
```

(PR descriptions keep the existing `PR changes` label instead of `Underlying
work`, for continuity with prior PRs — the meaning is identical.)

This line is about whatever the text is documenting — a code change, a live
investigation/debugging session, research, a design decision — which is a
separate question from who wrote the text describing it. Pick exactly one:

| Situation | Value |
|---|---|
| AI did the work with little human oversight | `🤖 AI, minimal human oversight` |
| Human operator actively collaborated on **and reviewed the work itself** (the diff, the results, the sources) | `🤖+🧑 AI + human collaboration, full human self-review` |
| Human reviewed only part of the work themselves (e.g. skimmed the key files) | `🤖+🧑 AI + human collaboration, some human self-review (<what they looked at>)`, e.g. `(only skimming SKILL.md and script)` |
| Human only saw the agent's output or explanation and judged from that, without reviewing the work itself | `🤖 AI-written, only human reviewed via LLM reasoning` |
| Work is mostly human-done; AI only reviewed or made small contributions | `🧑 human, minimal AI modification` |

This line applies whenever the text describes work that happened, which in
practice is almost always — including pure investigations or research with no
code output (e.g. a work ticket documenting a collaborative incident
investigation gets `🤖+🧑 AI + human collaboration, full human self-review` even
though nothing was committed).

## Line 3: usage (model, harness, tokens, cost)

Added 2026-11-05 (Melody): readers should be regularly informed about, and able to
discuss reasonably, what AI work actually costs. Motivation: the
a PR 404 review thread
(2026-11-05). It is the **last** disclosure line, directly above the horizontal rule:

```
usage: Sonnet 5.5 · Claude Code · ~1.7M tokens (1.6M cache reads, 70k new input, 18k output) · ~$0.62 est.
```

**Generate it with the script; never estimate by eye.** Run it right before posting:

```
python3 -I ~/.agents/skills/ai-disclosure-header/scripts/session-usage.py --session-id <id>
```

- **Session id**: the UUID directory in the scratchpad path in your environment
  (`/private/tmp/claude-502/<project>/<session-id>/scratchpad`). `--latest` instead
  guesses the newest transcript for the cwd, which is wrong if two sessions share a
  folder. The script prints a per-model breakdown to stderr; sanity-check it.
- **What the numbers mean.** `tokens` is everything sent to and generated by the API
  across every call in the session tree (this session plus its subagents), and the three
  parenthetical parts add up to it (modulo rounding):
    - **cache reads**: context re-read from the prompt cache on each call, at a small
      fraction of the input price. Usually the bulk of the volume and the smallest part
      of the cost.
    - **new input**: fresh input plus cache writes, billed at full price or more. This
      is the part that grows when a turn lands on an old session whose cache expired,
      because the whole context is written again.
    - **output**: what the model generated (thinking included), the priciest per token.

  It is **not** the context length. That is the size of the window on a single call
  (input plus cached), for example 100k at its largest in a session whose total was
  1.7M. The script prints it as `peak-context` in its stderr breakdown, but it doesn't
  belong on the line because it doesn't add up with the rest.
  `cost` prices these at list API prices from `scripts/pricing.json`. It is an estimate,
  not what the Enterprise plan bills; `≥` means a model had no price on file.
- **Measuring part of a session**: `--since` / `--until` (ISO UTC timestamps) slice by
  call time. Use them when a later scope shouldn't be counted (see "Refreshing it" below)
  or when asked about a specific stretch; otherwise the line covers the whole session tree.
- **Scope: this session tree.** The script adds ` across N sessions + M subagents` by
  itself, only when it is more than one simple session. If other sessions plausibly
  contributed (a handoff, a fork, a PR continued from an earlier session), ask Melody
  what to include before posting, then pass extra `--session-id`s.
- **Effort**: pass `--effort <level>` only when the session's effort differs from the
  default (High); it then shows as `Sonnet 5.5 (max effort)`.
- **Harness**: `--harness` defaults to `Claude Code`; set it when running somewhere else.
- **No transcript** (script exits 3, or a harness that doesn't write one): use the
  fallback line it prints, `... · tokens: unknown · cost: unknown`. Don't guess, and
  tell Melody.
- **Keep prices current.** `pricing.json` has an `as_of` date and the source page.
  Re-fetch the page and update when it is old or a model is missing. Take cache-read
  prices from the page, not a multiplier (0.025x, 0.05x or 0.1x depending on the
  model), and don't trust the `claude-api` skill's cached table over the page: on
  2026-11-05 it listed Sonnet 5.5 cache reads at $0.20 where the page says $0.10.

**When to include it:**

- Put it on the **main body** of a change (PR description, ticket description, wiki
  page). Skip it on comments and follow-ups about work whose main body already reports it.
- Include it on **standalone** comments (no main body reports it), including short ones
  (it keeps the `usage:` label in the short form) and on public surfaces like GitHub.
- **Refreshing it** (revised 2026-11-11, Melody; this replaces the earlier "snapshot at
  first post, never refresh" rule). It follows the *core effort*, not the post:
    - **More turns on the same core effort in the same session** (e.g. a review round
      and edits after the PR was opened): refresh the usage line. Rerun the script with
      `--until <end of that effort's last turn>`, not "now", so that later, unrelated
      scopes in the same session aren't folded in. Cumulative totals up to that point are
      intended: they show what a later turn on an old session costs (an expired cache
      means the context is paid for again as new input). Fetch the current text first and
      keep Melody's hand edits.
    - **A new session, or a new scope in the same session**: leave the original header
      alone. Either post a new usage line in some output about the new scope (a comment),
      or post nothing. Ideally such work happens in a new session so its figures are its
      own; otherwise slice with `--since`/`--until`.

## Melody may drop the header after heavy editing

If Melody edits a posted draft enough that she no longer considers it AI-authored, she may delete the header herself (observed 2026-10-19). That doesn't change what to do beforehand: still add the header when drafting and posting. Don't restore a header she removed.

## Deciding which value applies: ask, don't assume

This is a judgment call about what happened over the course of a session, and
this agent doesn't have reliable visibility into everything the human did
outside the conversation (e.g. edits made by hand outside this tool, or review
that happened silently). Per Melody's standing preference to be checked in with
rather than have decisions made for her on incomplete information, don't infer
this category from session activity alone unless it's unambiguous.

- If the session context makes it obvious (for example, Melody explicitly said
  "I wrote this, just fix the typo" or the entire work was done autonomously
  with no back-and-forth), use that.
- **Agreeing with the agent's plan or explanation in chat is not reviewing the work.**
  Learning (2026-11-04, Melody): this agent labelled a PR comment
  `full human self-review` because Melody had collaborated on the task and approved its
  reasoning. She corrected it to `🤖 AI-written, only human reviewed via LLM reasoning`,
  because she had judged only from the agent's output and had not looked at the diff or
  results herself. Use `full human self-review` only when she has actually examined the
  work, or tells you she has. If all she has seen is your summary, use the AI-written
  value or ask. Being collaborative in chat is not a reason to upgrade the label.
  If she reviewed only part of it, say which part in parentheses: for PR 404
  (2026-11-05) she changed line 2 to
  `🤖+🧑 AI + human collaboration, some human self-review (only skimming SKILL.md and script)`
  and was fine leaving it that way. Keep her wording if you later touch that text.
- Otherwise, ask directly before finalizing the text — a quick question like
  "How would you categorize the human involvement here: mostly-autonomous AI,
  active collaboration with your review, or mostly your own work?" is enough.
  Don't post or update the text with a guessed value.
- Exception: when the underlying work is trivial in scope — e.g. noticing
  something in a log and checking the one file responsible, not a multi-step
  investigation — don't interrupt to ask. At that scale the distinction
  between the three values is basically moot (per Melody, Sep 2026): line 1
  already discloses that the text is AI-generated, and it's not worth a
  question just to pick a label for a few minutes of trivial legwork. Default
  to `🤖+🧑 AI + human collaboration, full human self-review` in these cases
  rather than asking.

## Updating the annotation after the fact

The disclosure isn't necessarily a one-time, write-once label. If Melody
reviews, edits, or extends AI-authored text after this skill first posted it
(for example, adding her own reviewed notes to a ticket description after the
AI-drafted investigation summary), update line 2 to reflect the increased human
involvement rather than leaving the original value stale. When in doubt about
whether the change is significant enough to bump the category, ask.

Line 1 can change too. After heavily editing the AI-drafted PR description, Melody
changed line 1 from `🤖 AI-generated` to `🤖+🧑 AI-generated, human edited`
(PR 568, 2026-11-04). If you later re-post or update text she has already edited,
keep her version of the header; if she asks you to update the text after her
edits, use that "AI-generated, human edited" wording rather than resetting it to
`🤖 AI-generated`.

**Before editing any text that already has a header, fetch its current state first**,
even if you posted it moments ago. Header lines have been wiped or reset by later AI
edits (e.g. a description rewrite following `change-description-style`) that worked from
a stale copy. Edit from the fetched text, carry the header over verbatim (including
Melody's hand edits and the usage line), and fetch it back afterwards to confirm it
survived. Change the usage line only as "Refreshing it" (under Line 3) allows; an edit
about a new scope leaves it as posted.

## Placement

The disclosure (all its lines, or the single collaboration line plus any usage line)
goes at the very top of the text body, before the summary, ticket description, comment
content, or any other content. There's no *blank* line between the disclosure lines,
but they must still render on **separate lines**: Markdown joins adjacent
lines into one paragraph, which showed up as a single run-on line in a PR
description that Melody had to break by hand (PR 568, 2026-11-04). Always put a
horizontal line directly below the disclosure, then the rest of the text, so
readers can see where the disclosure ends and the content begins.

**Keep the two lines on separate lines, per surface:**

- **Markdown surfaces** (Bitbucket / GitHub PR descriptions and comments, Markdown
  wiki pages): end every disclosure line except the last with **two trailing
  spaces** (a Markdown hard line break). That's the form Melody uses herself, and
  Bitbucket kept it through her edit. A trailing backslash or `<br>` also works
  on some renderers, but prefer the two spaces. Make sure the text you send
  really keeps the trailing spaces (don't let a formatter or your own tidying
  strip them).
- **Rich-text editors** (Jira / Confluence via ADF or storage format): put each
  disclosure statement in its own paragraph or separated by a line-break element.
- **Plain text:** a newline is enough.
- After posting, fetch the text back once and confirm the lines are still separate.
  If the surface collapsed them, fix it instead of leaving it for Melody.

Pick the horizontal line by what the surface supports, in this order:

1. **Rich-text horizontal rule element**, if the environment has one (e.g. a
   wiki or ticket editor's divider). Use it.
2. **HTML**, if the surface renders it: `<hr>`. Try this where it's plausible.
3. **Otherwise**, a Markdown/plain-text `---` on its own line, with a blank line
   before and after (the blank line before keeps `---` from turning the
   disclosure into a setext heading):

```
PR summary: 🤖 AI-generated  
PR changes: 🤖+🧑 AI + human collaboration, full human self-review  
usage: Sonnet 5.5 · Claude Code · ~1.7M tokens (1.6M cache reads, 70k new input, 18k output) · ~$0.62 est.

---

<rest of the PR description>
```

```
Ticket description: 🤖 AI-generated  
Underlying work: 🤖+🧑 AI + human collaboration, full human self-review  
usage: Opus 5.5 + Sonnet 5.5 · Claude Code · ~6.2M tokens (6.0M cache reads, 246k new input, 36k output) across 1 subagent · ~$3.25 est.

---

<rest of the ticket description>
```

```
AI disclaimer: 🤖+🧑 AI + human collaboration, full human review and editing before posting  
usage: Sonnet 5.5 · Claude Code · ~918k tokens (806k cache reads, 104k new input, 8k output) · ~$0.58 est.

---

<rest of the comment>
```

```
comment: 🤖 AI-generated  
changes: 🤖 AI-written, only human reviewed via LLM reasoning  
usage: Sonnet 5.5 · Claude Code · ~918k tokens (806k cache reads, 104k new input, 8k output) · ~$0.58 est.

---

<rest of a short PR comment>
```

(Examples show the usage line, which is skipped when the change's main body already
reports it; see "Line 3".)
