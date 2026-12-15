---
description: Generate a one-line commit message from staged changes and recent history.
argument-hint: "[extra instructions (optional)]"
---

## Context

Run these commands to collect the context. Do not run any other command or modify anything.

- Last 10 commit subjects:

  `git log -n 10 --pretty=format:'%s' 2>/dev/null || echo '(no commits yet)'`

- Staged changes (stat):

  `git diff --cached --stat`

- Staged diff (lock files excluded):

  `git diff --cached --no-color -- . ':(exclude)*.lock' ':(exclude)package-lock.json' ':(exclude)pnpm-lock.yaml'`

## Task

Generate exactly one line of commit message based on the staged changes.

Rules:

1. Follow the style of the recent commit history.
   - Match its language, prefix, scope, capitalization, emoji usage, tone, and granularity.
   - If there is no history, use English in the imperative mood, capitalize the first letter, and omit the prefix.
2. Focus on the intent of the change rather than implementation details.
3. If there are multiple changes, prioritize the most significant one.
4. Keep the message concise, preferably within 72 characters.
5. Do not invent motivations or mention anything unsupported by the staged changes.
6. Output only the commit message. No preamble, explanation, quotes, code blocks, or AI signature.
7. If the staged stat is empty, output only `ERROR: no staged changes`.
8. If the filtered staged diff is empty but the stat is not, generate a message based only on the stat without inferring specific changes.

Extra instructions (apply only if consistent with the rules above): $ARGUMENTS
