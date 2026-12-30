// Draws the menu that the script describes, so new settings show up without a change here

import { h, toast } from "./dom.js";
import { t } from "./text.js";

const TIMEOUT = 40_000;
let open_tab = 0, search = "";
const opened = new Set(), waiting = new Map();

export function on_reply(message) {
	const entry = waiting.get(message.command);
	if (!entry) return;
	entry.finish();
	if (message.status !== "success") toast(message.message || message.status);
	else toast(message.message || t("done", entry.title));
}

export function control(account, online, send) {
	const { menu, values } = account;
	const root = h("div", { class: "control" });

	const command = (type, item, value, row, revert) => {
		if (!online()) { toast(t("need_online")); revert?.(); return; }
		const id = crypto.randomUUID().slice(0, 18);
		row.classList.add("wait");
		const timer = setTimeout(() => { waiting.delete(id); row.classList.remove("wait"); revert?.(); toast(t("timeout")); }, TIMEOUT);
		waiting.set(id, { title: item.Title, finish() { clearTimeout(timer); waiting.delete(id); row.classList.remove("wait"); update(item.ID); } });
		send({ type: "command", command: { id, type, setting: item.ID, value } });
	};

	// Changes that come from the script only touch the one row
	const updaters = new Map();
	const add_updater = (id, fn) => { if (id) updaters.set(id, [...(updaters.get(id) ?? []), fn]); };
	const update = (id) => { for (const fn of updaters.get(id) ?? []) fn(); };

	function draw(item) {
		const options = item.Options && !Array.isArray(item.Options) ? item.Options : {};
		const row = h("div", { class: `set${options.Indent ? " in" : ""}` });
		const label = (target) => h("label", { htmlFor: target.id }, item.Title);
		const value = () => values[item.ID];
		const uid = `set-${item.ID}`;

		if (item.Kind === "label") {
			const text = h("span", { class: "soft" });
			const set = () => { text.textContent = value() ?? item.Text ?? ""; };
			set(); add_updater(item.ID, set); row.append(text);
		} else if (item.Kind === "button") {
			let sure = false;
			const button = h("button", { class: "push", type: "button", onclick() {
				if (options.Confirm && !sure) {
					sure = true; button.textContent = t("sure");
					setTimeout(() => { sure = false; button.textContent = item.Title; }, 4000);
					return;
				}
				sure = false; button.textContent = item.Title;
				command("press", item, null, row);
			} }, item.Title);
			row.append(button);
		} else if (item.Kind === "switch") {
			const input = h("input", { type: "checkbox", class: "switch", id: uid, role: "switch", onchange: () => command("set", item, input.checked, row, set) });
			const set = () => { input.checked = value() === true; };
			set(); add_updater(item.ID, set); row.append(label(input), input);
		} else if (item.Kind === "slider") {
			const step = options.Step ?? 1;
			const out = h("output");
			const input = h("input", { type: "range", id: uid, min: item.Min, max: item.Max, step,
				oninput: () => { out.textContent = input.value; }, onchange: () => command("set", item, Number(input.value), row, set) });
			const set = () => { if (document.activeElement !== input || !input.matches(":active")) { input.value = value() ?? item.Min; out.textContent = Math.round(input.value * 1000) / 1000; } };
			set(); add_updater(item.ID, set); row.append(label(input), h("div", { class: "slide" }, input, out));
		} else if (item.Kind === "textbox" || item.Kind === "colorpicker") {
			const number = options.Number === true;
			const input = h("input", { type: item.Kind === "colorpicker" ? "color" : number ? "number" : "text", step: "any", id: uid,
				onchange: () => command("set", item, number ? Number(input.value) : input.value, row, set) });
			const set = () => { if (document.activeElement !== input) input.value = value() ?? ""; };
			set(); add_updater(item.ID, set); row.append(label(input), input);
		} else if (item.Kind === "dropdown") {
			const choices = Array.isArray(item.Values) ? item.Values : [];
			if (options.Multiple || options.Blacklist) {
				row.classList.add("many");
				const box = h("div", { class: "choices", role: "group", "aria-label": item.Title });
				const set = () => {
					const selected = value() ?? {};
					box.replaceChildren(...choices.map((choice) => h("button", { type: "button", "aria-pressed": String(selected[choice] === true), onclick() {
						const next = { ...(Array.isArray(selected) ? {} : selected) };
						if (next[choice]) delete next[choice]; else next[choice] = true;
						command("set", item, next, row, set);
					} }, choice)));
				};
				set(); add_updater(item.ID, set); row.append(h("div", { class: "many" }, h("span", null, item.Title), box));
			} else {
				const input = h("select", { id: uid, onchange: () => command("set", item, input.value, row, set) },
					h("option", { value: "" }, ""), choices.map((choice) => h("option", { value: choice }, choice)));
				const set = () => { input.value = value() ?? ""; };
				set(); add_updater(item.ID, set); row.append(label(input), input);
			}
		} else {
			return null;
		}

		const condition = options.ShowIf;
		if (condition && typeof condition.Id === "string") {
			const show = () => { row.hidden = values[condition.Id] !== (condition.Value ?? true); };
			show(); add_updater(condition.Id, show);
		}
		return row;
	}

	const folders = (tab) => (Array.isArray(tab.Children) ? tab.Children : []).flatMap((child) => child.Kind === "navbar"
		? (child.Children ?? []).map((folder) => ({ ...folder, Title: `${child.Title}: ${folder.Title}` })) : [child]);
	const items = (folder) => (Array.isArray(folder.Children) ? folder.Children : []).filter((item) => item && item.Kind !== "space");

	const tabs = [...(menu?.menu ?? []), ...Object.values(menu?.windows ?? {})].filter((tab) => folders(tab).some((folder) => items(folder).length));
	const list = h("ul"), body = h("div");
	const field = h("input", { type: "search", placeholder: t("find_setting"), "aria-label": t("find_setting"), value: search, oninput() { search = field.value; fill(); } });

	function fill() {
		updaters.clear();
		const query = search.trim().toLowerCase();
		list.replaceChildren(...tabs.map((tab, i) => h("li", null, h("button", { type: "button", "aria-current": String(!query && i === open_tab), onclick() { open_tab = i; search = field.value = ""; fill(); } }, tab.Title))));
		const found = (query ? tabs : [tabs[Math.min(open_tab, tabs.length - 1)]].filter(Boolean)).flatMap((tab) => folders(tab).map((folder, i) => {
			const name = `${tab.Title}/${folder.Title}`;
			const rows = items(folder).filter((item) => !query || `${item.Title ?? ""} ${folder.Title}`.toLowerCase().includes(query)).map(draw).filter(Boolean);
			if (!rows.length) return null;
			const box = h("details", { open: !!query || opened.has(name) || (i === 0 && !opened.has(`-${name}`)) }, h("summary", null, query ? `${tab.Title}: ${folder.Title}` : folder.Title), h("div", null, rows));
			box.addEventListener("toggle", () => { if (query) return; opened.delete(box.open ? `-${name}` : name); opened.add(box.open ? name : `-${name}`); });
			return box;
		})).filter(Boolean);
		body.replaceChildren(h("div", { class: "tools" }, field), ...(found.length ? found : [h("p", { class: "empty" }, t("nothing"))]));
		if (query) field.focus();
	}
	fill();
	root.append(list, body);
	root.on_values = (changed) => { for (const id of Object.keys(changed)) update(id); };
	return root;
}
