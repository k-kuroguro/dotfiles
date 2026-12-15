#!/usr/bin/env -S deno run --allow-read --allow-env --allow-run=omp

// Install the oh-my-pi plugins listed in a manifest, pinned to exact versions.
// `omp plugin install` has no declarative form, so this script reads the installed versions from the plugin root
// and installs only what differs.
// Usage: omp-plugins <status|sync> <plugins.json> [--prune]

import { join } from "node:path";

export type Versions = Record<string, string>;

export type Plan = {
  install: { name: string; version: string; from: string | null }[];
  extra: string[];
};

const EXACT_VERSION = /^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?$/;

export function parseDeclared(json: string): Versions {
  const parsed: unknown = JSON.parse(json);
  if (typeof parsed !== "object" || parsed === null || Array.isArray(parsed)) {
    throw new Error("plugins.json must be an object of name -> version");
  }
  for (const [name, version] of Object.entries(parsed)) {
    if (typeof version !== "string" || !EXACT_VERSION.test(version)) {
      throw new Error(`${name}: version must be exact (got ${JSON.stringify(version)})`);
    }
  }
  return parsed as Versions;
}

export function plan(declared: Versions, installed: Versions): Plan {
  const install = Object.entries(declared)
    .filter(([name, version]) => installed[name] !== version)
    .map(([name, version]) => ({ name, version, from: installed[name] ?? null }));
  const extra = Object.keys(installed).filter((name) => !(name in declared));
  return { install, extra };
}

export function isInSync(p: Plan, prune: boolean): boolean {
  return p.install.length === 0 && (!prune || p.extra.length === 0);
}

export function pluginsRoot(env: { XDG_DATA_HOME?: string; HOME?: string }, xdgOmpExists: boolean): string {
  // omp only relocates its data under XDG when $XDG_DATA_HOME/omp exists.
  if (env.XDG_DATA_HOME && xdgOmpExists) return join(env.XDG_DATA_HOME, "omp", "plugins");
  return join(env.HOME ?? "", ".omp", "plugins");
}

async function readJson(path: string): Promise<Record<string, unknown> | null> {
  try {
    return JSON.parse(await Deno.readTextFile(path));
  } catch (e) {
    if (e instanceof Deno.errors.NotFound) return null;
    throw e;
  }
}

async function readInstalled(root: string): Promise<Versions> {
  const manifest = await readJson(join(root, "package.json"));
  const names = Object.keys((manifest?.dependencies as Versions | undefined) ?? {});
  const installed: Versions = {};
  for (const name of names) {
    const pkg = await readJson(join(root, "node_modules", name, "package.json"));
    if (typeof pkg?.version === "string") installed[name] = pkg.version;
  }
  return installed;
}

async function dirExists(path: string): Promise<boolean> {
  try {
    return (await Deno.stat(path)).isDirectory;
  } catch (e) {
    if (e instanceof Deno.errors.NotFound) return false;
    throw e;
  }
}

async function omp(...args: string[]): Promise<void> {
  const { success } = await new Deno.Command("omp", { args, stdin: "null" }).spawn().status;
  if (!success) throw new Error(`omp ${args.join(" ")} failed`);
}

function report(p: Plan, prune: boolean): void {
  for (const { name, version, from } of p.install) {
    const verb = from === null ? "install" : "update ";
    console.log(`${verb} ${name}@${version}${from === null ? "" : ` (installed: ${from})`}`);
  }
  for (const name of p.extra) console.log(`${prune ? "remove " : "extra  "} ${name}`);
}

async function main(args: string[]): Promise<number> {
  const [command, manifest, ...flags] = args;
  const prune = flags.includes("--prune");
  if (!["status", "sync"].includes(command) || !manifest || flags.some((f) => f !== "--prune")) {
    console.error("usage: omp-plugins <status|sync> <plugins.json> [--prune]");
    return 2;
  }

  const declared = parseDeclared(await Deno.readTextFile(manifest));
  const xdg = Deno.env.get("XDG_DATA_HOME");
  const root = pluginsRoot(
    { XDG_DATA_HOME: xdg, HOME: Deno.env.get("HOME") },
    xdg ? await dirExists(join(xdg, "omp")) : false,
  );
  const p = plan(declared, await readInstalled(root));
  report(p, prune);

  if (command === "status") return isInSync(p, false) ? 0 : 1;

  for (const { name, version } of p.install) await omp("plugin", "install", `${name}@${version}`);
  if (prune) { for (const name of p.extra) await omp("plugin", "uninstall", name); }
  return 0;
}

if (import.meta.main) Deno.exit(await main(Deno.args));
