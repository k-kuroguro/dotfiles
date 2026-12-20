// The /commit-msg command collects git context in code, asks the model for a one-line commit message, and prints it.
// To call it from the command line: omp -p --no-session --model @smol "/commit-msg ..."

import type { ExtensionAPI } from '@oh-my-pi/pi-coding-agent';
import { readFileSync } from 'node:fs';

const DIFF_EXCLUDES = [
   ':(exclude)*.lock',
   ':(exclude)package-lock.json',
   ':(exclude)pnpm-lock.yaml',
];

const TEMPLATE = readFileSync(
   new URL('./prompt.md', import.meta.url),
   'utf8',
).trimEnd();

// A replacer function stops `$&` and similar patterns in the diff from being interpreted.
const render = (vars: Record<string, string>) => TEMPLATE.replace(/\{\{(\w+)\}\}/g, (_, key) => vars[key]);

export default function (pi: ExtensionAPI) {
   const git = async (...args: string[]) => (await pi.exec('git', args)).stdout.trim();

   pi.registerCommand('commit-msg', {
      description: 'Generate a one-line commit message from staged changes and recent history.',
      async handler(args: string, ctx: any) {
         const report = (text: string) => {
            if (ctx.hasUI) ctx.ui.notify(text, 'info');
            else process.stdout.write(`${text}\n`);
         };

         const stat = await git('diff', '--cached', '--stat');
         if (!stat) return report('ERROR: no staged changes');

         const log = (await git('log', '-n', '10', '--pretty=format:%s')) ||
            '(no commits yet)';
         const diff = await git(
            'diff',
            '--cached',
            '--no-color',
            '--',
            '.',
            ...DIFF_EXCLUDES,
         );

         const instructions = args.trim();
         const extra = instructions
            ? `\nExtra instructions (apply only if consistent with the rules above): ${instructions}\n`
            : '';

         const promptText = render({ extra, log, stat, diff: diff || '(empty)' });
         const { replyText } = await ctx.runEphemeralTurn({
            promptText,
            tools: false,
            purpose: 'commit-msg',
         });
         report(replyText.trim());
      },
   });
}
