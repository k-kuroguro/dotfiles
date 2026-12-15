import { deepStrictEqual, throws } from "node:assert";
import { isInSync, parseDeclared, plan, pluginsRoot } from "./omp-plugins.ts";

Deno.test("plan: nothing to do when installed matches declared", () => {
  const p = plan({ a: "1.0.0" }, { a: "1.0.0" });
  deepStrictEqual(p, { install: [], extra: [] });
  deepStrictEqual(isInSync(p, true), true);
});

Deno.test("plan: installs missing plugins", () => {
  deepStrictEqual(plan({ a: "1.0.0" }, {}).install, [{ name: "a", version: "1.0.0", from: null }]);
});

Deno.test("plan: reinstalls on version mismatch, in either direction", () => {
  deepStrictEqual(plan({ a: "1.0.0" }, { a: "2.0.0" }).install, [{ name: "a", version: "1.0.0", from: "2.0.0" }]);
});

Deno.test("plan: undeclared plugins are extra, not installs", () => {
  const p = plan({}, { b: "1.0.0" });
  deepStrictEqual(p, { install: [], extra: ["b"] });
});

Deno.test("isInSync: extra plugins only count when pruning", () => {
  const p = plan({}, { b: "1.0.0" });
  deepStrictEqual(isInSync(p, false), true);
  deepStrictEqual(isInSync(p, true), false);
});

Deno.test("plan is idempotent: applying it yields an empty plan", () => {
  const declared = { a: "1.0.0", "@s/b": "0.2.3" };
  const first = plan(declared, { a: "0.9.0", c: "1.0.0" });
  const after = Object.fromEntries(first.install.map((i) => [i.name, i.version]));
  deepStrictEqual(plan(declared, after).install, []);
});

Deno.test("parseDeclared: accepts exact versions including prereleases", () => {
  deepStrictEqual(parseDeclared('{"a":"1.2.3","b":"0.1.0-beta.1"}'), { a: "1.2.3", b: "0.1.0-beta.1" });
});

Deno.test("parseDeclared: rejects ranges, tags and non-objects", () => {
  for (const bad of ['{"a":"^1.0.0"}', '{"a":"latest"}', '{"a":1}', '["a"]', "null"]) {
    throws(() => parseDeclared(bad), Error, bad);
  }
});

Deno.test("pluginsRoot: XDG only when $XDG_DATA_HOME/omp exists", () => {
  deepStrictEqual(pluginsRoot({ XDG_DATA_HOME: "/x", HOME: "/h" }, true), "/x/omp/plugins");
  deepStrictEqual(pluginsRoot({ XDG_DATA_HOME: "/x", HOME: "/h" }, false), "/h/.omp/plugins");
  deepStrictEqual(pluginsRoot({ HOME: "/h" }, false), "/h/.omp/plugins");
});
