import { h, icon, button, number_field, copy, toast } from "./dom.js";
import { t, short, duration } from "./text.js";
import { accounts, send, list, name_of, sorted_accounts, is_online } from "./store.js";
import { live, refresh } from "./live.js";
import { picture } from "./pictures.js";
import { RECIPES, BOND, SHOP, ROUTES } from "./data.js";

const field = (title, ...content) => h("label", { class: "field" }, h("span", null, title), content);
const box = (title, ...content) => h("div", { class: "field" }, h("span", null, title), content);
const pick = (label, value, options, choose) => { const input = h("select", { "aria-label": label, onchange: () => choose(input.value) }, options.map(([id, text]) => h("option", { value: id }, text))); input.value = value; return input; };
const pick_account = (value, choose) => pick(t("account"), value, [["", t("choose_account")], ...sorted_accounts().map((a) => [a.id, name_of(a)])], choose);
const page = (title, item, ...content) => h("div", { class: "narrow" }, h("header", { class: "page-head" }, h("h1", null, picture("items", item), title)), content);
const table = (heads, rows) => h("div", { class: "table-box" }, h("table", { class: "numbers" }, h("thead", null, h("tr", null, heads.map((name) => h("th", null, name)))), h("tbody", null, rows.map((row) => h("tr", null, row.map((cell) => h("td", null, cell)))))));
const redraw = () => refresh(["calculator"]);
const first = () => sorted_accounts()[0]?.id ?? "";

/** What is taken from `stock` and what is missing, `deep` crafts the missing ones too */
export function plan(name, amount, stock, deep) {
	const left = { ...stock }, used = {}, missing = {};
	let time = 0;
	const make = (item, n, depth) => {
		const recipe = RECIPES[item];
		time += recipe.time * n;
		for (const [part, each] of Object.entries(recipe.items)) {
			const need = each * n, have = Math.min(left[part] ?? 0, need), rest = need - have;
			left[part] = (left[part] ?? 0) - have;
			used[part] = (used[part] ?? 0) + need;
			if (rest <= 0) continue;
			// Gumdrops and the like need each other, so not forever
			if (deep && RECIPES[part] && depth < 8) make(part, rest, depth + 1);
			else missing[part] = (missing[part] ?? 0) + rest;
		}
	};
	make(name, amount, 0);
	return { used, missing, time };
}
export function most(name, stock, deep) {
	let low = 0, high = 1;
	const works = (n) => !Object.keys(plan(name, n, stock, deep).missing).length;
	while (high < 1e6 && works(high)) { low = high; high *= 2; }
	while (high - low > 1) { const middle = Math.floor((low + high) / 2); if (works(middle)) low = middle; else high = middle; }
	return low;
}
const recipe = { account: null, name: "Super Smoothie", amount: 1, deep: true };
function recipe_page() {
	if (accounts.size) recipe.account ??= first();
	return page(t("recipe"), "Purple Potion", h("div", { class: "fields" }, field(t("account"), pick_account(recipe.account ?? "", (value) => { recipe.account = value; redraw(); })), field(t("recipe_name"), pick(t("recipe_name"), recipe.name, Object.keys(RECIPES).map((name) => [name, name]), (value) => { recipe.name = value; redraw(); })), box(t("amount"), number_field(recipe.amount, { min: 1, max: 100000, label: t("amount"), change: (value) => { recipe.amount = Math.floor(value); redraw(); } }))),
		h("label", { class: "check" }, h("input", { type: "checkbox", checked: recipe.deep, onchange(event) { recipe.deep = event.target.checked; redraw(); } }), t("from_scratch")),
		live(["calculator", "items", "icons"], () => {
			const stock = accounts.get(recipe.account)?.state.items ?? {}, { used, missing, time } = plan(recipe.name, recipe.amount, stock, recipe.deep);
			return [h("div", { class: "card result" }, picture("items", recipe.name, "big"), h("div", { class: "grow" }, h("b", null, `${recipe.name} ×${short(recipe.amount)}`), h("p", { class: "soft small" }, `${t("craft_time")}: ${duration(time)}`)), recipe.account ? h("p", { class: "soft small" }, `${t("can_make")} `, h("b", { class: "white" }, `×${short(most(recipe.name, stock, recipe.deep))}`)) : null),
				table(["", t("need"), t("have"), t("missing")], Object.entries(used).map(([name, n]) => [h("span", { class: "line" }, picture("items", name), name), short(n), short(stock[name] ?? 0), missing[name] ? h("b", { class: "down" }, short(missing[name])) : (stock[name] ?? 0) >= n ? h("span", { class: "up" }, t("enough")) : h("span", { class: "warn" }, t("crafted"))]))];
		}));
}

const TREAT_BOND = 10, TREAT_HONEY = 10_000;
const bond = { account: "", bonus: 0, bees: 50, level: 15 };
function bond_page() {
	return page(t("bond"), "Treat", h("div", { class: "fields" }, field(t("load_hive"), pick_account(bond.account, (value) => { bond.account = value; const cells = list(accounts.get(value)?.state.hive?.cells); if (cells.length) bond.level = Math.min(...cells.map((bee) => bee.l)); refresh(["bond"]); })), box(t("bonus"), number_field(bond.bonus, { max: 10000, step: 5, label: t("bonus"), change: (value) => { bond.bonus = value; redraw(); } }))),
		live(["bond"], () => { const loaded = bond.account !== ""; return h("div", { class: "fields" }, loaded ? null : box(t("bees_n"), number_field(bond.bees, { min: 1, max: 50, label: t("bees_n"), change: (value) => { bond.bees = Math.floor(value); redraw(); } })), box(t("current_level"), number_field(bond.level, { min: 1, max: BOND.length - 1, label: t("current_level"), change: (value) => { bond.level = Math.floor(value); redraw(); } }))); }),
		live(["bond", "calculator", "hive"], () => {
			const levels = bond.account ? list(accounts.get(bond.account)?.state.hive?.cells).map((bee) => bee.l) : null;
			let total = 0;
			const rows = [];
			for (let level = bond.level; level < BOND.length; level++) {
				const bees = levels ? levels.filter((l) => l <= level).length : bond.bees, treats = Math.ceil((BOND[level] - BOND[level - 1]) / (TREAT_BOND * (1 + bond.bonus / 100))) * bees;
				total += treats * TREAT_HONEY;
				rows.push([h("b", null, `${level} → ${level + 1}`), h("b", null, short(treats)), short(treats * TREAT_HONEY), short(total)]);
			}
			return [table([t("level_up"), t("treats"), t("honey_cost"), t("total")], rows), h("p", { class: "soft small" }, t("bond_note"))];
		}));
}

/** The price of the ticket with this number, the game has the same formula */
export const ticket_price = (n) => (n > 50_000 ? Math.floor((n - 50_000) ** 1.85) * 1e7 + 1e11 : Math.floor((n - 1) ** (n < 500 ? 1.2 : 1.7)) * 1000 + 1e5);
const ticket = { account: null, bought: 0, custom: 1000 };
function ticket_page() {
	const load = () => { const bought = accounts.get(ticket.account)?.state.tickets; if (typeof bought === "number") ticket.bought = bought; else if (ticket.account) toast(t("no_price")); };
	if (ticket.account === null && accounts.size) { ticket.account = accounts.get(first())?.state.tickets === undefined ? "" : first(); load(); }
	return page(t("ticket"), "Ticket", live(["ticket"], () => h("div", { class: "fields" }, field(t("account"), pick_account(ticket.account ?? "", (value) => { ticket.account = value; load(); refresh(["ticket"]); })), box(t("bought"), number_field(ticket.bought, { max: 1e6, label: t("bought"), change: (value) => { ticket.bought = Math.floor(value); redraw(); } })), box(t("custom_amount"), number_field(ticket.custom, { min: 1, max: 100_000, step: 100, label: t("custom_amount"), change: (value) => { ticket.custom = Math.floor(value); redraw(); } })))),
		live(["ticket", "calculator"], () => {
			const cost = (n) => { let sum = 0; for (let i = 1; i <= n; i++) sum += ticket_price(ticket.bought + i); return sum; };
			return [h("p", { class: "soft" }, t("ticket_price", short(ticket_price(ticket.bought + 1)))), table([t("quantity"), t("range"), t("total_cost")], [...new Set([1, 10, 100, 500, ticket.custom])].sort((a, b) => a - b).map((n) => [h("b", null, `x${n.toLocaleString("en-US")}`), h("span", { class: "soft num" }, `#${ticket.bought + 1} – #${ticket.bought + n}`), h("b", null, short(cost(n)))]))];
		}));
}

const gear = (name) => (/^Slots /.test(name) ? h("span", { class: "pic" }, icon("hexagon", 22, "warn")) : picture("gear", name));
let steps = [];
try { steps = list(JSON.parse(localStorage.atlas_route ?? "[]")).map(String); } catch { /* starts empty */ }
const slots = [...new Set(SHOP.map((item) => item.slot))];
let slot = slots[0];
function route_page() {
	const change = (next) => { steps = next; localStorage.atlas_route = JSON.stringify(steps); redraw(); };
	const swap = (i, by) => { const next = [...steps]; [next[i], next[i + by]] = [next[i + by], next[i]]; change(next); };
	let hive_slots = 30;
	const text = () => steps.join(", ");
	return h("div", null, h("header", { class: "page-head" }, h("h1", { class: "grow" }, t("route")), pick(t("load_route"), "", [["", t("load_route")], ...Object.keys(ROUTES).map((name) => [name, name])], (value) => { if (value) change(ROUTES[value].split(",").map((step) => step.trim()).filter(Boolean)); })),
		h("div", { class: "route" },
			h("div", null, h("h3", null, t("add_step")), live(["slot"], () => [pick(t("add_step"), slot, slots.map((name) => [name, name]), (value) => { slot = value; refresh(["slot"]); }), SHOP.filter((item) => item.slot === slot).map((item) => h("button", { type: "button", class: "btn wide", onclick: () => change([...steps, item.name]) }, gear(item.name), h("span", { class: "grow" }, item.name), h("small", { class: "soft" }, item.cost ? short(item.cost) : "")))]),
				h("h3", null, t("hive_slots")), number_field(hive_slots, { min: 25, max: 50, label: t("hive_slots"), change: (value) => { hive_slots = Math.floor(value); } }), button("plus", t("add"), () => change([...steps, `Slots ${hive_slots}`]))),
			live(["calculator"], () => (steps.length ? h("ol", { class: "steps", "data-scroll": "steps" }, steps.map((step, i) => h("li", { class: "card" }, h("span", { class: "soft num" }, i + 1), gear(step), h("b", { class: "grow" }, step), button("chevron-up", "", () => swap(i, -1), { kind: "ghost", label: t("up"), disabled: i === 0 }), button("chevron-down", "", () => swap(i, 1), { kind: "ghost", label: t("down"), disabled: i === steps.length - 1 }), button("trash-2", "", () => change(steps.toSpliced(i, 1)), { kind: "ghost", label: t("remove") })))) : h("p", { class: "empty dashed" }, t("no_steps")))),
			h("aside", { class: "card" }, h("header", null, h("h3", { class: "grow" }, t("route_text")), button("copy", t("copy_text"), () => copy(text(), t("copied_text")), { kind: "main" })), live(["calculator", "status", "menu"], () => {
				const targets = sorted_accounts().filter((a) => a.has_menu && is_online(a));
				return [h("pre", { "data-scroll": "text" }, text() || "–"), h("p", { class: "soft small" }, t("route_help")), targets.length ? targets.map((a) => button("save", `${t("send_route")}: ${name_of(a)}`, () => {
					for (const [setting, value] of [["prog_custom", text()], ["prog_route", "Custom"]]) send({ type: "command", id: a.id, command: { id: crypto.randomUUID().slice(0, 18), type: "set", setting, value } });
					toast(t("route_sent", name_of(a)));
				}, { disabled: !steps.length })) : h("p", { class: "soft small" }, t("no_control_account"))];
			}))));
}
export const CALCULATORS = { recipe: recipe_page, bond: bond_page, "auto-progression": route_page, "ticket-shop": ticket_page };
