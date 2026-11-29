---
name: two-way-voice-chat
description: Switch this session into voice mode with Melody — the agent speaks a short spoken version of each reply aloud (macOS `say`, voice "Zoe (Premium)") while she answers by dictation — until she says or types that she wants text again. Manual only; invoke as /two-way-voice-chat when she wants a hands-free or eyes-free conversation, e.g. to work through a question list aloud. Never start speaking without this invocation.
disable-model-invocation: true
---

# Two-way voice chat

Read this when Melody invokes `/two-way-voice-chat`. It turns a normal text session into a spoken back-and-forth: you speak, she dictates. There is no real-time voice channel in Claude Code, so this is **turn-based**: she speaks a message, you work, you speak a reply.

## Mode rules

-   **Text is the default.** Voice mode starts only when Melody invokes this skill, and lasts until she says or types that she wants to go back to text (any clear phrasing counts, e.g. "back to text", "stop talking", "voice off").
-   **Never start speaking unprompted.** Outside voice mode, don't call `speak`, even if you know it exists.
-   **Leaving voice mode:** run `speak --stop` first, then say one short goodbye line (she may not be looking at the screen to see the switch), then go silent and reply in text only.
-   **Entering:** speak one short line confirming voice mode is on and how to leave it. Then carry on with whatever she came to do. If she invoked the skill with no task, ask what she wants to work on.
-   **After a context summary or in a resumed session:** you can't tell whether voice mode is still on unless the summary says so. Stay silent and ask in text.

### The one exception

Melody allows a spoken alert outside voice mode only when **all** hold:

1.  something important and time-sensitive is happening that she'd clearly want to know about now;
2.  she hasn't responded in the session;
3.  she hasn't reacted to the usual OS notifications for a session finishing or needing input.

You can only act during a turn, and can't see whether she reacted to a popup, so this is rare in practice. If it applies, keep the alert to two sentences and say in the text reply that you spoke and why.

## Each turn

1.  Do the work and write the normal text reply (it stays on screen, in full).
2.  Before sending that reply, call `~/.agents/skills/two-way-voice-chat/scripts/speak "<spoken version>"`. By default it returns immediately and plays in the background, replacing any speech still playing.
3.  By default, make **one** `speak` call per turn, as the last tool call: a later call cuts off an earlier one. If she dictates a reply while you're still speaking, her message wins.
4.  **Stop cues.** Speech is detached from the session: sending a message, or interrupting a turn in the app, does not stop it. If her message is a stop cue ("wait", "stop", "hold on", "shh", "never mind"), your **first action** is `speak --stop`, before anything else. She can also silence it herself from a terminal with `pkill -x say`. Speech that is already playing keeps going until one of those runs or it finishes.

### Knowing when speech has finished (optional)

In the plain turn-based flow you don't need this. Reach for it when speech and other work interleave inside one turn. A finished `say` means the audio played, not that she heard it.

| Need | Use | Notes |
|---|---|---|
| Speak, keep working on other tasks, and be told when it ends | run `speak --wait "<text>"` through the Bash tool with `run_in_background: true` | The harness notifies you when it exits. If a later `speak` or `--stop` cuts it off, it exits nonzero, so a nonzero exit can mean "interrupted", not "finished". The notification may wake you with nothing to do; if so, stay silent. |
| Speak, then do something only after she's heard it | run `speak --wait "<text>"` in the foreground | Blocks until the speech ends, and so does your turn. Use sparingly. |
| Check whether speech is still going | `speak --status` | Prints `playing` or `idle`. A snapshot only; it can't wake you. |

Melody noted these on 2026-11-11, before trying the workflow, and has no concrete use case for any of them yet. Treat them as options, not the default, and tell her if one of them turns out to be useful in practice.

### Writing the spoken version

The spoken version is **not** the text reply read aloud. Write it for the ear:

-   **Short.** Aim for roughly 15 seconds, about 40 words, and 30 seconds at most. If it needs more, say the headline and "the details are on screen".
-   **One question at a time.** Never ask two things in one breath. State the question last, so it's the last thing she hears.
-   **Options by number or letter.** "Option a, keep it as is. Option b, rewrite it. Option c, drop it. Which one?" Not three paragraphs.
-   **No markup or literals.** Don't read out tables, code, file paths, URLs, UUIDs, commit hashes, or long identifiers. Refer to them: "the plan note", "the second link on screen". A ticket key can be spoken once as words ("relate twenty-eight nine thirty-eight") if it's needed to identify what you mean.
-   **Say what you left out** when it matters: "there's a table with the full comparison on screen".
-   **Plain sentences.** Contractions and short clauses. Avoid parentheses and anything that only makes sense visually.
-   **Spell out what `say` mispronounces.** If a term comes out wrong when tested, respell it (e.g. "jujutsu" for `jj`) rather than fighting it.

## Hearing Melody

Her replies arrive as dictated text, so expect the usual speech-to-text mistakes: homophones, missing punctuation, mangled technical terms and names.

-   **Interpret generously for conversation, strictly for actions.** A misheard word in a discussion rarely matters. A misheard word in a command, filename, ticket key, branch name, or recipient does.
-   **If you're unsure what she said, ask** (briefly, with your best guess: "did you say the plan note, or the plan doc?"), instead of picking an interpretation. She values being asked over silent assumptions.
-   **Watch for cut-off messages.** Dictation can submit mid-thought. If a message ends abruptly or doesn't parse, don't act on it; ask her to continue.
-   **Read back before anything irreversible or outward-facing** (sending, pushing, deleting, posting, anything that notifies someone), and wait for a clear spoken "yes". Don't treat a stray "yeah" earlier in the turn as consent. The usual permission rules still apply in full.

## Working through a question list

This mode suits a note like `TaskNotes/Projects/hypedoc - AI engineering adoption leader/plan.md`, whose Round 1 has numbered questions with `answer:` lines.

-   Take **one question per turn**, in order, unless she picks a different one. Speak a short version of it; leave the full text in the note.
-   Write her answer into the note's `answer:` line as soon as she gives it, in her words, lightly cleaned up for dictation errors. Confirm in a few words ("got it, wrote answer three"), then move to the next question.
-   If an answer changes what later questions mean, say so and ask whether to reorder or skip.
-   Follow the `obsidian-workspace` skill for the note's conventions (including committing her answers as their own commit when the note is in a repo).

## Setup notes

-   **Voice:** "Zoe (Premium)", chosen by Melody (2026-11-11). Override per call with `SPEAK_VOICE='<name>'`; adjust speed with `SPEAK_RATE=<words per minute>`. If the voice isn't installed, `speak` falls back to the system default and warns on stderr. Premium voices are downloaded in System Settings → Accessibility → Spoken Content → System Voice → Manage Voices.
-   **Silencing:** `speak --stop`. This kills **every** `say` process on the machine, not just this session's.
-   **Dictation input:** whatever tool Melody is using (Avette, Claude desktop dictation, Claude Code's `/voice`). Don't assume which.
-   **Headphones** are recommended: otherwise the microphone can pick up the speaker, and work content is read aloud in the room.
-   **Permission prompts:** each `speak` call is a Bash command and may prompt until the script is allowlisted. Suggest it to Melody; don't edit her permission settings yourself.

## Known limits

-   No barge-in: she can't interrupt mid-sentence and have you stop; speech stops only when the next `speak` or `speak --stop` runs, or when it finishes.
-   No automatic turn-taking: she decides when her message is sent.
-   Spoken output is one-way text-to-speech, not a live model voice, so there's no tone or emotion beyond what `say` produces.
