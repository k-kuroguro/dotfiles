#!/usr/bin/env -S deno run --allow-read --allow-env --allow-run=omp

// Install the oh-my-pi plugins listed in a manifest, pinned to exact versions.
// It reads the installed versions from the plugin root and installs only the plugins that differ.

import { join } from 'node:path';

export type Versions = Record<string, string>;

export type Plan = {
   install: { name: string; version: string; from: string | null }[];
   extra: string[];
};

const EXACT_VERSION = /^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?$/;

export function parseDeclared(json: string): Versions {
   const parsed: unknown = JSON.parse(json);
   if (typeof parsed !== 'object' || parsed === null || Array.isArray(parsed)) {
      throw new Error('plugins.json must be an object that maps plugin names to versions');
   }
   for (const [name, version] of Object.entries(parsed)) {
      if (typeof version !== 'string' || !EXACT_VERSION.test(version)) {
         throw new Error(
            `${name}: version must be exact (got ${JSON.stringify(version)})`,
         );
      }
   }
   return parsed as Versions;
}

export function plan(declared: Versions, installed: Versions): Plan {
   const install = Object.entries(declared)
      .filter(([name, version]) => installed[name] !== version)
      .map(([name, version]) => ({
         name,
         version,
         from: installed[name] ?? null,
      }));
   const extra = Object.keys(installed).filter((name) => !(name in declared));
   return { install, extra };
}

export function isInSync(p: Plan, prune: boolean): boolean {
   return p.install.length === 0 && (!prune || p.extra.length === 0);
}

export function pluginsRoot(
   env: { XDG_DATA_HOME?: string; HOME?: string },
   xdgOmpExists: boolean,
): string {
   // omp only relocates its data under XDG when $XDG_DATA_HOME/omp exists.
   if (env.XDG_DATA_HOME && xdgOmpExists) {
      return join(env.XDG_DATA_HOME, 'omp', 'plugins');
   }
   return join(env.HOME ?? '', '.omp', 'plugins');
}

async function readJson(path: string): Promise<Record<string, unknown> | null> {
   try {
      return JSON.parse(await Deno.readTextFile(path));
   } catch (e) {
      if (e instanceof Deno.errors.NotFound) return null;
      throw e;
   }
}

export async function readInstalled(root: string): Promise<Versions> {
   const manifest = await readJson(join(root, 'package.json'));
   const names = Object.keys(
      (manifest?.dependencies as Versions | undefined) ?? {},
   );
   const installed: Versions = {};
   for (const name of names) {
      const pkg = await readJson(
         join(root, 'node_modules', name, 'package.json'),
      );
      if (typeof pkg?.version === 'string') installed[name] = pkg.version;
   }
   return installed;
}

export async function dirExists(path: string): Promise<boolean> {
   try {
      return (await Deno.stat(path)).isDirectory;
   } catch (e) {
      if (e instanceof Deno.errors.NotFound) return false;
      throw e;
   }
}

async function omp(...args: string[]): Promise<void> {
   const { success } = await new Deno.Command('omp', { args, stdin: 'null' })
      .spawn().status;
   if (!success) throw new Error(`omp ${args.join(' ')} failed`);
}

export function formatReport(
   p: Plan,
   prune: boolean,
   declared: Versions,
   verbose: boolean,
): string[] {
   const lines: string[] = [];
   if (verbose) {
      const pending = new Set(p.install.map(({ name }) => name));
      for (const [name, version] of Object.entries(declared)) {
         if (!pending.has(name)) lines.push(`ok      ${name}@${version}`);
      }
   }
   for (const { name, version, from } of p.install) {
      const verb = from === null ? 'install' : 'update ';
      lines.push(
         `${verb} ${name}@${version}${from === null ? '' : ` (installed: ${from})`}`,
      );
   }
   for (const name of p.extra) {
      lines.push(`${prune ? 'remove ' : 'extra  '} ${name}`);
   }
   return lines;
}

const USAGE = 'usage: omp-plugins <status|sync> <plugins.json> [--prune] [--verbose]';

export const HELP = `${USAGE}

Commands:
  status  Print the differences. Exit 1 if there are any.
  sync    Install the plugins that differ.

Options:
  --prune     Also count plugins missing from the manifest as differences, and uninstall them on sync.
  --verbose   Also list the plugins already in sync.
  -h, --help  Print this help.
`;

export type Deps = {
   omp: (...args: string[]) => Promise<void>;
   log: (line: string) => void;
   err: (line: string) => void;
   env: (name: string) => string | undefined;
};

const realDeps: Deps = {
   omp,
   log: (line) => console.log(line),
   err: (line) => console.error(line),
   env: (name) => Deno.env.get(name),
};

export async function main(
   args: string[],
   deps: Deps = realDeps,
): Promise<number> {
   if (args.includes('--help') || args.includes('-h')) {
      deps.log(HELP);
      return 0;
   }
   const [command, manifest, ...flags] = args;
   const prune = flags.includes('--prune');
   const verbose = flags.includes('--verbose');
   if (
      !['status', 'sync'].includes(command) || !manifest ||
      flags.some((f) => f !== '--prune' && f !== '--verbose')
   ) {
      deps.err(`${USAGE}\nRun omp-plugins --help for details.`);
      return 2;
   }

   const declared = parseDeclared(await Deno.readTextFile(manifest));
   const xdg = deps.env('XDG_DATA_HOME');
   const root = pluginsRoot(
      { XDG_DATA_HOME: xdg, HOME: deps.env('HOME') },
      xdg ? await dirExists(join(xdg, 'omp')) : false,
   );
   const p = plan(declared, await readInstalled(root));
   for (const line of formatReport(p, prune, declared, verbose)) deps.log(line);

   if (command === 'status') return isInSync(p, prune) ? 0 : 1;

   for (const { name, version } of p.install) {
      await deps.omp('plugin', 'install', `${name}@${version}`);
   }
   if (prune) {
      for (const name of p.extra) await deps.omp('plugin', 'uninstall', name);
   }
   return 0;
}

if (import.meta.main) Deno.exit(await main(Deno.args));
