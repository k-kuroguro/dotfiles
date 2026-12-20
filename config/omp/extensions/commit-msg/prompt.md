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
7. If the filtered staged diff is empty but the stat is not, generate a message based only on the stat without inferring specific changes.
{{extra}}
## Last 10 commit subjects

{{log}}

## Staged changes (stat)

{{stat}}

## Staged diff (lock files excluded)

{{diff}}
