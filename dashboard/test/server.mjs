// node test/server.mjs [url], against `wrangler dev` with test/discord.mjs
import assert from "node:assert/strict";
import { randomInt } from "node:crypto";
import { sign_in } from "./user.mjs";

const url = process.argv[2] ?? "http://127.0.0.1:8787";
const person = () => String(randomInt(1e9, 2e14));
const me = person(), user = await sign_in(url, me), { key, cookie } = user;
const push = async (body, k = key) => {
	const r = await fetch(`${url}/api/push`, { method: "POST", headers: { "X-Dashboard-Key": k, "Content-Type": "application/json" }, body: typeof body === "string" ? body : JSON.stringify(body) });
	return { status: r.status, ...(await r.json()) };
};
const watch = (c, origin = url) => new Promise((resolve, reject) => {
	const ws = new WebSocket(`${url.replace("http", "ws")}/api/ws`, { headers: { Cookie: c, Origin: origin } });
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

// Signing in
{
	const get = (path, options = {}) => fetch(`${url}${path}`, { redirect: "manual", ...options });
	assert.equal(user.id, me); assert.match(user.name, /<b>/); assert.match(key, new RegExp(`^${me}x[0-9a-f]{40}$`));
	for (const c of ["", "__Host-atlas=x", `__Host-atlas=${me}.${"0".repeat(64)}`, cookie.replace(me, "12345")]) {
		assert.equal((await get("/api/me", { headers: { Cookie: c } })).status, 401); await assert.rejects(watch(c));
	}
	await assert.rejects(watch(cookie, "https://evil.example"), "another page can't listen");
	assert.equal((await get("/api/key", { method: "POST", headers: { Cookie: cookie, Origin: "https://evil.example" } })).status, 403);
	assert.equal((await get("/api/sign-out", { method: "POST", headers: { Cookie: cookie } })).status, 403);
	// A code without the state of this browser
	assert.match((await get(`/api/callback?code=${me}&state=abc`)).headers.get("location"), /login=failed/);
	assert.match((await get(`/api/callback?code=${me}&state=abc`, { headers: { Cookie: "__Host-atlas_state=abd" } })).headers.get("location"), /login=failed/);
	const wrong = await get("/api/callback?code=nope&state=abc", { headers: { Cookie: "__Host-atlas_state=abc" } });
	assert.match(wrong.headers.get("location"), /login=failed/); assert.ok(!wrong.headers.getSetCookie().some((c) => /^__Host-atlas=/.test(c)));
	assert.equal((await get("/api/callback?error=access_denied")).headers.get("location"), "/");
	const login = await get("/api/login"); assert.match(login.headers.get("location"), /scope=identify/); assert.match(login.headers.getSetCookie()[0], /HttpOnly; Secure; SameSite=Lax/);

	const p = person(), one = await sign_in(url, p), two = await sign_in(url, p);
	assert.equal(one.key, two.key, "the same key on every device"); assert.notEqual(one.cookie, two.cookie);
	assert.equal((await push({ id: "5", name: "Mine" }, one.key)).status, 200);
	assert.equal((await push({ id: "5" }, one.key.slice(0, -1) + (one.key.endsWith("0") ? "1" : "0"))).status, 401);
	assert.equal((await push({ id: "5" }, key.replace(me, p))).status, 401, "the key of someone else");
	const a1 = await watch(one.cookie), a2 = await watch(two.cookie); assert.equal((await a1.next("init")).accounts[0].name, "Mine"); await a2.next("init");
	const post = (path, c) => get(path, { method: "POST", headers: { Cookie: c, Origin: url } });
	const changed = await (await post("/api/key", one.cookie)).json(); assert.notEqual(changed.key, one.key);
	assert.equal((await push({ id: "5" }, one.key)).status, 401, "the old key is off"); assert.equal((await push({ id: "5", name: "Mine" }, changed.key)).full, false, "nothing is lost");
	await a1.next("state"); await a2.next("state");
	await post("/api/sign-out", one.cookie); await a1.next("signed_out");
	assert.equal((await get("/api/me", { headers: { Cookie: one.cookie } })).status, 401); assert.equal((await get("/api/me", { headers: { Cookie: two.cookie } })).status, 200);
	a1.queue.length = 0; a1.send({ type: "logs", id: "5" }); await push({ id: "5", name: "Mine" }, changed.key); await a2.next("state"); assert.deepEqual(a1.queue, [], "signed out sees nothing");
	const three = await sign_in(url, p); assert.equal(three.key, changed.key);
	await post("/api/sign-out?everywhere", three.cookie); await a2.next("signed_out"); assert.equal((await get("/api/me", { headers: { Cookie: two.cookie } })).status, 401);
	assert.equal((await push({ id: "5" }, changed.key)).status, 200, "the script goes on");
}

let r = await push({ id: "1", name: "Bee", state: { live: { honey: 1 }, hive: [1] }, logs: [{ t, n: 1, l: "Info", s: "hello" }], samples: [{ t: t - 60, h: 5, r: 10, p: 1 }] });
assert.equal(r.status, 200); assert.equal(r.full, true); assert.equal(r.next, 15); assert.deepEqual(r.commands, []);

const a = await watch(cookie);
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
const again = await watch(cookie); assert.equal((await again.next("init")).accounts[0].nick, "n".repeat(39), "the script doesn't change it"); again.ws.close();

// A shared hive stays the same and is gone when it is removed
await push({ id: "1", name: "Bee", control: true, state: { hive: { cells: [], slots: 30 } } });
a.send({ type: "share", id: "1", title: "<b>Blue</b>" }); m = await a.next("shares");
const shared = m.added; assert.match(shared, /^[0-9a-f]{24}$/); assert.equal(m.shares.length, 1);
await push({ id: "1", name: "Bee", control: true, state: { hive: { cells: [], slots: 50 } } });
let share = await (await fetch(`${url}/api/share/${shared}`)).json();
assert.equal(share.title, "<b>Blue</b>"); assert.equal(share.hive.slots, 30); assert.ok(!JSON.stringify(share).includes("Bee"));
const other = await watch((await sign_in(url, person())).cookie); other.send({ type: "unshare", share: shared });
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

// Someone else sees nothing
const b = await watch((await sign_in(url, person())).cookie); assert.deepEqual((await b.next("init")).accounts, []);

const many = Array.from({ length: 200 }, (_, n) => ({ t: t + 1, n, l: "Info", s: `line ${n}` }));
for (let i = 0; i < 6; i++) await push({ id: "1", name: "Bee", logs: many.map((l) => ({ ...l, t: t + 1 + i })) });
a.send({ type: "logs", id: "1" }); assert.equal((await a.next("all_logs")).logs.length, 1000);
assert.equal((await push({ id: "1", state: { big: "x".repeat(450_000) } })).status, 413);
assert.equal((await push("x".repeat(700_000))).status, 413);
for (let i = 2; i <= 20; i++) assert.equal((await push({ id: String(i) })).status, 200);
assert.equal((await push({ id: "21" })).status, 403);
a.send({ type: "forget", id: "1" }); assert.equal((await a.next("forgot")).id, "1");
for (let i = 2; i <= 20; i++) { a.send({ type: "forget", id: String(i) }); assert.equal((await a.next("forgot")).id, String(i)); }
a.ws.close(); b.ws.close();
console.log("server ok");
process.exit(0);
