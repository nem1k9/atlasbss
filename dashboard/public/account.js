// The page of one account

import { h, icon, button, bar, segment, with_tip } from "./dom.js";
import { t, short, duration, clock, task_name, day_time, only_time } from "./text.js";
import { send, now, list, entries, is_online, status_of, name_of, settings, reload } from "./store.js";
import { live, refresh, left } from "./live.js";
import { picture, big, guess, NECTARS } from "./pictures.js";
import { mini_comb } from "./comb.js";
import { spark } from "./chart.js";
import { rename, remove, is_wished, stars_text } from "./dialogs.js";
import { go } from "./router.js";
import { GAME } from "./game.js";

export const status = (account) => {
	const kind = status_of(account);
	return h("span", { class: `status ${kind}` }, icon({ on: "circle-check", away: "circle-alert", off: "circle-x" }[kind], 15), kind === "on" ? t("online") : t("ago", duration(now() - account.seen).split(" ")[0]));
};

const FIELDS = { "Pine Tree Forest": "Comforting", "Bamboo Field": "Comforting", "Dandelion Field": "Comforting", "Rose Field": "Motivating", "Spider Field": "Motivating", "Stump Field": "Motivating", "Mushroom Field": "Motivating", "Pumpkin Patch": "Satisfying", "Pineapple Patch": "Satisfying", "Sunflower Field": "Satisfying", "Coconut Field": "Refreshing", "Strawberry Field": "Refreshing", "Blue Flower Field": "Refreshing", "Pepper Patch": "Invigorating", "Mountain Top Field": "Invigorating", "Cactus Field": "Invigorating", "Clover Field": "Invigorating" };
export const ORDER = Object.keys(NECTARS);
export const nectar_share = (nectar) => Math.max(0, Math.min(1, (nectar.e - now()) / 86400));

const closed = new Set(JSON.parse(sessionStorage.atlas_closed ?? "[]"));
const flip = (set, name, storage) => { if (!set.delete(name)) set.add(name); sessionStorage[storage] = JSON.stringify([...set]); };

/** A part with a title that can be closed. `render` returns null if there is nothing to show */
function section(account, id, name, depends, render, side) {
	return live([...depends, "sections"], () => {
		const content = render();
		if (!content) return null;
		const is_closed = closed.has(id);
		return h("section", { class: `part part-${id}` }, h("header", null, h("h2", null, h("button", { type: "button", "data-key": id, "aria-expanded": String(!is_closed), onclick() { flip(closed, id, "atlas_closed"); refresh(["sections"]); } },
			icon(is_closed ? "chevron-right" : "chevron-down", 18, "soft"), icon(name, 20, `color-${id}`), t(id), typeof content.count === "number" ? h("small", null, content.count) : null)), side?.()), is_closed ? null : content.body ?? content);
	}, { id: account.id });
}

function now_line(account) {
	const data = account.state.live ?? {}, online = is_online(account);
	const title = !online ? t("away") : !data.farming ? t("paused") : data.task && data.task !== "set_field" ? task_name(data.task) : data.field ? t("farming", data.field) : t("online");
	const share = data.capacity > 0 ? data.pollen / data.capacity : 0;
	const fact = (name, value) => (value === undefined || value === null || value === "" ? null : h("span", null, `${name} `, h("b", null, value)));
	const place = data.farming && data.field ? picture(GAME.photos[data.field] ? "photos" : "fields", data.field, "place") : null;
	return h("div", { class: "now" }, place, h("div", { class: "grow" }, h("b", null, title), online && data.status ? h("p", { class: "soft small" }, data.status) : null),
		h("div", { class: "now-facts soft small" }, h("span", { class: "now-bag" }, `${t("bag")} `, h("b", null, `${Math.round(share * 100)}%`), bar(share, "good")), fact(t("last_hour"), data.hour), fact(t("session"), data.gain), data.balloon > 0 ? fact(t("balloon"), short(data.balloon)) : null,
			typeof data.clock === "number" ? h("span", null, h("b", null, t(data.clock >= 18 || data.clock < 6 ? "night" : "daytime"))) : null, fact(t("players"), data.players)));
}

let level = "all", all_logs = false;
function logs(account) {
	const LEVELS = { Warn: ["triangle-alert", "warn"], Error: ["circle-x", "bad"] };
	const box = h("div", { class: "table-box logs", tabIndex: 0 });
	const fill = () => {
		if (!account.logs) return;
		const lines = account.logs.filter((log) => level === "all" || LEVELS[log.level]).toReversed();
		const shown = all_logs || innerWidth > 760 ? lines : lines.slice(0, 5);
		box.replaceChildren(lines.length ? h("table", null, h("thead", null, h("tr", null, h("th", null, t("timestamp")), h("th", null, t("message")))), h("tbody", null, shown.map((log) => h("tr", null,
			h("td", { class: "num soft" }, h("span", { class: "long" }, day_time(log.t)), h("span", { class: "short" }, only_time(log.t))), h("td", null, h("span", { class: "line" }, icon(LEVELS[log.level]?.[0] ?? "info", 15, LEVELS[log.level]?.[1] ?? "info"), guess(log.text, "small-pic"), h("span", null, log.text)))))))
			: h("p", { class: "empty" }, t("no_logs")), lines.length > 5 ? h("button", { type: "button", class: "more", onclick() { all_logs = !all_logs; fill(); } }, icon(all_logs ? "chevron-up" : "chevron-down"), `${t(all_logs ? "show_less" : "show_all")} `, h("span", { class: "soft" }, all_logs ? "" : lines.length)) : "");
	};
	// Not a normal part of the page, the table keeps its place when a line is added
	const part = live(["logs"], () => { fill(); return box; }, { id: account.id });
	return { part, fill };
}

const amulets = (account) => { const all = list(account.state.amulets); return all.length ? h("div", { class: "amulets" }, all.map((amulet) => with_tip(h("button", { type: "button", "aria-label": `${amulet.n}: ${list(amulet.d).join(", ")}` }, picture("amulets", amulet.n)), big("amulets", amulet.n), ...list(amulet.d)))) : null; };
function blender(account) {
	const order = account.state.blender;
	return order ? h("div", { class: "card blender" }, picture("items", order.n, "big"), h("div", { class: "grow" }, h("div", { class: "pair" }, h("b", null, order.n), h("span", { class: "num soft small" }, `${order.c} / ${order.a}`)), bar(order.c / order.a, "white"), h("p", { class: "soft small line" }, icon("clock", 13), left(order.e)))) : null;
}
function dapper(account) {
	const offers = list(account.state.dapper).filter((offer) => offer.e > now());
	return offers.length ? h("div", { class: "cards" }, offers.map((offer) => h("div", { class: `card offer ${is_wished(offer.n, offer.q) ? "wished" : ""}` }, picture("beequips", offer.n, "big"), h("div", null, h("b", null, offer.n, offer.q !== undefined ? [" ", stars_text(offer.q)] : null),
		h("p", { class: "soft small line" }, icon("clock", 13), left(offer.e)), list(offer.cost).length ? h("p", { class: "soft small costs" }, list(offer.cost).map((cost) => h("span", { class: "line" }, picture("items", cost.n, "tiny"), `${short(cost.a)} ${cost.n}`))) : null, offer.locked ? h("p", { class: "bad small line" }, icon("lock", 13), t("locked")) : offer.sold ? h("p", { class: "up small line" }, icon("check-check", 13), t("sold")) : null)))) : null;
}

const folded = new Set(), without_done = new Set();
let hide_done = localStorage.atlas_hide_done === "1";
function quests(account) {
	const all = list(account.state.quests).filter((quest) => Array.isArray(quest.k));
	if (!account.state.quests) return null;
	if (!all.length) return { count: 0, body: h("p", { class: "empty" }, t("no_quests")) };
	const redraw = () => refresh(["quests"], account.id);
	const card = (quest) => {
		const done = quest.k.filter((task) => task.s === "Done").length, is_folded = folded.has(quest.t), hidden = hide_done || without_done.has(quest.t);
		return h("article", { class: "card quest" }, h("header", null, h("button", { type: "button", "data-key": `quest-${quest.t}`, "aria-expanded": String(!is_folded), onclick() { if (!folded.delete(quest.t)) folded.add(quest.t); redraw(); } },
			picture("npcs", quest.n ?? "", "npc"), h("span", { class: "grow" }, h("b", null, quest.t), h("small", { class: "soft" }, quest.n)), h("span", { class: "soft" }, `${done}/${quest.k.length}`), icon(is_folded ? "chevron-right" : "chevron-down", 16, "soft"))),
		is_folded ? null : h("ul", { "data-scroll": quest.t }, quest.k.filter((task) => !hidden || task.s !== "Done").map((task) => (task.s === "Done"
			? h("li", { class: "done" }, icon("circle-check", 15), guess(task.d, "small-pic"), h("span", null, task.d))
			: h("li", null, icon("circle", 15, "soft"), h("div", { class: "grow" }, h("div", { class: "pair" }, h("span", { class: "with-pic" }, guess(task.d, "small-pic"), h("span", null, task.d)), h("span", { class: "num soft small" }, task.a > 0 ? `${short(task.c)} / ${short(task.a)}` : `${Math.floor(task.p * 100)}%`)), bar(task.p, "quest-bar"),
				h("small", { class: `state ${task.s}` }, t(task.s), task.r ? `: ${task.r}` : ""))))), done && !hide_done ? h("li", { class: "center" }, h("button", { type: "button", class: "btn ghost", onclick() { if (!without_done.delete(quest.t)) without_done.add(quest.t); redraw(); } }, icon(hidden ? "eye" : "eye-off"), `${t(hidden ? "show_completed" : "hide_completed")} ${done}`)) : null));
	};
	const every = all.every((quest) => folded.has(quest.t));
	const columns = innerWidth > 1240 ? 3 : innerWidth > 900 ? 2 : 1, piles = Array.from({ length: columns }, () => ({ size: 0, cards: [] }));
	// The next one goes under the shortest column
	for (const quest of all) {
		const pile = piles.reduce((a, b) => (b.size < a.size ? b : a));
		pile.cards.push(card(quest)); pile.size += folded.has(quest.t) ? 1 : 2 + quest.k.length;
	}
	return { count: all.length, body: [h("div", { class: "tools between" }, h("label", { class: "check" }, h("input", { type: "checkbox", checked: hide_done, "data-key": "hide-done", onchange(event) { hide_done = event.target.checked; localStorage.atlas_hide_done = hide_done ? "1" : "0"; redraw(); } }), t("hide_done")),
		button(null, t(every ? "expand_all" : "collapse_all"), () => { for (const quest of all) every ? folded.delete(quest.t) : folded.add(quest.t); redraw(); })), h("div", { class: "piles" }, piles.map((pile) => h("div", null, pile.cards)))] };
}

function ring(nectar) {
	const share = nectar ? nectar_share(nectar) : 0, name = nectar.n, color = NECTARS[name];
	return h("div", { class: "card nectar" }, h("p", { class: "line" }, picture("buffs", `${name} Nectar`), name), h("div", { class: "ring", style: { background: `conic-gradient(${color} ${share * 360}deg, #333 0)` } }, h("div", null, h("b", null, share > 0 ? left(nectar.e, "words", "0%") : "–"), h("small", { class: "soft" }, `${Math.round(share * 100)}%`))));
}
const nectars = (account) => { if (!account.state.live?.nectars) return null; const all = list(account.state.live.nectars); return h("div", { class: "nectars" }, ORDER.map((name) => ring(all.find((n) => n.n === name) ?? { n: name, e: 0 }))); };
function planters(account) {
	if (!account.state.planters) return null;
	const all = list(account.state.planters);
	return all.length ? h("div", { class: "cards" }, all.map((planter) => { const nectar = FIELDS[planter.f]; return h("div", { class: "card planter" }, picture("items", planter.n, "big"), h("div", { class: "grow" }, h("b", null, planter.n), h("p", { class: "soft small line" }, nectar ? picture("buffs", `${nectar} Nectar`, "tiny") : null, picture("fields", planter.f, "tiny"), planter.f)),
		h("div", { class: "end" }, h("p", { class: "line" }, icon("clock", 14, "soft"), h("b", null, planter.e ? left(planter.e, "clock") : planter.p >= 100 ? t("ready") : "?")), h("small", { class: planter.p >= 100 ? "up" : "soft" }, `${Math.floor(planter.p)}%`)), bar(planter.p / 100, "good")); })) : h("p", { class: "empty" }, t("no_planters"));
}
const chips = (items) => h("div", { class: "chips" }, items);
const chip = (image, name, value) => h("div", { class: "chip" }, image, h("span", { class: "grow" }, name), h("span", { class: "soft small" }, value));
const buffs = (account) => { if (!account.state.live?.buffs) return null; const all = list(account.state.live.buffs).filter((buff) => buff.e > now()); return all.length ? chips(all.map((buff) => chip(picture("buffs", buff.n), buff.c > 1 ? `${buff.n} ×${buff.c}` : buff.n, left(buff.e)))) : h("p", { class: "empty" }, t("no_buffs")); };
const bosses = (account) => { const all = list(account.state.live?.bosses); return all.length ? chips(all.map((boss) => chip(picture("bosses", boss.n), boss.n, boss.s === "Ready" ? h("span", { class: "up" }, t("ready")) : boss.s))) : null; };
const toys = (account) => { if (!account.state.toys) return null; const all = list(account.state.toys).filter((toy) => toy.e > now()).toSorted((a, b) => a.e - b.e); return all.length ? chips(all.map((toy) => chip(picture("toys", toy.n), toy.n, left(toy.e)))) : h("p", { class: "empty" }, t("no_toys")); };
function time_spent(account) {
	const all = entries(account.state.live?.tasks).toSorted((a, b) => b[1] - a[1]), total = all.reduce((sum, [, n]) => sum + n, 0);
	return total ? h("div", { class: "card times" }, all.slice(0, 8).map(([name, seconds]) => h("div", null, h("div", { class: "pair small" }, h("span", null, task_name(name)), h("span", { class: "soft" }, `${duration(seconds)}, ${Math.round(seconds / total * 100)}%`)), bar(seconds / all[0][1])))) : null;
}
function inventory(account) {
	if (!account.state.items) return null;
	const gains = entries(account.state.gains).toSorted((a, b) => b[1] - a[1]);
	const most = entries(account.state.items).filter(([, n]) => n > 0).toSorted((a, b) => b[1] - a[1]).slice(0, 36);
	return h("div", { class: "card changes" }, most.length ? h("div", { class: "item-tiles" }, most.map(([name, n]) => with_tip(h("span", { class: "tile", tabIndex: 0, role: "img", "aria-label": `${name}: ${short(n)}` }, picture("items", name), h("b", null, short(n))), big("items", name), n.toLocaleString("en-US")))) : null, h("p", { class: "label" }, t("changes")), gains.length ? h("div", { class: "change-list" }, gains.slice(0, 40).map(([name, n]) => h("div", { class: "change" }, picture("items", name), h("div", { class: "grow" }, h("b", null, name), h("small", { class: "soft line" }, icon("package", 12), short(account.state.items[name] ?? 0))), h("span", { class: `num ${n > 0 ? "up" : "down"}` }, icon(n > 0 ? "arrow-up" : "arrow-down", 14), short(Math.abs(n)))))) : h("p", { class: "empty" }, t("no_changes")));
}

export function account_page(account) {
	if (!account.logs) send({ type: "logs", id: account.id });
	if (!account.points.day) send({ type: "history", id: account.id, range: "day" });
	const open = (view) => go(`/account/${account.id}?view=${view}`);
	const view = (id, name, depends, below, preview) => live(depends, () => h("button", { type: "button", class: `view ${id}`, "data-key": id, onclick: () => open(id) }, h("span", { class: "view-head" }, h("span", { class: "view-icon" }, icon(name, 20)), h("span", null, h("b", null, t(id)), h("small", { class: "soft" }, below()))), h("span", { class: "preview", "aria-hidden": "true" }, preview() ?? null)), { id: account.id });
	const row = (kind, names) => (names.length ? h("span", { class: "pics" }, names.map((entry) => picture(kind, entry))) : null);
	const cells = () => list(account.state.hive?.cells);
	const best = () => [...list(beequip()?.case), ...list(beequip()?.storage)].toSorted((a, b) => (b.q ?? 0) - (a.q ?? 0)).slice(0, 5).map((file) => file.n);
	const count = (name, value, color) => h("span", { class: "line" }, icon(name, 13, color), value ?? "?");
	const total = (counts) => entries(counts).reduce((sum, [, n]) => sum + n, 0);
	const { sticker, beequip } = { sticker: () => account.state.stickers, beequip: () => account.state.beequips };
	const stat = (id, name, short_name, value) => h("div", { class: `stat ${id}` }, h("p", { class: "label" }, h("span", { class: "long" }, name), h("span", { class: "short" }, short_name), icon({ honey: "hand-coins", rate: "trending-up", uptime: "activity" }[id], 18)), h("b", null, value));
	const log = logs(account);
	return h("div", { class: "account" },
		h("header", { class: "page-head" }, h("a", { href: "/", class: "btn ghost only", "aria-label": t("back") }, icon("chevron-left", 22)), live(["name", "status"], () => [h("h1", null, name_of(account), button("pencil", "", () => rename(account), { kind: "ghost", label: t("rename") })), h("p", { class: "line" }, status(account), settings.streamer ? null : h("span", { class: "soft small" }, `@${account.name}`))], { id: account.id, class: "grow" }), button("refresh-cw", t("refresh"), reload)),
		h("div", { class: "views" }, view("hive", "grid-3x3", ["hive"], () => t("bees_of", cells().length, account.state.hive?.slots ?? "?"), () => (cells().length ? mini_comb(account.state.hive, true) : null)),
			view("graph", "trending-up", ["points"], () => t("day"), () => spark(account.points.day?.points)),
			view("stickers", "sticker", ["stickers", "icons"], () => [count("book", total(sticker()?.book), "book"), count("inbox", total(sticker()?.inbox), "inbox")], () => row("stickers", Object.keys({ ...sticker()?.book, ...sticker()?.inbox }).slice(0, 5))),
			view("beequips", "barcode", ["beequips", "icons"], () => [count("box", beequip() && list(beequip().case).length, "case"), count("package-open", beequip() && list(beequip().storage).length, "index"), count("inbox", beequip() && list(beequip().inbox).length, "inbox")], () => row("beequips", best())),
			view("inventory", "package", ["items", "icons"], () => t("kinds_n", entries(account.state.items).filter(([, n]) => n > 0).length), () => row("items", entries(account.state.items).toSorted((a, b) => b[1] - a[1]).slice(0, 5).map(([name]) => name))),
			view("control", "sliders-horizontal", ["menu", "live", "status"], () => t(account.has_menu ? "control_on" : "control_off"), () => { const data = account.state.live ?? {}; return h("span", { class: "pics" }, data.field ? picture("fields", data.field) : null, h("span", { class: data.farming ? "up small" : "soft small" }, `Autofarm: ${t(data.farming ? "is_on" : "is_off")}`)); })),
		live(["live"], () => { const data = account.state.live ?? {}; return [stat("honey", t("current_honey"), t("honey"), short(data.honey)), stat("rate", t("per_hour"), t("per_hour_short"), data.rate ? `${String(data.rate).toLowerCase()}/${t("h")}` : "?"), stat("uptime", t("uptime"), t("uptime"), data.uptime ?? "?")]; }, { id: account.id, class: "stats" }),
		live(["live", "status"], () => now_line(account), { id: account.id }),
		section(account, "logs", "logs", [], () => log.part, () => segment([["all", t("all_levels")], ["problems", t("problems")]], level, (value) => { level = value; log.fill(); refresh(["sections"]); })),
		section(account, "amulets", "gem", ["amulets", "icons"], () => amulets(account)),
		section(account, "blender", "blend", ["blender", "icons"], () => blender(account)),
		section(account, "dapper", "store", ["dapper", "icons"], () => dapper(account)),
		section(account, "quests", "list-checks", ["quests"], () => quests(account)),
		section(account, "nectars", "clock", ["live", "icons"], () => nectars(account)),
		section(account, "planters", "sprout", ["planters", "icons"], () => planters(account)),
		section(account, "buffs", "zap", ["live"], () => buffs(account)),
		section(account, "bosses", "skull", ["live"], () => bosses(account)),
		section(account, "toys", "timer", ["toys"], () => toys(account)),
		section(account, "time_spent", "chart-pie", ["live"], () => time_spent(account)),
		section(account, "inventory", "package", ["items", "gains", "icons"], () => inventory(account), () => button("package", t("view_inventory"), () => open("inventory"))),
		h("div", { class: "center" }, button("trash-2", t("remove_account"), () => remove([account.id]), { kind: "danger" })));
}
export { clock };
