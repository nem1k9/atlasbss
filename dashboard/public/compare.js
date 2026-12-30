// Two hives next to each other, and the page of a shared one

import { h, icon, button, segment, dialog, toast } from "./dom.js";
import { t, locale } from "./text.js";
import { accounts, store, list, name_of, sorted_accounts } from "./store.js";
import { live, refresh } from "./live.js";
import { comb, mini_comb, composition, facts, kinds, bee_row, hive_view } from "./comb.js";
import { share_link, unshare } from "./dialogs.js";

const saved = () => { try { return list(JSON.parse(localStorage.atlas_hives ?? "[]")); } catch { return []; } };
const store_saved = (hives) => { localStorage.atlas_hives = JSON.stringify(hives); refresh(["library"]); };
export async function load_share(text) {
	const id = String(text).trim().match(/[0-9a-f]{24}$/)?.[0];
	if (!id) return null;
	const answer = await fetch(`/api/share/${id}`).catch(() => null);
	return answer?.ok ? answer.json() : null;
}

// They never change, so each one is only loaded once
const known = new Map();
function shared_preview(id, wide) {
	const box = h("span", { class: "shared-hive" });
	if (!known.has(id)) known.set(id, load_share(id));
	known.get(id).then((share) => { if (share) box.append(mini_comb(share.hive, wide)); else known.delete(id); });
	return box;
}

// Stay the same while the person looks at other pages
const chosen = [null, null];
let tab = "compare";
const redraw = () => refresh(["compare"]);

function choose(i) {
	let from = accounts.size ? "accounts" : "saved";
	const use = (title, hive) => { chosen[i] = { title, hive }; box.close(); redraw(); };
	const from_share = async (id) => { const share = await load_share(id); if (share) use(share.title, share.hive); else toast(t("no_share")); };
	const option = (hive, title, onclick) => h("button", { type: "button", class: "option", onclick }, hive, h("b", null, title));
	const draw = () => {
		const field = h("input", { type: "text", placeholder: t("share_link"), "aria-label": t("share_link") });
		const options = from === "accounts" ? sorted_accounts().filter((a) => a.state.hive).map((a) => option(mini_comb(a.state.hive), name_of(a), () => use(name_of(a), structuredClone(a.state.hive))))
			: from === "saved" ? saved().map((hive) => option(mini_comb(hive.hive), hive.title, () => use(hive.title, hive.hive))) : store.shares.map((share) => option(shared_preview(share.id), share.title, () => from_share(share.id)));
		return [segment([["accounts", t("accounts"), "user"], ["saved", t("saved"), "bookmark"], ["shared", t("tab_shared"), "share-2"]], from, (value) => { from = value; refresh(["choose"]); }),
			from === "shared" ? h("form", { class: "tools", onsubmit(event) { event.preventDefault(); from_share(field.value); } }, field, h("button", { class: "btn" }, t("open"))) : null,
			options.length ? h("div", { class: "options" }, options) : h("p", { class: "empty" }, t(from === "accounts" ? "not_yet" : from === "saved" ? "library_empty" : "shared_empty"))];
	};
	const { box, body } = dialog({ title: t("choose_n", i + 1), size: "small", close_text: t("close") });
	body.append(live(["choose"], draw));
}

function difference() {
	const [a, b] = chosen.map((side) => side.hive), first = facts(a), second = facts(b);
	const number = (x, y, digits = 0) => { const n = Number((y - x).toFixed(digits)); return h("td", { class: `num ${n > 0 ? "up" : n < 0 ? "down" : "soft"}` }, n ? `${n > 0 ? "+" : ""}${n.toFixed(digits)}` : "0"); };
	const row = (name, key, digits) => h("tr", null, h("td", null, t(name)), h("td", { class: "num" }, first[key].toFixed(digits)), h("td", { class: "num" }, second[key].toFixed(digits)), number(first[key], second[key], digits));
	const before = Object.fromEntries(kinds(a)), after = Object.fromEntries(kinds(b));
	const changes = [...new Set([...Object.keys(before), ...Object.keys(after)])].map((bee) => [bee, (after[bee] ?? 0) - (before[bee] ?? 0)]).filter(([, n]) => n).sort((x, y) => y[1] - x[1]);
	return h("section", { class: "card difference" }, h("h3", null, t("difference")), h("table", null, h("thead", null, h("tr", null, h("th"), chosen.map((side) => h("th", null, side.title)), h("th", null, "±"))), h("tbody", null, row("bees", "bees", 0), row("average_level", "level", 1), row("gifted", "gifted", 0), row("mutated", "mutated", 0))),
		changes.length ? h("ul", { class: "bee-list" }, changes.map(([bee, n]) => bee_row(bee, h("b", { class: n > 0 ? "up" : "down" }, `${n > 0 ? "+" : ""}${n}`)))) : h("p", { class: "empty" }, t("same")));
}
const compare = () => [h("div", { class: "sides" }, chosen.map((side, i) => (side
	? h("section", { class: "side" }, h("header", null, h("span", { class: "badge" }, i + 1), h("h3", { class: "grow" }, side.title), button("bookmark", "", () => { store_saved([...saved(), { ...side, t: Date.now() }].slice(-50)); toast(t("saved_done")); }, { label: t("save_hive") }), button("x", "", () => { chosen[i] = null; redraw(); }, { label: t("clear") })), comb(side.hive), composition(side.hive))
	: h("section", { class: "side empty-side" }, h("span", { class: "badge" }, i + 1), button("plus", t("choose_hive"), () => choose(i), { kind: "main" }))))), chosen[0] && chosen[1] ? difference() : null];
const library = () => live(["library"], () => (saved().length ? h("div", { class: "cards" }, saved().map((hive, i) => h("div", { class: "card shared" }, h("header", null, h("b", { class: "grow" }, hive.title), button("trash-2", "", () => store_saved(saved().toSpliced(i, 1)), { kind: "ghost", label: t("remove") })), h("p", { class: "soft small" }, t("from_day", new Date(hive.t).toLocaleDateString(locale()))), h("span", { class: "shared-hive" }, mini_comb(hive.hive, true)),
	h("div", { class: "buttons" }, button("external-link", t("open"), () => dialog({ title: hive.title, name: "grid-3x3", close_text: t("close") }, hive_view(hive.hive))))))) : h("p", { class: "empty" }, t("library_empty"))));

export const compare_page = () => live(["compare"], () => [h("header", { class: "page-head" }, h("h1", { class: "grow" }, t("compare")), segment([["compare", t("tab_compare"), "git-compare"], ["library", t("library"), "bookmark"]], tab, (value) => { tab = value; redraw(); })), tab === "compare" ? compare() : library()]);

export const shares = () => live(["shares", "init"], () => (store.shares.length ? h("section", { class: "shares" }, h("h1", null, t("shared")), h("div", { class: "cards" }, store.shares.map((share) => h("div", { class: "card shared" }, h("header", null, h("b", { class: "grow" }, share.title), button("trash-2", "", () => unshare(share), { kind: "ghost", label: t("remove") })), h("p", { class: "soft small num" }, `ID: ${share.id.slice(0, 12)}`), shared_preview(share.id, true),
	h("div", { class: "buttons" }, h("a", { class: "btn", href: `/s/${share.id}` }, icon("external-link"), h("span", null, t("open"))), button("copy", t("copy_link"), () => navigator.clipboard.writeText(share_link(share.id)).then(() => toast(t("copied"))))))))) : null));

export function share_page(id) {
	const box = h("div", null, h("p", { class: "empty" }, "…"));
	load_share(id).then((share) => box.replaceChildren(...(share ? [h("header", { class: "page-head" }, h("h1", null, share.title)), hive_view(share.hive)] : [h("p", { class: "empty" }, t("no_share"))])));
	return box;
}
