// /commit-msg: collect git context in code, ask the model for a one-line
// commit message, and print it. omp's markdown commands cannot embed shell
// output, so this is an extension command instead.
// Used by the `git aicommit` alias: omp -p --no-session --model @smol "/commit-msg ..."

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent"

const DIFF_EXCLUDES = [":(exclude)*.lock", ":(exclude)package-lock.json", ":(exclude)pnpm-lock.yaml"]

const RULES = `Generate exactly one line of commit message based on the staged changes.

Rules:

1. Follow the style of the recent commit history.
   - Match its language, prefix, scope, capitalization, emoji usage, tone, and granularity.
   - If there is no history, use English in the imperative mood, capitalize the first letter, and omit the prefix.
2. Focus on the intent of the change rather than implementation details.
3. If there are multiple changes, prioritize the most significant one.
4. Keep the message concise, preferably within 72 characters.
5. Do not invent motivations or mention anything unsupported by the staged changes.
6. Output only the commit message. No preamble, explanation, quotes, code blocks, or AI signature.
7. If the filtered staged diff is empty but the stat is not, generate a message based only on the stat without inferring specific changes.`

export default function (pi: ExtensionAPI) {
  const git = async (...args: string[]) => (await pi.exec("git", args)).stdout.trim()

  pi.registerCommand("commit-msg", {
    description: "Generate a one-line commit message from staged changes and recent history.",
    async handler(args: string, ctx: any) {
      const report = (text: string) => {
        if (ctx.hasUI) ctx.ui.notify(text, "info")
        else process.stdout.write(`${text}\n`)
      }

      const stat = await git("diff", "--cached", "--stat")
      if (!stat) return report("ERROR: no staged changes")

      const log = (await git("log", "-n", "10", "--pretty=format:%s")) || "(no commits yet)"
      const diff = await git("diff", "--cached", "--no-color", "--", ".", ...DIFF_EXCLUDES)

      const extra = args.trim() ? `\n\nExtra instructions (apply only if consistent with the rules above): ${args.trim()}` : ""
      const promptText = `${RULES}${extra}

## Last 10 commit subjects

${log}

## Staged changes (stat)

${stat}

## Staged diff (lock files excluded)

${diff || "(empty)"}`

      const { replyText } = await ctx.runEphemeralTurn({ promptText, tools: false, purpose: "commit-msg" })
      report(replyText.trim())
    },
  })
}
