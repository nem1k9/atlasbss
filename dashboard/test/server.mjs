// node test/server.mjs [url], against `wrangler dev`
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";

const url = process.argv[2] ?? "http://127.0.0.1:8787";
const key = randomBytes(20).toString("hex");
const push = async (body, k = key) => {
	const r = await fetch(`${url}/api/push`, { method: "POST", headers: { "X-Dashboard-Key": k, "Content-Type": "application/json" }, body: typeof body === "string" ? body : JSON.stringify(body) });
	return { status: r.status, ...(await r.json()) };
};
const watch = (k) => new Promise((resolve, reject) => {
	const ws = new WebSocket(`${url.replace("http", "ws")}/api/ws`, ["atlas", k]);
	const queue = [], waiting = [];
	ws.onmessage = (e) => { const m = JSON.parse(e.data); const i = waiting.findIndex((w) => w.type === m.type); if (i >= 0) waiting.splice(i, 1)[0].done(m); else queue.push(m); };
	ws.onerror = () => reject(new Error("refused"));
	const next = (type) => new Promise((done, fail) => { const i = queue.findIndex((m) => m.type === type); if (i >= 0) return done(queue.splice(i, 1)[0]); waiting.push({ type, done }); setTimeout(() => fail(new Error(`no ${type}`)), 3000).unref(); });
	ws.onopen = () => resolve({ ws, next, send: (m) => ws.send(JSON.stringify(m)), queue });
});

const t = Math.floor(Date.now() / 1000);
assert.equal((await push({ id: "1" }, "short")).status, 401);
assert.equal((await push("{nope")).status, 400);
assert.equal((await push({ id: "a" })).status, 400);
await assert.rejects(watch("short"));

let r = await push({ id: "1", name: "Bee", state: { live: { honey: 1 }, hive: [1] }, logs: [{ t, n: 1, l: "Info", s: "hello" }], samples: [{ t: t - 60, h: 5, r: 10, p: 1 }] });
assert.equal(r.status, 200); assert.equal(r.full, true); assert.equal(r.next, 15); assert.deepEqual(r.commands, []);

const a = await watch(key);
let m = await a.next("init");
assert.equal(m.accounts[0].name, "Bee"); assert.deepEqual(m.accounts[0].state.hive, [1]);

r = await push({ id: "1", name: "Bee", control: true, state: { live: { honey: 2 } }, logs: [{ t, n: 1, l: "Info", s: "hello" }, { t, n: 2, l: "Warn", s: "<b>x</b>" }] });
assert.equal(r.next, 3); assert.equal(r.full, false); assert.equal(r.menu, true, "asks for the menu");
assert.deepEqual((await a.next("state")).state, { live: { honey: 2 } });
m = await a.next("logs"); assert.equal(m.logs.length, 1, "no duplicates"); assert.equal(m.logs[0].text, "<b>x</b>");

// No menu yet: commands are ignored
a.send({ type: "command", id: "1", command: { id: "c0", type: "set", setting: "x", value: true } });
r = await push({ id: "1", name: "Bee", control: true, menu: { menu: [] }, values: { x: false } });
assert.deepEqual(r.commands, []); assert.equal((await a.next("menu")).values.x, false);

a.send({ type: "command", id: "1", command: { id: "c1", type: "set", setting: "x", value: true, evil: 1 } });
a.send({ type: "command", id: "1", command: { id: "c2", type: "eval", setting: "x" } });
await new Promise((done) => setTimeout(done, 200));
r = await push({ id: "1", name: "Bee", control: true });
assert.deepEqual(r.commands, [{ id: "c1", type: "set", setting: "x", value: true }]);
r = await push({ id: "1", name: "Bee", control: true, values: { x: true }, replies: [{ id: "c1", status: "success", message: "" }] });
assert.deepEqual(r.commands, [], "only once");
assert.equal((await a.next("reply")).command, "c1"); assert.equal((await a.next("values")).values.x, true);

a.send({ type: "history", id: "1", range: "day" }); m = await a.next("history"); assert.equal(m.points.length, 1); assert.equal(m.points[0].rate, 10);
a.send({ type: "logs", id: "1" }); m = await a.next("all_logs"); assert.deepEqual(m.logs.map((l) => l.text), ["hello", "<b>x</b>"]);

const base = Math.floor((t - 7200) / 600) * 600;
await push({ id: "1", name: "Bee", control: true, samples: [10, 70, 130].map((n, i) => ({ t: base + n, h: i, r: i * 10, p: 0 })) });
a.send({ type: "history", id: "1", range: "day" }); m = await a.next("history");
assert.deepEqual(m.points.find((p) => p.t === base), { t: base, honey: 2, rate: 10, pollen: 0 }, "one point for every 10 minutes");

// Turned off in the script: nothing can be controlled anymore
await push({ id: "1", name: "Bee" });
a.send({ type: "command", id: "1", command: { id: "c3", type: "press", setting: "x" } });
await new Promise((done) => setTimeout(done, 200));
r = await push({ id: "1", name: "Bee" }); assert.deepEqual(r.commands, []);

// Another key sees nothing
const b = await watch(randomBytes(20).toString("hex")); assert.deepEqual((await b.next("init")).accounts, []);

const many = Array.from({ length: 200 }, (_, n) => ({ t: t + 1, n, l: "Info", s: `line ${n}` }));
for (let i = 0; i < 6; i++) await push({ id: "1", name: "Bee", logs: many.map((l) => ({ ...l, t: t + 1 + i })) });
a.send({ type: "logs", id: "1" }); assert.equal((await a.next("all_logs")).logs.length, 1000);
assert.equal((await push({ id: "1", state: { big: "x".repeat(450_000) } })).status, 413);
assert.equal((await push("x".repeat(700_000))).status, 413);
for (let i = 2; i <= 20; i++) assert.equal((await push({ id: String(i) })).status, 200);
assert.equal((await push({ id: "21" })).status, 403);
a.send({ type: "forget", id: "1" }); assert.equal((await a.next("forgot")).id, "1");
await push({ id: "2", forget: true }); assert.equal((await a.next("forgot")).id, "2");
for (let i = 3; i <= 20; i++) await push({ id: String(i), forget: true });
a.ws.close(); b.ws.close();
console.log("server ok");
process.exit(0);
