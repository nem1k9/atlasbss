import { h, bar, toast, hide_tip } from "./dom.js";
import { t, short, duration, task_name, language, switch_language } from "./text.js";
import { chart, chart_table } from "./chart.js";
import { comb, comb_keys, describe, rarity_of } from "./comb.js";
import { control, on_reply } from "./control.js";

const app = document.getElementById("app");
const KEY = /^[A-Za-z0-9]{32,64}$/;
const TABS = ["overview", "hive", "quests", "items", "logs", "control"];
const OFFLINE_SECONDS = 50;

const accounts = new Map();
let key = null, socket = null, connected = false, retry = 1000, offset = 0, loaded = false;
let selected = null, tab = TABS.includes(sessionStorage.atlas_tab) ? sessionStorage.atlas_tab : "overview";
let range = "hour", table = false, query = "", level = "all";
let slots = [];

const server_now = () => Date.now() / 1000 + offset;
const current = () => accounts.get(selected);
const online = (account = current()) => !!account && connected && server_now() - account.seen < OFFLINE_SECONDS;
const send = (message) => { if (socket?.readyState === 1) socket.send(JSON.stringify({ id: selected, ...message })); };
const list = (value) => (Array.isArray(value) ? value : []);
const map = (value) => Object.entries(value && !Array.isArray(value) ? value : {});
const section = (name) => current()?.state?.[name];

/* connection */
function connect() {
	const mine = new WebSocket(`${location.protocol === "https:" ? "wss" : "ws"}://${location.host}/api/ws`, ["atlas", key]);
	socket = mine;
	let alive = Date.now();
	const ping = setInterval(() => {
		if (Date.now() - alive > 45_000) mine.close();
		else if (mine.readyState === 1) mine.send("ping");
	}, 15_000);
	mine.onmessage = (event) => {
		alive = Date.now();
		if (event.data !== "pong" && socket === mine) receive(JSON.parse(event.data));
	};
	mine.onclose = () => {
		clearInterval(ping);
		if (socket !== mine) return;
		connected = false;
		refresh("status");
		setTimeout(() => { if (socket === mine) connect(); }, retry);
		retry = Math.min(retry * 2, 30_000);
	};
}

function receive(message) {
	const account = accounts.get(message.id);
	if (message.type === "init") {
		connected = loaded = true; retry = 1000; offset = message.now - Date.now() / 1000;
		for (const id of [...accounts.keys()]) if (!message.accounts.some((a) => a.id === id)) accounts.delete(id);
		for (const { id, ...data } of message.accounts) accounts.set(id, { points: {}, logs: [], values: {}, ...accounts.get(id), ...data, has_menu: data.menu, menu: null });
		if (!accounts.has(selected)) selected = accounts.has(localStorage.atlas_account) ? localStorage.atlas_account : message.accounts.toSorted((a, b) => b.seen - a.seen)[0]?.id ?? null;
		request(); draw();
	} else if (message.type === "state") {
		if (!account) {
			accounts.set(message.id, { id: message.id, points: {}, logs: [], values: {}, menu: null, name: message.name, seen: message.seen, state: message.state, has_menu: message.menu });
			if (!selected) { selected = message.id; request(); }
			draw();
			return;
		}
		offset = message.seen - Date.now() / 1000;
		Object.assign(account.state, message.state);
		const menu_changed = account.has_menu !== message.menu;
		Object.assign(account, { name: message.name, seen: message.seen, has_menu: message.menu });
		if (message.id !== selected) return refresh("status");
		if (menu_changed && tab === "control") { if (!message.menu) account.menu = null; draw(); }
		refresh("status", ...Object.keys(message.state));
	} else if (!account) {
		return;
	} else if (message.type === "sample") {
		account.points.hour?.points.push({ t: message.sample.t, ...message.sample });
		if (message.id === selected) { if (range === "hour") refresh("points"); else if (Math.random() < 0.2) send({ type: "history", range }); }
	} else if (message.type === "history") {
		account.points[message.range] = message;
		if (message.id === selected && message.range === range) refresh("points");
	} else if (message.type === "all_logs") {
		account.logs = message.logs;
		if (message.id === selected) refresh("logs");
	} else if (message.type === "logs") {
		account.logs = account.logs.concat(message.logs).slice(-1000);
		if (message.id === selected) refresh("logs");
	} else if (message.type === "menu") {
		Object.assign(account, { menu: message.menu, values: message.values, has_menu: true });
		if (message.id === selected && tab === "control") draw();
	} else if (message.type === "values") {
		Object.assign(account.values, message.values);
		if (message.id === selected) document.querySelector(".control")?.on_values(message.values);
	} else if (message.type === "reply") {
		on_reply(message);
	} else if (message.type === "forgot") {
		accounts.delete(message.id);
		if (selected === message.id) selected = [...accounts.keys()][0] ?? null;
		request(); draw();
	}
}
function request() {
	if (!selected) return;
	send({ type: "history", range });
	send({ type: "logs" });
	if (tab === "control") send({ type: "menu" });
}

/* parts of the page that are drawn again when their data changes */
function slot(depends, render, tag = "div", props = null) {
	const element = h(tag, props);
	const entry = { depends, fill() { const result = render(); element.replaceChildren(...[result].flat().filter(Boolean)); tick(element); } };
	slots.push(entry); entry.fill();
	return element;
}
const refresh = (...names) => { for (const entry of slots) if (entry.depends.some((name) => names.includes(name))) entry.fill(); };

/** Counts down on its own until the time `ends` */
const left = (ends, done = t("ready")) => h("span", { class: "num", "data-ends": ends, "data-done": done });
function tick(root = document) {
	for (const element of root.querySelectorAll("[data-ends]")) {
		const seconds = Number(element.dataset.ends) - server_now();
		element.textContent = seconds > 0 ? duration(seconds) : element.dataset.done;
	}
}
setInterval(() => tick(), 1000);
setInterval(() => refresh("status"), 10_000);

const row = (name, value, share) => share === undefined
	? h("li", { class: "row" }, h("span", null, name), h("span", null, value))
	: h("li", { class: "row wide" }, h("div", { class: "pair" }, h("span", null, name), h("span", null, value)), bar(share));
const group = (title, depends, render) => h("section", null, h("h2", null, title), slot(depends, render));
const rows = (entries, empty) => entries.length ? h("ul", null, entries) : h("p", { class: "empty" }, empty);

/* overview */
function now_line() {
	const live = section("live") ?? {};
	const title = !online() ? t("away") : !live.farming ? t("paused") : live.field && ["set_field", undefined, null].includes(live.task) ? t("farming", live.field) : live.task ? task_name(live.task) : live.field ? t("farming", live.field) : t("online");
	const below = online() ? [live.status, live.note].filter(Boolean).join(" ") : t("seen", duration(server_now() - (current()?.seen ?? 0)));
	return [h("h1", { class: "now" }, title), h("p", { class: "soft" }, below), online() || !connected ? null
		: h("button", { type: "button", class: "link", onclick: () => send({ type: "forget" }) }, t("forget"))];
}
function facts() {
	const live = section("live") ?? {};
	const fact = (name, value, extra) => value === undefined || value === null || value === "" ? null : h("div", null, h("dt", null, name), h("dd", null, value), extra);
	const share = live.capacity > 0 ? live.pollen / live.capacity : 0;
	return h("dl", { class: "facts" },
		fact(t("honey"), short(live.honey)), fact(t("per_hour"), live.rate), fact(t("last_hour"), live.hour), fact(t("session"), live.gain),
		fact(t("bag"), `${Math.round(share * 100)}%`, bar(share)), fact(t("uptime"), live.uptime), live.balloon > 0 ? fact(t("balloon"), short(live.balloon)) : null,
		typeof live.clock === "number" ? fact(t("clock"), live.clock >= 18 || live.clock < 6 ? t("night") : t("daytime")) : null, fact(t("players"), live.players));
}
function graph() {
	const data = current()?.points[range];
	const pick = h("div", { class: "seg", role: "group" }, ["hour", "day", "week", "all"].map((name) => h("button", { type: "button", "aria-pressed": String(range === name), onclick() {
		range = name; send({ type: "history", range }); refresh("points");
	} }, t(name))));
	const head = h("div", { class: "head" }, h("h2", null, t("chart")), pick);
	if (!data) return [head, h("div", { class: "chart" }, h("p", { class: "empty" }, "…"))];
	const points = data.points;
	const box = h("div", { class: "chart" });
	const width = Math.max(300, Math.round((document.querySelector(".over > :first-child")?.clientWidth || Math.min(innerWidth - 40, 780)) - 28));
	box.append(!points.length ? h("p", { class: "empty" }, t("no_chart")) : table ? chart_table(points, data.seconds) : chart(points, { seconds: data.seconds, step: data.step, end: server_now(), width }));
	const average = points.reduce((sum, p) => sum + p.rate, 0) / (points.length || 1), best = Math.max(...points.map((p) => p.rate), 0);
	return [head, box, points.length ? h("div", { class: "pair small", }, h("span", { class: "soft" }, t("average", short(average), short(best))),
		h("button", { type: "button", class: "link", onclick() { table = !table; refresh("points"); } }, t(table ? "as_chart" : "as_table"))) : null];
}
const hive_part = () => {
	const hive = section("hive");
	return hive?.cells?.length ? [comb({ cells: hive.cells, slots: hive.slots ?? 0 }), comb_keys(hive)] : h("p", { class: "empty" }, t("no_hive"));
};
function planters() {
	return rows(list(section("planters")).map((p) => {
		const value = p.e ? left(p.e, t("grown")) : `${p.p}%`;
		return row(h("span", null, p.n, h("span", { class: "soft small" }, ` ${p.f}`)), h("span", null, value), p.p / 100);
	}), t("no_planters"));
}
const nectars = () => rows(list(section("live")?.nectars).map((n) => row(n.n, left(n.e), (n.e - server_now()) / 86400)), t("no_nectars"));
const buffs = () => rows(list(section("live")?.buffs).map((b) => row(b.c > 1 ? `${b.n} ×${b.c}` : b.n, left(b.e))), t("no_buffs"));
const bosses = () => h("ul", null, list(section("live")?.bosses).map((b) => row(b.n, b.s === "Ready" ? h("span", { class: "up" }, t("ready")) : b.s)));
const toys = () => rows(list(section("toys")).filter((toy) => toy.e > server_now()).toSorted((a, b) => a.e - b.e).slice(0, 12).map((toy) => row(toy.n, left(toy.e))), t("no_toys"));
function times() {
	const all = map(section("live")?.tasks).toSorted((a, b) => b[1] - a[1]), total = all.reduce((sum, [, n]) => sum + n, 0);
	return h("ul", null, all.slice(0, 8).map(([name, seconds]) => row(task_name(name), `${duration(seconds)}, ${Math.round(seconds / total * 100)}%`, seconds / all[0][1])));
}

function overview() {
	return h("main", null,
		h("div", { class: "over" },
			h("div", null, slot(["status", "live"], now_line), slot(["live"], facts), slot(["points"], graph),
				h("div", { class: "cols" }, group(t("planters"), ["planters"], planters), group(t("buffs"), ["live"], buffs))),
			slot(["hive"], hive_part, "aside", { class: "side" })),
		h("div", { class: "cols" },
			group(t("nectars"), ["live"], nectars), group(t("bosses"), ["live"], bosses), group(t("toys"), ["toys"], toys), group(t("doing_time"), ["live"], times)),
		h("section", { class: "cols" }, h("div", null, h("h2", null, t("recent")), slot(["logs"], () => log_lines((current()?.logs ?? []).slice(-6))),
			h("button", { type: "button", class: "link", onclick: () => go("logs") }, t("more")))));
}

/* hive */
function hive_info() {
	const cells = list(section("hive")?.cells);
	if (!cells.length) return null;
	const kinds = {};
	for (const bee of cells) (kinds[bee.t] ??= []).push(bee);
	const totals = section("totals") ?? {};
	return [h("dl", { class: "facts" },
		h("div", null, h("dt", null, t("bees")), h("dd", null, `${cells.length} / ${section("hive").slots}`)),
		h("div", null, h("dt", null, t("average_level")), h("dd", null, (cells.reduce((sum, bee) => sum + bee.l, 0) / cells.length).toFixed(1))),
		h("div", null, h("dt", null, t("gifted")), h("dd", null, cells.filter((bee) => bee.g).length)),
		totals.stickers !== undefined ? h("div", null, h("dt", null, t("stickers")), h("dd", null, totals.stickers)) : null),
	h("h2", null, t("by_kind")),
	h("ul", null, Object.entries(kinds).toSorted((a, b) => b[1].length - a[1].length || a[0].localeCompare(b[0])).map(([name, bees]) => row(
		h("span", null, `${name} ×${bees.length}`, h("span", { class: "soft small" }, ` ${rarity_of(name)}`)),
		h("span", { class: "num soft" }, bees.map((bee) => `${bee.l}${bee.g ? "★" : ""}`).join(" ")))))];
}
const hive = () => h("main", { class: "hive" }, slot(["hive"], hive_part), slot(["hive", "totals"], hive_info));

/* quests */
function quests() {
	return h("main", null, slot(["quests"], () => {
		const groups = new Map();
		for (const quest of list(section("quests"))) groups.set(quest.t, [...(groups.get(quest.t) ?? []), quest]);
		if (!groups.size) return h("p", { class: "empty" }, t("no_quests"));
		return h("div", { class: "quests" }, [...groups].map(([title, tasks]) => h("section", null, h("h2", null, title), h("ul", null, tasks.map((quest) => h("li", { class: "row wide" },
			h("div", { class: "pair" }, h("span", null, quest.d), h("span", { class: `tag ${quest.s}` }, `${Math.floor((quest.p || 0) * 100)}%, ${t(quest.s)}`)), bar(quest.p),
			quest.r ? h("p", { class: "soft small" }, quest.r) : null))))));
	}));
}

/* items */
function items() {
	const field = h("input", { type: "search", placeholder: t("search"), "aria-label": t("search"), value: query, oninput() { query = field.value; refresh("items"); } });
	const entries = (name, draw) => map(section(name)).filter(([item]) => item.toLowerCase().includes(query.trim().toLowerCase())).map(draw);
	return h("main", null, h("div", { class: "tools" }, field),
		slot(["items", "gains"], () => {
			if (!map(section("items")).length) return h("p", { class: "empty" }, t("no_items"));
			const gains = entries("gains", (e) => e).toSorted((a, b) => b[1] - a[1]), owned = entries("items", (e) => e).toSorted((a, b) => a[0].localeCompare(b[0]));
			if (!gains.length && !owned.length) return h("p", { class: "empty" }, t("nothing"));
			return [
				gains.length ? h("section", null, h("h2", null, t("gained")), h("ul", { class: "items" }, gains.map(([name, n]) => h("li", null, h("span", null, name), h("span", { class: `num ${n > 0 ? "up" : "down"}` }, `${n > 0 ? "+" : "-"}${short(Math.abs(n))}`))))) : null,
				owned.length ? h("section", null, h("h2", { class: "gap" }, t("owned")), h("ul", { class: "items" }, owned.map(([name, n]) => h("li", null, h("span", null, name), h("span", { class: "num" }, n.toLocaleString(language)))))) : null,
			];
		}));
}

/* logs */
function log_lines(logs, days) {
	if (!logs.length) return h("p", { class: "empty" }, t("no_logs"));
	let day = "";
	return h("div", { class: days ? "" : "logs-short" }, logs.flatMap((log) => {
		const date = new Date(log.t * 1000), name = date.toLocaleDateString(language, { day: "numeric", month: "long" });
		const head = days && name !== day ? h("p", { class: "day" }, name) : null;
		day = name;
		return [head, h("p", { class: `log ${log.level}` }, h("time", { dateTime: date.toISOString() }, date.toLocaleTimeString(language, { hour: "2-digit", minute: "2-digit", second: "2-digit" })), h("span", null, log.text))];
	}).filter(Boolean));
}
function logs() {
	const field = h("input", { type: "search", placeholder: t("search"), "aria-label": t("search"), value: query, oninput() { query = field.value; refresh("logs"); } });
	const pick = h("div", { class: "seg" });
	const fill_pick = () => pick.replaceChildren(...["all", "problems"].map((name) => h("button", { type: "button", "aria-pressed": String(level === name), onclick() { level = name; fill_pick(); refresh("logs"); } }, t(name === "all" ? "all_levels" : "problems"))));
	fill_pick();
	const box = h("div", { class: "logs", tabIndex: 0 });
	let first = true;
	slots.push({ depends: ["logs"], fill() {
		const bottom = first || box.scrollHeight - box.scrollTop - box.clientHeight < 40;
		const text = query.trim().toLowerCase();
		box.replaceChildren(log_lines((current()?.logs ?? []).filter((log) => (level === "all" || log.level === "Warn" || log.level === "Error") && log.text.toLowerCase().includes(text)), true));
		if (bottom) requestAnimationFrame(() => { box.scrollTop = box.scrollHeight; });
		first = false;
	} });
	slots.at(-1).fill();
	return h("main", null, h("div", { class: "tools" }, field, pick), box);
}

/* control */
function control_page() {
	const account = current();
	if (!account.has_menu) return h("main", null, h("h2", null, t("no_control")), h("p", { class: "empty" }, t("no_control_text")));
	if (!account.menu) return h("main", null, h("p", { class: "empty" }, "…"));
	return h("main", null, control(account, () => online(account), send));
}

/* frame */
function go(name) {
	if (tab !== name) query = "";
	tab = sessionStorage.atlas_tab = name;
	if (tab === "control" && current()?.has_menu && !current().menu) send({ type: "menu" });
	draw();
	scrollTo(0, 0);
}
function sign_out() {
	delete localStorage.atlas_key; delete localStorage.atlas_account;
	const old = socket; socket = null; old?.close();
	key = selected = null; loaded = connected = false; accounts.clear(); draw();
}
const language_button = () => h("button", { type: "button", class: "link", onclick() { switch_language(); draw(); } }, t("language"));

function entry() {
	const field = h("input", { type: "password", autocomplete: "off", "aria-label": t("entry_key"), placeholder: t("entry_key"), required: true });
	return h("main", { class: "entry" }, h("img", { src: "icon.svg", alt: "", width: 56, height: 56 }), h("h1", null, t("entry")),
		h("ol", null, h("li", null, t("entry_1")), h("li", null, t("entry_2")), h("li", null, t("entry_3"))),
		h("form", { onsubmit(event) { event.preventDefault(); if (!start(field.value.trim().replace(/^.*#/, ""))) toast(t("bad_key")); } }, field, h("button", { class: "push main" }, t("open"))),
		h("p", null, h("br"), language_button()));
}
function draw() {
	hide_tip(); slots = [];
	document.documentElement.lang = language;
	if (!key) return app.replaceChildren(entry());

	const top = h("header", { class: "top" }, h("div", { class: "brand" }, h("img", { src: "icon.svg", alt: "" }), "Atlas"),
		slot(["status"], () => [...accounts].map(([id, account]) => h("button", { type: "button", class: "person", "aria-pressed": String(id === selected), title: online(account) ? t("online") : t("offline"), onclick() {
			selected = localStorage.atlas_account = id; request(); draw();
		} }, h("span", { class: `dot ${online(account) ? "on" : ""}` }), account.name, h("span", { class: "soft small" }, online(account) ? t("online") : t("offline")))), "div", { class: "people" }),
		h("div", { class: "end" }, language_button(), h("button", { type: "button", class: "link", onclick: sign_out }, t("exit"))));
	const notice = slot(["status"], () => connected || !loaded ? null : h("p", { class: "soft", role: "status" }, t("reconnecting")));
	if (!current()) return app.replaceChildren(top, notice, h("main", { class: "entry" }, loaded ? [h("h1", null, t("waiting")), h("p", { class: "soft" }, t("waiting_text"))] : h("p", { class: "soft" }, "…")));

	const menu = h("nav", null, TABS.map((name) => h("button", { type: "button", "aria-current": name === tab ? "page" : null, onclick: () => go(name) }, t(name))));
	const page = { overview, hive, quests, items, logs, control: control_page }[tab]();
	app.replaceChildren(top, menu, notice, page);
	refresh("points");
	menu.querySelector("[aria-current]")?.scrollIntoView({ block: "nearest", inline: "center" });
}
function start(value) {
	if (!KEY.test(value)) return false;
	key = localStorage.atlas_key = value;
	draw(); connect();
	return true;
}

let resize;
addEventListener("resize", () => { clearTimeout(resize); resize = setTimeout(() => refresh("points"), 150); });
function from_link() {
	const value = location.hash.slice(1);
	if (!value) return false;
	// Not left in the address, so that it isn't on a screenshot
	history.replaceState(null, "", location.pathname);
	if (!KEY.test(value)) return false;
	const old = socket; socket = null; old?.close();
	accounts.clear(); selected = null; loaded = connected = false;
	return start(value);
}
addEventListener("hashchange", from_link);
if (!from_link() && !start(localStorage.atlas_key ?? "")) draw();
