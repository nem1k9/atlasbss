import { h, icon, button, segment, copy, toast, hide_tip } from "./dom.js";
import { t, short, language, set_language, clock } from "./text.js";
import { accounts, store, settings, listen, now, list, entries, name_of, sorted_accounts, status_of, sign_out, new_key, reload } from "./store.js";
import { live, refresh, left } from "./live.js";
import { picture, NECTARS } from "./pictures.js";
import { go, on_route } from "./router.js";
import { account_page, status, ORDER, nectar_share } from "./account.js";
import { VIEWS, ask, rename, remove } from "./dialogs.js";
import { mini_comb } from "./comb.js";
import { compare_page, share_page, shares } from "./compare.js";
import { CALCULATORS } from "./calculators.js";
import { on_reply } from "./control.js";

const NAME = "My Atlas";
const app = document.getElementById("app");
document.documentElement.lang = language;

/* the page with every account */
let layout = localStorage.atlas_layout ?? (innerWidth < 760 ? "rows" : "cards");
let selecting = false;
const selected = new Set();

const rate_of = (account) => h("span", { class: "up line rate" }, icon("trending-up", 13), account.state.live?.rate ? `${String(account.state.live.rate).toLowerCase()}/${t("h")}` : "?");
const minis = (account) => [
	h("div", { class: "pots" }, list(account.state.planters).slice(0, 3).map((planter) => h("span", { title: `${planter.n}, ${planter.f}` }, picture("items", planter.n), h("small", { class: "num" }, planter.e ? left(planter.e, "short") : planter.p >= 100 ? t("ready") : `${Math.floor(planter.p)}%`)))),
	h("div", { class: "minis" }, ORDER.map((name) => list(account.state.live?.nectars).find((n) => n.n === name && n.e > now())).filter(Boolean).map((nectar) => h("span", { title: `${nectar.n} Nectar` }, picture("buffs", `${nectar.n} Nectar`), h("small", { style: { color: NECTARS[nectar.n] } }, `${Math.round(nectar_share(nectar) * 100)}%`)))),
];
/** What the session brought the most of */
const gains = (account) => { const all = entries(account.state.gains).filter(([, n]) => n > 0).toSorted((a, b) => b[1] - a[1]).slice(0, 6); return all.length ? h("div", { class: "gains", title: t("changes") }, all.map(([name, n]) => h("span", { title: name }, picture("items", name), h("small", { class: "up" }, `+${short(n)}`)))) : null; };
function account_card(account) {
	const path = `/account/${account.id}`;
	const check = selecting || layout === "rows" ? h("input", { type: "checkbox", class: "pick", checked: selected.has(account.id), "data-key": `pick-${account.id}`, "aria-label": `${t("select")}: ${name_of(account)}`, onchange(event) { if (event.target.checked) { selected.add(account.id); selecting = true; } else selected.delete(account.id); refresh(["accounts"]); } }) : null;
	const views = [h("a", { class: "btn", href: `${path}?view=hive` }, icon("grid-3x3"), h("span", null, t("hive"))), h("a", { class: "btn", href: `${path}?view=graph` }, icon("trending-up"), h("span", null, t("graph")))];
	const pencil = button("pencil", "", () => rename(account), { kind: "ghost", label: t("rename") });
	const head = h("div", { class: "who" }, h("a", { href: path, class: "name" }, name_of(account)), h("p", { class: "line" }, status(account), h("span", { class: "soft small line num" }, icon("clock", 13), account.state.live?.uptime ?? clock(0))));
	const honey = h("div", { class: "honey" }, layout === "cards" ? [h("p", { class: "label" }, icon("hand-coins", 15), t("honey")), h("b", null, short(account.state.live?.honey))] : h("b", { class: "line" }, icon("hand-coins", 15), short(account.state.live?.honey)), rate_of(account));
	return layout === "cards"
		? h("article", { class: "account-card" }, h("header", null, check, head, h("a", { href: path, class: "arrow", "aria-label": name_of(account) }, icon("chevron-right", 20, "soft"))), h("div", { class: "middle" }, honey, h("div", { class: "right" }, minis(account)), list(account.state.hive?.cells).length ? h("a", { class: "card-hive", href: `${path}?view=hive`, "aria-label": t("hive") }, mini_comb(account.state.hive)) : null), gains(account), h("footer", null, views, pencil))
		: h("article", { class: `account-row ${status_of(account)}` }, check, head, honey, minis(account), h("div", { class: "row-end" }, pencil, views), h("a", { href: path, class: "arrow", "aria-label": name_of(account) }, icon("chevron-right", 20, "soft")));
}
function home() {
	return [live(["accounts", "init", "status", "name", "planters", "live", "icons"], () => {
		for (const id of selected) if (!accounts.has(id)) selected.delete(id);
		const tools = h("div", { class: "tools end" }, selected.size ? button("trash-2", t("remove_many", selected.size), () => remove([...selected]), { kind: "danger" }) : null, button("refresh-cw", t("refresh"), reload),
			button("square-check-big", t(selecting ? "done_select" : "select"), () => { selecting = !selecting; selected.clear(); refresh(["accounts"]); }), segment([["cards", "", "layout-grid"], ["rows", "", "list"]].map(([id, , name]) => [id, "", name]), layout, (value) => { layout = localStorage.atlas_layout = value; refresh(["accounts"]); }));
		return [h("header", { class: "page-head" }, h("h1", { class: "grow" }, `${t("accounts")} `, h("small", null, `${accounts.size}/20`)), tools),
			accounts.size ? h("div", { class: layout === "cards" ? "account-cards" : "account-rows" }, sorted_accounts().map(account_card)) : store.loaded ? h("div", { class: "card waiting" }, h("h2", null, t("waiting")), h("ol", { class: "soft" }, h("li", null, t("entry_1")), h("li", null, t("entry_2")), h("li", null, t("entry_3"))), copy_key("main")) : h("p", { class: "empty" }, "…")];
	}), shares()];
}

/* settings */
const copy_key = (kind = "") => button("copy", t("copy_key"), () => copy(store.user.key, t("copied")), { kind });
async function change_key() {
	if (await ask({ title: t("new_key"), text: t("new_key_text"), action: t("new_key"), kind: "danger" })) toast(t(await new_key() ? "new_key_done" : "no_answer"));
}
const leave = async (everywhere) => { if (await sign_out(everywhere)) go("/", true); else toast(t("no_answer")); };
function settings_page() {
	const row = (title, text, control) => h("div", { class: "setting" }, h("div", { class: "grow" }, h("b", null, title), text ? h("p", { class: "soft small" }, text) : null), control);
	return h("div", { class: "narrow" }, h("header", { class: "page-head" }, h("h1", null, t("settings"))),
		h("section", { class: "card settings" }, h("h3", null, t("appearance")),
			row(t("streamer"), t("streamer_text"), h("input", { type: "checkbox", role: "switch", class: "switch", "aria-label": t("streamer"), checked: settings.streamer, onchange(event) { settings.streamer = event.target.checked; localStorage.atlas_streamer = settings.streamer ? "1" : "0"; } })),
			row(t("language"), null, segment([["ru", "Русский"], ["en", "English"]], language, (value) => { set_language(value); document.documentElement.lang = value; draw(); }))),
		h("section", { class: "card settings" }, h("h3", null, t("access")), live(["user"], () => row(h("span", { class: "line me" }, store.user?.avatar ? h("img", { src: `https://cdn.discordapp.com/avatars/${store.user.id}/${store.user.avatar}.png?size=64`, alt: "", width: 28, height: 28 }) : null, store.user?.name), t("signed_in"), button("log-out", t("sign_out"), () => leave(false)))),
			row(t("api_key"), t("api_key_text"), h("div", { class: "buttons" }, copy_key("main"), button("refresh-cw", t("new_key"), change_key))), row(t("everywhere"), t("everywhere_text"), button("log-out", t("sign_out"), () => leave(true)))));
}

/* frame */
function welcome() {
	return h("main", { class: "welcome" }, h("div", null, h("h1", null, t("welcome"), h("br"), NAME), h("p", { class: "soft" }, t("welcome_text")),
		store.setup ? h("a", { class: "btn main discord", href: "/api/login" }, icon("log-in"), h("span", null, t("discord"))) : h("p", { class: "warn" }, t("no_setup")),
		store.setup ? h("p", { class: "soft small" }, t("discord_text")) : null,
		button("globe", language === "ru" ? "English" : "Русский", () => { set_language(language === "ru" ? "en" : "ru"); document.documentElement.lang = language; draw(); }, { kind: "ghost" })));
}
const LINKS = [["/", "dashboard", "house"], ["/hive-comparison", "compare", "git-compare"], ["calculators", "calculators", "calculator"], ["/settings", "settings", "settings"]];
const CALC_LINKS = [["/calculators/recipe", "recipe"], ["/calculators/bond", "bond"], ["/calculators/auto-progression", "route"], ["/calculators/ticket-shop", "ticket"]];
let calc_open = location.pathname.startsWith("/calculators");
function sidebar(close) {
	const here = (path) => (path === location.pathname || (path === "/" && location.pathname.startsWith("/account/")) ? "page" : null);
	const link = ([path, name, picture_name]) => h("a", { href: path, "aria-current": here(path) }, picture_name ? icon(picture_name, 17) : null, t(name));
	const sub = h("div", { class: "sub", hidden: !calc_open }, CALC_LINKS.map(link));
	return h("aside", { class: "sidebar", id: "menu" }, h("div", { class: "brand" }, h("b", null, NAME), button("x", "", close, { kind: "ghost", label: t("close") })), h("nav", { "aria-label": t("menu") }, LINKS.map((entry) => (entry[0] === "calculators"
		? [h("button", { type: "button", "aria-expanded": String(calc_open), onclick(event) { calc_open = !calc_open; sub.hidden = !calc_open; event.currentTarget.setAttribute("aria-expanded", String(calc_open)); } }, icon(entry[2], 17), h("span", { class: "grow" }, t(entry[1])), icon("chevron-down", 16, "turn")), sub] : link(entry)))));
}

let view = null, last_path = null, last_ids = null;
/** The dialog in the address, "?view=hive" */
function show_view(account) {
	const name = new URLSearchParams(location.search).get("view");
	if (view?.name === name && view?.id === account?.id) return;
	view = null;
	for (const box of document.querySelectorAll("dialog")) box.close();
	if (!account || !VIEWS[name]) return;
	const mine = view = { name, id: account.id };
	VIEWS[name](account, () => { if (view === mine) { view = null; go(location.pathname, true); } });
}
function route() {
	const [, first, second] = location.pathname.split("/");
	if (first === "s") return { page: () => share_page(second), title: t("hive") };
	if (first === "account") { const account = accounts.get(second); return { account, title: account ? name_of(account) : NAME, page: () => (account ? account_page(account) : h("p", { class: "empty" }, store.loaded ? t("not_yet") : "…")) }; }
	if (first === "hive-comparison") return { page: compare_page, title: t("compare") };
	if (first === "calculators" && Object.hasOwn(CALCULATORS, second ?? "")) return { page: CALCULATORS[second], title: t("calculators") };
	if (first === "settings") return { page: settings_page, title: t("settings") };
	return { page: home, title: t("accounts") };
}
function draw() {
	hide_tip();
	const shared = location.pathname.startsWith("/s/");
	if (!store.user && !shared) { view = null; for (const box of document.querySelectorAll("dialog")) box.close(); document.title = NAME; app.replaceChildren(store.user === null ? welcome() : h("p", { class: "empty" }, "…")); return; }
	const { page, account, title } = route();
	document.title = title === NAME ? NAME : `${title} – ${NAME}`;
	last_path = location.pathname;
	const frame = h("div", { class: "frame" });
	const toggle = (open) => frame.classList.toggle("open", open);
	frame.append(sidebar(() => toggle(false)), h("div", { class: "shade", onclick: () => toggle(false) }), h("div", { class: "page" },
		h("header", { class: "top" }, button("menu", "", () => toggle(true), { kind: "ghost", label: t("menu") }), h("b", { class: "short" }, NAME), live(["status", "init"], () => (store.connected ? h("span", { class: "badge-live line" }, h("i"), t("connected")) : store.loaded ? h("span", { class: "warn line", role: "status" }, icon("triangle-alert", 15), t("reconnecting")) : null), { class: "grow" }),
			store.user ? null : h("a", { class: "btn", href: "/" }, t("dashboard"))), h("main", null, page())));
	app.replaceChildren(frame);
	show_view(account);
}

on_route(() => { if (location.pathname === last_path && store.user) show_view(route().account); else { draw(); scrollTo(0, 0); } });
listen((names, id, message) => {
	if (names.includes("reply")) on_reply(message);
	if (names.includes("user")) { last_ids = null; draw(); }
	// Which accounts there are decides what most pages look like
	const ids = [...accounts.keys()].sort().join();
	if (names.includes("init") && (ids !== last_ids || location.pathname.startsWith("/account/"))) { last_ids = ids; view = null; draw(); }
	refresh(names, id);
});
let width = innerWidth;
addEventListener("resize", () => { if (Math.abs(innerWidth - width) > 40) { width = innerWidth; refresh(["quests", "points", "accounts"]); } });

// Before there was a sign in
delete localStorage.atlas_key; delete localStorage.atlas_token;
const result = new URLSearchParams(location.search).get("login");
if (result) { history.replaceState(null, "", location.pathname); toast(t(result === "setup" ? "no_setup" : "login_failed")); }
draw();
reload();
