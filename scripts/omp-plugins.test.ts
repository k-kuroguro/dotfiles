import { deepStrictEqual, rejects, throws } from 'node:assert';
import { join } from 'node:path';

import {
   type Deps,
   dirExists,
   formatReport,
   HELP,
   isInSync,
   main,
   parseDeclared,
   plan,
   pluginsRoot,
   readInstalled,
   type Versions,
} from './omp-plugins.ts';

Deno.test('plan: nothing to do when installed matches declared', () => {
   const p = plan({ a: '1.0.0' }, { a: '1.0.0' });
   deepStrictEqual(p, { install: [], extra: [] });
   deepStrictEqual(isInSync(p, true), true);
});

Deno.test('plan: installs missing plugins', () => {
   deepStrictEqual(plan({ a: '1.0.0' }, {}).install, [{
      name: 'a',
      version: '1.0.0',
      from: null,
   }]);
});

Deno.test('plan: reinstalls on version mismatch', () => {
   deepStrictEqual(plan({ a: '1.0.0' }, { a: '2.0.0' }).install, [{
      name: 'a',
      version: '1.0.0',
      from: '2.0.0',
   }]);
   deepStrictEqual(plan({ a: '2.0.0' }, { a: '1.0.0' }).install, [{
      name: 'a',
      version: '2.0.0',
      from: '1.0.0',
   }]);
});

Deno.test('plan: undeclared plugins are extra, not installs', () => {
   const p = plan({}, { b: '1.0.0' });
   deepStrictEqual(p, { install: [], extra: ['b'] });
});

Deno.test('isInSync: extra plugins only count when pruning', () => {
   const p = plan({}, { b: '1.0.0' });
   deepStrictEqual(isInSync(p, false), true);
   deepStrictEqual(isInSync(p, true), false);
});

Deno.test('plan is idempotent: applying it yields an empty plan', () => {
   const declared = { a: '1.0.0', '@s/b': '0.2.3' };
   const first = plan(declared, { a: '0.9.0', c: '1.0.0' });
   const after = Object.fromEntries(
      first.install.map((i) => [i.name, i.version]),
   );
   deepStrictEqual(plan(declared, after).install, []);
});

Deno.test('parseDeclared: accepts exact versions including prereleases', () => {
   deepStrictEqual(parseDeclared('{"a":"1.2.3","b":"0.1.0-beta.1"}'), {
      a: '1.2.3',
      b: '0.1.0-beta.1',
   });
});

Deno.test('parseDeclared: rejects ranges, tags and non-objects', () => {
   for (
      const bad of [
         '{"a":"^1.0.0"}',
         '{"a":"latest"}',
         '{"a":1}',
         '["a"]',
         'null',
      ]
   ) {
      throws(() => parseDeclared(bad), Error, bad);
   }
});

Deno.test('pluginsRoot: XDG only when $XDG_DATA_HOME/omp exists', () => {
   deepStrictEqual(
      pluginsRoot({ XDG_DATA_HOME: '/x', HOME: '/h' }, true),
      '/x/omp/plugins',
   );
   deepStrictEqual(
      pluginsRoot({ XDG_DATA_HOME: '/x', HOME: '/h' }, false),
      '/h/.omp/plugins',
   );
   deepStrictEqual(pluginsRoot({ HOME: '/h' }, false), '/h/.omp/plugins');
});

// Writes a plugin root the way `omp plugin install` leaves it.
// The range in package.json is always `^0.0.0`, which differs from the real version.
// A test therefore fails if `readInstalled` reads that range. It must read the version in
// node_modules/<name>/package.json.
async function writePluginRoot(root: string, installed: Versions) {
   const dependencies = Object.fromEntries(
      Object.keys(installed).map((name) => [name, '^0.0.0']),
   );
   await Deno.mkdir(root, { recursive: true });
   await Deno.writeTextFile(
      join(root, 'package.json'),
      JSON.stringify({ dependencies }),
   );
   for (const [name, version] of Object.entries(installed)) {
      const dir = join(root, 'node_modules', name);
      await Deno.mkdir(dir, { recursive: true });
      await Deno.writeTextFile(
         join(dir, 'package.json'),
         JSON.stringify({ version }),
      );
   }
}

async function withTempDir(fn: (dir: string) => Promise<void>) {
   const dir = await Deno.makeTempDir({ prefix: 'omp-plugins-test-' });
   try {
      await fn(dir);
   } finally {
      await Deno.remove(dir, { recursive: true });
   }
}

Deno.test('readInstalled: reads versions from node_modules, not package.json ranges', async () => {
   await withTempDir(async (dir) => {
      await writePluginRoot(dir, { a: '1.2.3', '@s/b': '0.4.0' });
      deepStrictEqual(await readInstalled(dir), { a: '1.2.3', '@s/b': '0.4.0' });
   });
});

Deno.test('readInstalled: a missing root has no plugins', async () => {
   await withTempDir(async (dir) => {
      deepStrictEqual(await readInstalled(join(dir, 'nope')), {});
   });
});

Deno.test('readInstalled: a dependency without node_modules entry is not installed', async () => {
   await withTempDir(async (dir) => {
      await writePluginRoot(dir, { a: '1.0.0' });
      await Deno.writeTextFile(
         join(dir, 'package.json'),
         JSON.stringify({ dependencies: { a: '^1.0.0', ghost: '^1.0.0' } }),
      );
      deepStrictEqual(await readInstalled(dir), { a: '1.0.0' });
   });
});

Deno.test('readInstalled: a corrupt package.json is an error, not an empty root', async () => {
   await withTempDir(async (dir) => {
      await Deno.writeTextFile(join(dir, 'package.json'), '{not json');
      await rejects(readInstalled(dir));
   });
});

Deno.test('dirExists: true for a directory, false for a file or a missing path', async () => {
   await withTempDir(async (dir) => {
      await Deno.writeTextFile(join(dir, 'f'), '');
      deepStrictEqual(await dirExists(dir), true);
      deepStrictEqual(await dirExists(join(dir, 'f')), false);
      deepStrictEqual(await dirExists(join(dir, 'nope')), false);
   });
});

Deno.test('formatReport: lists only differences by default', () => {
   const declared = { a: '1.0.0', b: '2.0.0', c: '3.0.0' };
   const p = plan(declared, { a: '1.0.0', b: '1.0.0', x: '9.0.0' });
   deepStrictEqual(formatReport(p, false, declared, false), [
      'update  b@2.0.0 (installed: 1.0.0)',
      'install c@3.0.0',
      'extra   x',
   ]);
});

Deno.test('formatReport: verbose adds ok lines for plugins already in sync', () => {
   const declared = { a: '1.0.0', b: '2.0.0' };
   const p = plan(declared, { a: '1.0.0' });
   deepStrictEqual(formatReport(p, false, declared, true), [
      'ok      a@1.0.0',
      'install b@2.0.0',
   ]);
});

Deno.test('formatReport: prune turns extra into remove', () => {
   const p = plan({}, { x: '1.0.0' });
   deepStrictEqual(formatReport(p, true, {}, false), ['remove  x']);
});

// Runs main() against a temporary XDG data dir. It replaces omp and the output with fakes.
async function run(
   args: string[],
   opts: {
      declared: Versions;
      installed: Versions;
      failOmp?: boolean;
      home?: boolean;
   },
) {
   const result = {
      code: -1,
      out: [] as string[],
      errs: [] as string[],
      omp: [] as string[][],
   };
   await withTempDir(async (dir) => {
      const manifest = join(dir, 'plugins.json');
      await Deno.writeTextFile(manifest, JSON.stringify(opts.declared));
      const data = join(dir, 'data');
      const home = join(dir, 'home');
      const root = opts.home ? join(home, '.omp', 'plugins') : join(data, 'omp', 'plugins');
      await writePluginRoot(root, opts.installed);
      const env: Record<string, string> = { HOME: home, XDG_DATA_HOME: data };
      const deps: Deps = {
         omp: (...a) => {
            result.omp.push(a);
            return opts.failOmp ? Promise.reject(new Error('omp failed')) : Promise.resolve();
         },
         log: (line) => result.out.push(line),
         err: (line) => result.errs.push(line),
         env: (name) => env[name],
      };
      result.code = await main([args[0], manifest, ...args.slice(1)], deps);
   });
   return result;
}

Deno.test('main status: silent and 0 when in sync', async () => {
   const r = await run(['status'], { declared: { a: '1.0.0' }, installed: { a: '1.0.0' } });
   deepStrictEqual([r.code, r.out, r.omp], [0, [], []]);
});

Deno.test('main status: 1 and reports the difference', async () => {
   const r = await run(['status'], { declared: { a: '2.0.0' }, installed: { a: '1.0.0' } });
   deepStrictEqual([r.code, r.out], [1, ['update  a@2.0.0 (installed: 1.0.0)']]);
   deepStrictEqual(r.omp, []);
});

Deno.test('main status: --verbose lists ok plugins and still exits 0', async () => {
   const r = await run(['status', '--verbose'], { declared: { a: '1.0.0' }, installed: { a: '1.0.0' } });
   deepStrictEqual([r.code, r.out], [0, ['ok      a@1.0.0']]);
});

Deno.test('main status: an extra plugin fails only with --prune', async () => {
   const opts = { declared: {}, installed: { x: '1.0.0' } };
   deepStrictEqual((await run(['status'], opts)).code, 0);
   deepStrictEqual((await run(['status', '--prune'], opts)).code, 1);
});

Deno.test('main sync: installs only what differs, in declared order', async () => {
   const r = await run(['sync'], {
      declared: { a: '1.0.0', b: '2.0.0', c: '3.0.0' },
      installed: { a: '1.0.0', b: '1.0.0' },
   });
   deepStrictEqual(r.code, 0);
   deepStrictEqual(r.omp, [['plugin', 'install', 'b@2.0.0'], ['plugin', 'install', 'c@3.0.0']]);
});

Deno.test('main sync: does not call omp when in sync', async () => {
   const r = await run(['sync'], { declared: { a: '1.0.0' }, installed: { a: '1.0.0' } });
   deepStrictEqual([r.code, r.out, r.omp], [0, [], []]);
});

Deno.test('main sync: extras are uninstalled only with --prune', async () => {
   const opts = { declared: { a: '1.0.0' }, installed: { a: '1.0.0', x: '1.0.0' } };
   deepStrictEqual((await run(['sync'], opts)).omp, []);
   deepStrictEqual((await run(['sync', '--prune'], opts)).omp, [['plugin', 'uninstall', 'x']]);
});

Deno.test('main sync: a failing omp call fails the run', async () => {
   await rejects(
      run(['sync'], { declared: { a: '1.0.0' }, installed: {}, failOmp: true }),
      /omp failed/,
   );
});

Deno.test('main: reads ~/.omp/plugins when $XDG_DATA_HOME/omp does not exist', async () => {
   const r = await run(['status'], { declared: { a: '1.0.0' }, installed: { a: '1.0.0' }, home: true });
   deepStrictEqual([r.code, r.out], [0, []]);
});

Deno.test('main: usage errors return 2 and run nothing', async () => {
   for (const args of [['bogus'], ['status', '--bogus'], ['sync', '--prune', '--nope']]) {
      const r = await run(args, { declared: {}, installed: {} });
      deepStrictEqual([r.code, r.omp], [2, []]);
      deepStrictEqual(r.errs.length, 1);
   }
});

Deno.test('main: a missing manifest argument returns 2', async () => {
   const deps: Deps = { omp: () => Promise.resolve(), log: () => {}, err: () => {}, env: () => undefined };
   deepStrictEqual(await main(['status'], deps), 2);
});

Deno.test('main: an invalid manifest is an error', async () => {
   await withTempDir(async (dir) => {
      const manifest = join(dir, 'plugins.json');
      await Deno.writeTextFile(manifest, '{"a":"^1.0.0"}');
      const deps: Deps = { omp: () => Promise.resolve(), log: () => {}, err: () => {}, env: () => undefined };
      await rejects(main(['status', manifest], deps), /exact/);
   });
});

Deno.test('main: --help and -h print the help and exit 0', async () => {
   for (const args of [['--help'], ['-h'], ['status', '--help']]) {
      const out: string[] = [];
      const deps: Deps = {
         omp: () => Promise.reject(new Error('unexpected omp call')),
         log: (line) => out.push(line),
         err: () => {},
         env: () => undefined,
      };
      deepStrictEqual(await main(args, deps), 0);
      deepStrictEqual(out, [HELP]);
   }
});
