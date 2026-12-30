// Everything that opens above the page of an account

import { h, icon, button, segment, search_field, number_field, dialog, toast, copy, save_file, with_tip, bar } from "./dom.js";
import { t, short, locale } from "./text.js";
import { accounts, send, now, list, entries, name_of, sorted_accounts, is_online, listen } from "./store.js";
import { live, refresh } from "./live.js";
import { picture, big } from "./pictures.js";
import { GAME } from "./game.js";
import { hive_view } from "./comb.js";
import { chart, chart_table } from "./chart.js";
import { report, to_png } from "./report.js";
import { control } from "./control.js";

const open = (options, ...content) => dialog({ close_text: t("close"), ...options }, ...content);
const file_name = (account, name) => `${name_of(account).replace(/[^\p{L}\p{N}_-]+/gu, "_")}-${name}.png`;
const matches = (name, query) => name.toLowerCase().includes(query.trim().toLowerCase());
export const share_link = (id) => `${location.origin}/s/${id}`;

/** Buttons with every account */
const account_tabs = (selected, choose) => (accounts.size < 2 ? null : h("div", { class: "tabs", role: "group" }, sorted_accounts().map((account) => h("button", {
	type: "button", "data-key": `tab-${account.id}`, "aria-pressed": String(account.id === selected), onclick: () => choose(account.id),
}, name_of(account)))));

export function ask({ title, text, field, value = "", action, kind = "main", secret = false }) {
	return new Promise((done) => {
		let answer = null;
		const input = field ? h("input", { type: secret ? "password" : "text", ...(secret ? { autocomplete: "new-password", minLength: 6, required: true } : {}), value, maxLength: 60, "aria-label": field, placeholder: field }) : null;
		const { box } = open({ title, size: "small", onclose: () => done(answer) }, h("form", { onsubmit(event) { event.preventDefault(); answer = input ? input.value : true; box.close(); } },
			text ? h("p", { class: "soft" }, text) : null, input, h("div", { class: "buttons" }, button(null, t("cancel"), () => box.close()), h("button", { class: `btn ${kind}` }, action))));
		input?.select();
	});
}
export async function rename(account) {
	const nick = await ask({ title: t("rename"), text: t("nick_text"), field: t("nick"), value: account.nick || account.name, action: t("save") });
	if (nick !== null) send({ type: "rename", id: account.id, nick: nick.trim() === account.name ? "" : nick });
}
export async function remove(ids) {
	if (ids.length && await ask({ title: t("remove_account"), text: t("remove_text"), action: t("remove"), kind: "danger" })) for (const id of ids) send({ type: "forget", id });
}
export async function unshare(share) {
	if (await ask({ title: share.title, text: t("unshare_text"), action: t("remove"), kind: "danger" })) send({ type: "unshare", share: share.id });
}

function hive(account, onclose) {
	const share = async () => {
		const title = await ask({ title: t("share"), text: t("share_text"), field: t("share_title"), action: t("share_make") });
		if (title === null) return;
		const stop = listen((names, id, message) => {
			if (!names.includes("shares") || !message?.added) return;
			stop(); copy(share_link(message.added), t("copied"));
		});
		send({ type: "share", id: account.id, title });
		setTimeout(stop, 10_000);
	};
	open({ title: t("hive"), below: name_of(account), name: "grid-3x3", onclose, actions: [button("share-2", t("share"), share)] }, live(["hive", "icons"], () => hive_view(account.state.hive), { id: account.id }));
}

let graph_tab = "report", range = "day", as_table = false;
function graph(account, onclose) {
	const last_hour = () => Math.floor(now() / 60) * 60 - 3600;
	let from = last_hour(), newest = true, shown = null;
	const move = (hours) => { from += hours * 3600; newest = from >= last_hour(); if (newest) from = last_hour(); shown = null; load(); refresh(["points"], account.id); };
	const load = () => send(graph_tab === "report" ? { type: "report", id: account.id, from } : { type: "history", id: account.id, range });
	const pick = (name, value) => { if (name === "tab") graph_tab = value; else range = value; load(); refresh(["points"], account.id); };
	const picture_of = async (use) => {
		const svg = body.querySelector("svg.report");
		if (!svg) return;
		try {
			await use(svg);
		} catch {
			toast(t("nothing"));
		}
	};
	const tools = () => h("div", { class: "tools" }, segment([["report", t("report")], ["history", t("history")]], graph_tab, (value) => pick("tab", value)),
		graph_tab === "report" ? [button("chevron-left", "", () => move(-1), { label: t("earlier") }),
			h("b", null, newest ? t("last_60") : new Date(from * 1000).toLocaleString(locale(), { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" })),
			button("chevron-right", "", () => move(1), { label: t("later"), disabled: newest })]
			: [segment(["hour", "day", "week", "all"].map((name) => [name, t(name)]), range, (value) => pick("range", value)), button(null, t(as_table ? "as_chart" : "as_table"), () => { as_table = !as_table; refresh(["points"], account.id); })]);
	const draw = () => {
		if (graph_tab === "report") {
			// The one before stays until the new one is there
			const data = shown = account.reports[from] ?? shown;
			if (!data) return [tools(), h("p", { class: "empty" }, "…")];
			const svg = report(account, data.from, data.minutes);
			return [tools(), svg ? h("div", { class: "report-box", "data-scroll": "report" }, svg) : h("p", { class: "empty" }, t("no_report"))];
		}
		const data = account.points[range];
		if (!data) return [tools(), h("p", { class: "empty" }, "…")];
		if (!data.points.length) return [tools(), h("p", { class: "empty" }, t("no_chart"))];
		const rates = data.points.map((p) => p.rate);
		return [tools(), as_table ? chart_table(data.points, data.seconds) : chart(data.points, { seconds: data.seconds, step: data.step, end: now(), width: Math.max(320, Math.min(innerWidth - 90, 1260)) }),
			h("p", { class: "soft small" }, t("average", short(rates.reduce((a, b) => a + b, 0) / rates.length), short(Math.max(...rates))))];
	};
	const timer = setInterval(() => { if (graph_tab === "report" && newest) { delete account.reports[from]; from = last_hour(); load(); } }, 60_000);
	const { body } = open({ title: t("graph"), below: name_of(account), name: "trending-up", size: "wide", onclose() { clearInterval(timer); onclose?.(); }, actions: [
		button("refresh-cw", "", load, { label: t("refresh") }),
		button("copy", t("copy"), () => picture_of(async (svg) => { await navigator.clipboard.write([new ClipboardItem({ "image/png": to_png(svg) })]); toast(t("copied_picture")); })),
		button("download", t("download"), () => picture_of(async (svg) => save_file(await to_png(svg), file_name(account, new Date(from * 1000).toISOString().slice(0, 13))))),
	] });
	load();
	body.append(live(["points", "report"], draw, { id: account.id }));
}

const tile = (kind, name, count, className = "", ...lines) => with_tip(h("span", { class: `tile ${className}`, tabIndex: 0, role: "img", "aria-label": count > 1 ? `${name} ×${count}` : name }, picture(kind, name), count > 1 ? h("b", null, count) : null), big(kind, name), ...lines);
const owners = (name) => sorted_accounts().filter((a) => a.state.stickers?.book?.[name] || a.state.stickers?.inbox?.[name]).map(name_of);

function stickers(account, onclose) {
	let selected = account.id, query = "", sort = "name", down = false, everywhere = false;
	const redraw = () => refresh(["stickers"]);
	const draw = () => {
		const target = accounts.get(selected) ?? account, data = target.state.stickers;
		const merged = (place) => {
			const counts = {};
			for (const a of everywhere ? accounts.values() : [target]) for (const [name, n] of entries(a.state.stickers?.[place])) counts[name] = (counts[name] ?? 0) + n;
			return Object.entries(counts).filter(([name]) => matches(name, query)).toSorted((a, b) => (sort === "count" ? b[1] - a[1] : 0) || a[0].localeCompare(b[0]))[down ? "toReversed" : "valueOf"]();
		};
		const column = (name, key, title, counts, total) => h("section", { class: "column" }, h("header", null, icon(name, 16, key), h("b", null, title), h("span", { class: "soft small" }, total)),
			h("div", { class: "tiles", "data-scroll": key }, counts.length ? counts.map(([sticker, n]) => tile("stickers", sticker, n, "have", everywhere ? t("owned_by", owners(sticker).join(", ")) : null)) : h("p", { class: "empty" }, t(data ? "nothing" : "not_yet"))));
		const book = merged("book"), inbox = merged("inbox"), sum = (counts) => counts.reduce((all, [, n]) => all + n, 0);
		const index = entries([...accounts.values()].find((a) => a.state.index)?.state.index);
		return [account_tabs(everywhere ? null : selected, (id) => { selected = id; everywhere = false; redraw(); }), h("div", { class: "columns three" },
			column("book", "book", t("book"), book, `${sum(book)}${data?.size && !everywhere ? `/${data.size}` : ""}`), column("inbox", "inbox", t("inbox"), inbox, sum(inbox)),
			h("section", { class: "column" }, h("header", null, icon("box", 16, "index"), h("b", null, t("index")), h("span", { class: "soft small" }, index.reduce((all, [, names]) => all + list(names).length, 0))),
				h("div", { class: "tiles-box", "data-scroll": "index" }, index.length ? index.map(([group, names]) => { const shown = list(names).filter((name) => matches(name, query)); return shown.length ? [h("h4", null, group), h("div", { class: "tiles" }, shown.map((name) => { const who = owners(name); return tile("stickers", name, 1, who.length ? "have" : "", who.length ? t("owned_by", who.join(", ")) : null); }))] : null; }) : h("p", { class: "empty" }, t("not_yet")))))];
	};
	const tools = h("div", { class: "tools" });
	const fill_tools = () => tools.replaceChildren(field, h("span", { class: "soft small" }, t("sort")), segment([["name", t("by_name")], ["count", t("by_count")]], sort, (value) => { sort = value; fill_tools(); redraw(); }),
		button(down ? "arrow-down" : "arrow-up", "", () => { down = !down; fill_tools(); redraw(); }, { label: t("sort") }), accounts.size > 1 ? button("user", t("check_alts"), () => { everywhere = !everywhere; redraw(); }) : "");
	const field = search_field(t("search_in", t("stickers").toLowerCase()), "", (value) => { query = value; redraw(); });
	fill_tools();
	open({ title: t("stickers"), below: name_of(account), name: "sticker", size: "wide", onclose }, tools, live(["stickers", "icons", "index"], draw));
}

const wishes = () => { try { return list(JSON.parse(localStorage.atlas_wishes ?? "[]")); } catch { return []; } };
export const is_wished = (name, stars) => wishes().some((wish) => wish.n === name && (stars ?? 5) >= wish.q);
const stars_text = (stars) => h("span", { class: stars >= 4 ? "up" : "" }, `${stars.toFixed(1)}★`);
export { stars_text };

function beequips(account, onclose) {
	let selected = account.id, query = "", place = "storage";
	const redraw = () => refresh(["beequips"]);
	const card = (file) => with_tip(h("div", { class: `beequip ${is_wished(file.n, file.q) ? "wished" : ""}`, tabIndex: 0 }, picture("beequips", file.n), h("b", null, file.n), h("small", { class: "soft" }, stars_text(file.q ?? 0), file.l ? ` Lvl ${file.l}` : "")),
		big("beequips", file.n), `${(file.q ?? 0).toFixed(1)}★`, file.b ? t("worn_by", `${file.b} Bee`) : null, file.u ? t("waxes", file.u) : null);
	const grid = (files, key) => h("div", { class: "beequips", "data-scroll": key }, files.length ? files.filter((file) => matches(file.n, query)).map(card) : h("p", { class: "empty" }, t("no_items")));
	const draw = () => {
		const data = (accounts.get(selected) ?? account).state.beequips;
		const [cased, stored, inbox] = [list(data?.case), list(data?.storage), list(data?.inbox)];
		return [account_tabs(selected, (id) => { selected = id; redraw(); }), !data ? h("p", { class: "empty" }, t("not_yet")) : h("div", { class: "columns" },
			h("section", { class: "column" }, h("header", null, icon("box", 16, "case"), h("b", null, t("case")), h("span", { class: "soft small" }, cased.length)), grid(cased, "case")),
			h("section", { class: "column" }, h("header", null, segment([["storage", `${t("storage")} ${stored.length}`, "package-open"], ["inbox", `${t("inbox")} ${inbox.length}`, "inbox"]], place, (value) => { place = value; redraw(); })), grid(place === "storage" ? stored : inbox, "stored")))];
	};
	const add = () => {
		const names = [...new Set([...Object.keys(GAME.beequips), ...[...accounts.values()].flatMap((a) => Object.keys(a.state.icons?.beequips ?? {}))])].sort();
		let stars = 0;
		const input = h("select", { "aria-label": t("beequip") }, names.map((name) => h("option", null, name)));
		const { box } = open({ title: t("wishlist"), size: "small" }, h("p", { class: "soft" }, t("wish_text")), h("label", { class: "field" }, t("beequip"), input), h("label", { class: "field" }, t("stars_from"), number_field(0, { max: 5, step: 0.5, label: t("stars_from"), change: (value) => { stars = value; } })),
			h("div", { class: "buttons" }, button(null, t("cancel"), () => box.close()), button("plus", t("add"), () => { if (input.value) localStorage.atlas_wishes = JSON.stringify([...wishes(), { n: input.value, q: stars }]); box.close(); refresh(["wishes", "beequips", "dapper"]); }, { kind: "main" })));
	};
	const wishlist = h("aside", null, h("header", null, h("h3", null, t("wishlist")), button("plus", t("add"), add, { kind: "main" })), live(["wishes", "icons"], () => (wishes().length ? h("ul", null, wishes().map((wish, i) => h("li", null, picture("beequips", wish.n), h("span", { class: "grow" }, wish.n, h("small", { class: "soft" }, ` ${wish.q}★+`)),
		button("trash-2", "", () => { localStorage.atlas_wishes = JSON.stringify(wishes().toSpliced(i, 1)); refresh(["wishes", "beequips", "dapper"]); }, { kind: "ghost", label: t("remove") })))) : h("p", { class: "empty" }, t("no_items")))));
	open({ title: t("beequips"), below: name_of(account), name: "barcode", size: "wide", onclose }, h("div", { class: "with-side" }, wishlist, h("div", { class: "grow" }, search_field(t("search_in", t("beequips").toLowerCase()), "", (value) => { query = value; redraw(); }), live(["beequips", "icons"], draw))));
}

function inventory(account, onclose) {
	let selected = account.id, query = "", all = false;
	const redraw = () => refresh(["items"]);
	const draw = () => {
		const targets = all ? [...accounts.values()] : [accounts.get(selected) ?? account], counts = {}, gains = {};
		for (const target of targets) {
			for (const [name, n] of entries(target.state.items)) counts[name] = (counts[name] ?? 0) + n;
			for (const [name, n] of entries(target.state.gains)) gains[name] = (gains[name] ?? 0) + n;
		}
		const items = Object.entries(counts).filter(([name, n]) => n > 0 && matches(name, query)).toSorted((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]));
		return [all ? null : account_tabs(selected, (id) => { selected = id; redraw(); }), items.length ? h("div", { class: "items", "data-scroll": "items" }, items.map(([name, n]) => h("div", { class: "item" }, picture("items", name), h("div", null, h("span", { class: "soft small" }, name), h("div", null, h("b", null, short(n)), gains[name] ? h("small", { class: gains[name] > 0 ? "up" : "down" }, ` ${gains[name] > 0 ? "+" : ""}${short(gains[name])}`) : null)))))
			: h("p", { class: "empty" }, t(Object.keys(counts).length ? "nothing" : "not_yet"))];
	};
	const tools = h("div", { class: "tools" });
	const field = search_field(t("search_in", t("inventory").toLowerCase()), "", (value) => { query = value; redraw(); });
	const fill = () => tools.replaceChildren(field, accounts.size > 1 ? segment([["one", t("one_account")], ["all", t("all_accounts")]], all ? "all" : "one", (value) => { all = value === "all"; fill(); redraw(); }) : "");
	fill();
	open({ title: t("full_inventory"), below: name_of(account), name: "package", onclose }, tools, live(["items", "gains", "icons"], draw));
}

function control_dialog(account, onclose) {
	const stop = listen((names, id, message) => { if (id === account.id && names.includes("values")) body.querySelector(".control")?.on_values(message.values); });
	const { body } = open({ title: t("control"), below: name_of(account), name: "sliders-horizontal", onclose() { stop(); onclose?.(); } });
	if (account.has_menu && !account.menu) send({ type: "menu", id: account.id });
	body.append(live(["menu", "init"], () => {
		const target = accounts.get(account.id) ?? account;
		if (!target.has_menu) return [h("h3", null, t("no_control")), h("p", { class: "soft" }, t("no_control_text"))];
		if (!target.menu) { send({ type: "menu", id: account.id }); return h("p", { class: "empty" }, "…"); }
		return control(target, () => is_online(accounts.get(account.id)), (message) => send({ id: account.id, ...message }));
	}, { id: account.id }));
}

export const VIEWS = { hive, graph, stickers, beequips, inventory, control: control_dialog };
export { bar };
