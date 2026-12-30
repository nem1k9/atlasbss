// node test/server.mjs [url], against `wrangler dev`
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";

const url = process.argv[2] ?? "http://127.0.0.1:8787";
const key = randomBytes(20).toString("hex");
const push = async (body, k = key) => {
	const r = await fetch(`${url}/api/push`, { method: "POST", headers: { "X-Dashboard-Key": k, "Content-Type": "application/json" }, body: typeof body === "string" ? body : JSON.stringify(body) });
	return { status: r.status, ...(await r.json()) };
};
const watch = (k, token) => new Promise((resolve, reject) => {
	const ws = new WebSocket(`${url.replace("http", "ws")}/api/ws`, ["atlas", k, ...(token ? [token] : [])]);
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

// The hourly report has what happened in every minute
const hour = t - 3600;
await push({ id: "1", name: "Bee", control: true, samples: [{ t: hour + 60, h: 9, r: 1, p: 1, d: { a: "ggcc", h: [1, 2], b: [], u: { Haste: [1, 2] }, f: "Rose Field" } }, { t: hour + 120, h: 9, r: 1, p: 1, d: { a: "x".repeat(7000) } }] });
a.send({ type: "report", id: "1", from: hour }); m = await a.next("report");
assert.equal(m.from, hour); assert.equal(m.first, hour + 60);
assert.equal(m.minutes.find((x) => x.t === hour + 60).detail.f, "Rose Field");
assert.equal(m.minutes.find((x) => x.t === hour + 120).detail, null, "too long");

a.send({ type: "rename", id: "1", nick: ` ${"n".repeat(60)}` }); assert.equal((await a.next("nick")).nick, "n".repeat(39));
await push({ id: "1", name: "Bee", control: true });
const again = await watch(key); assert.equal((await again.next("init")).accounts[0].nick, "n".repeat(39), "the script doesn't change it"); again.ws.close();

// A shared hive stays the same and is gone when it is removed
await push({ id: "1", name: "Bee", control: true, state: { hive: { cells: [], slots: 30 } } });
a.send({ type: "share", id: "1", title: "<b>Blue</b>" }); m = await a.next("shares");
const shared = m.added; assert.match(shared, /^[0-9a-f]{24}$/); assert.equal(m.shares.length, 1);
await push({ id: "1", name: "Bee", control: true, state: { hive: { cells: [], slots: 50 } } });
let share = await (await fetch(`${url}/api/share/${shared}`)).json();
assert.equal(share.title, "<b>Blue</b>"); assert.equal(share.hive.slots, 30); assert.ok(!JSON.stringify(share).includes("Bee"));
const other = await watch(randomBytes(20).toString("hex")); other.send({ type: "unshare", share: shared });
await new Promise((done) => setTimeout(done, 200)); assert.equal((await fetch(`${url}/api/share/${shared}`)).status, 200, "only the owner removes it"); other.ws.close();
a.send({ type: "unshare", share: shared }); assert.deepEqual((await a.next("shares")).shares, []);
assert.equal((await fetch(`${url}/api/share/${shared}`)).status, 404); assert.equal((await fetch(`${url}/api/share/..%2Fx`)).status, 404);

// Pictures
assert.equal((await fetch(`${url}/api/icons?ids=abc`)).status, 400);
const icons = await (await fetch(`${url}/api/icons?ids=1471882621,abc`)).json();
assert.match(icons["1471882621"], /^https:\/\/tr\.rbxcdn\.com\//);
// Every page of the site is the same file
assert.match(await (await fetch(`${url}/account/1`)).text(), /<!doctype html>/i);

// Turned off in the script: nothing can be controlled anymore
await push({ id: "1", name: "Bee" });
a.send({ type: "command", id: "1", command: { id: "c3", type: "press", setting: "x" } });
await new Promise((done) => setTimeout(done, 200));
r = await push({ id: "1", name: "Bee" }); assert.deepEqual(r.commands, []);

// A password: the link alone shows nothing
{
	const k = randomBytes(20).toString("hex"), wait = (ms) => new Promise((done) => setTimeout(done, ms)), right = "a".repeat(64), wrong = "b".repeat(64);
	await push({ id: "5", name: "Secret", state: { live: { honey: 1 } } }, k);
	const owner = await watch(k); assert.equal((await owner.next("init")).password, false);
	const guest = await watch(k); await guest.next("init"); 
	owner.send({ type: "password", proof: "short" }); owner.send({ type: "password", proof: right });
	const { token } = await owner.next("token"); assert.match(token, /^[0-9a-f]{64}$/);
	assert.equal((await guest.next("locked")).again, true); await wait(300); assert.ok(guest.ws.readyState > 1, "the others are out"); guest.queue.length = 0;
	for (const bad of [undefined, wrong]) {
		const stranger = await watch(k, bad); await stranger.next("locked");
		for (const type of ["logs", "history", "report", "menu", "share", "forget"]) stranger.send({ type, id: "5" });
		stranger.send({ type: "password", proof: null });
		await push({ id: "5", name: "Secret", state: { live: { honey: 2 } }, logs: [{ t, n: 1, l: "Info", s: "hidden" }] }, k);
		await wait(300); assert.deepEqual(stranger.queue, [], "sees nothing"); stranger.ws.close();
	}
	assert.deepEqual(guest.queue, [], "the old connection gets nothing more");
	assert.equal((await owner.next("state")).state.live.honey, 2, "the owner still sees it");
	const known = await watch(k, token); assert.equal((await known.next("init")).accounts[0].name, "Secret"); known.ws.close();
	const phone = await watch(k); await phone.next("locked"); phone.send({ type: "unlock", proof: wrong }); assert.equal((await phone.next("denied")).wait, 0);
	phone.send({ type: "unlock", proof: right }); const second = (await phone.next("token")).token; assert.notEqual(second, token); phone.ws.close();
	const again = await watch(k, second); assert.equal((await again.next("init")).password, true); again.ws.close();
	const robot = await watch(k); await robot.next("locked"); for (let i = 0; i < 12; i++) robot.send({ type: "unlock", proof: wrong });
	for (let i = 0; i < 10; i++) assert.equal((await robot.next("denied")).wait, 0); assert.ok((await robot.next("denied")).wait > 0);
	robot.send({ type: "unlock", proof: right }); await robot.next("denied"); assert.ok((await robot.next("denied")).wait > 0, "also the right one"); robot.ws.close();
	const still = await watch(k, token); await still.next("init"); still.send({ type: "password", proof: right }); await still.next("token");
	const old = await watch(k, second); await old.next("locked"); old.ws.close();
	still.send({ type: "password", proof: null }); assert.equal((await still.next("token")).token, null);
	const free = await watch(k); await free.next("init"); free.ws.close(); still.ws.close(); owner.ws.close();
	await push({ id: "5", forget: true }, k);
}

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
