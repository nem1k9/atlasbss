// Everything from the script is text and never markup

import { ICONS } from "./icons.js";

export function h(tag, props, ...children) {
	const element = document.createElement(tag);
	for (const [key, value] of Object.entries(props ?? {})) {
		if (value === null || value === undefined) continue;
		if (key.startsWith("on")) element.addEventListener(key.slice(2), value);
		else if (key === "class") element.className = value;
		else if (key === "style") Object.assign(element.style, value);
		else if (key in element && key !== "list") element[key] = value;
		else element.setAttribute(key, value);
	}
	element.append(...children.flat(3).filter((c) => c !== null && c !== undefined && c !== false));
	return element;
}
export function s(tag, props, ...children) {
	const element = document.createElementNS("http://www.w3.org/2000/svg", tag);
	for (const [key, value] of Object.entries(props ?? {})) {
		if (key.startsWith("on")) element.addEventListener(key.slice(2), value);
		else if (value !== null && value !== undefined) element.setAttribute(key, value);
	}
	element.append(...children.flat(3).filter((c) => c !== null && c !== undefined && c !== false));
	return element;
}
export const icon = (name, size = 16, className = "") => s("svg", {
	class: `icon ${className}`, width: size, height: size, viewBox: "0 0 24 24", fill: "none", stroke: "currentColor",
	"stroke-width": 2, "stroke-linecap": "round", "stroke-linejoin": "round", "aria-hidden": "true",
}, ICONS[name].map(([tag, props]) => s(tag, props)));

/** `kind`: "main" is white, "danger" red, "ghost" has no background */
export const button = (name, text, onclick, { kind = "", label, disabled } = {}) => h("button", {
	type: "button", class: `btn ${kind} ${text ? "" : "only"}`, onclick, disabled, title: text ? null : label, "aria-label": label ?? null,
}, name ? icon(name) : null, text ? h("span", null, text) : null);

export const segment = (options, value, choose) => h("div", { class: "seg", role: "group" }, options.map(([id, text, name]) => h("button", {
	type: "button", "aria-pressed": String(id === value), "aria-label": text, title: name && !text ? id : null, onclick: () => choose(id),
}, name ? icon(name) : null, text ? h("span", null, text) : null)));

export const bar = (share, className = "") => h("span", { class: `bar ${className}`, "aria-hidden": "true" },
	h("i", { style: { width: `${Math.max(0, Math.min(1, share || 0)) * 100}%` } }));

export const search_field = (text, value, change) => {
	const input = h("input", { type: "search", placeholder: text, "aria-label": text, value, oninput: () => change(input.value) });
	return h("label", { class: "search" }, icon("search"), input);
};
export const number_field = (value, { min = 0, max = 1e15, step = 1, label, change }) => {
	const input = h("input", { type: "number", min, max, value, "aria-label": label, oninput: () => change(Math.max(min, Math.min(max, Number(input.value) || 0))) });
	const add = (n) => { input.value = Math.max(min, Math.min(max, (Number(input.value) || 0) + n)); change(Number(input.value)); };
	return h("div", { class: "number" }, h("button", { type: "button", "aria-label": "-", onclick: () => add(-step) }, icon("minus")), input,
		h("button", { type: "button", "aria-label": "+", onclick: () => add(step) }, icon("plus")));
};

const tip = () => document.getElementById("tip");
export function show_tip(x, y, title, ...lines) {
	const box = tip();
	// Dialogs are above everything else on the page
	(document.querySelector("dialog[open]:last-of-type") ?? document.body).append(box);
	const { name, image } = typeof title === "string" ? { name: title } : title;
	box.replaceChildren(image ?? "", h("b", null, name), ...lines.filter(Boolean).map((line) => h("div", null, line)));
	box.hidden = false;
	const { width, height } = box.getBoundingClientRect();
	box.style.left = `${Math.max(8, Math.min(x + 14, innerWidth - width - 8))}px`;
	box.style.top = `${y - height - 14 < 8 ? y + 18 : y - height - 14}px`;
}
export const hide_tip = () => { tip().hidden = true; };
/** Shows `lines` while the pointer or the focus is on it. `title` can be { name, image }, where `image` makes a picture */
export function with_tip(element, title, ...lines) {
	let shown = typeof title === "string" ? title : null;
	const show = (event) => {
		const box = element.getBoundingClientRect();
		shown ??= { name: title.name, image: title.image() };
		show_tip(event.clientX || box.left + box.width / 2, event.clientY || box.top, shown, ...lines);
	};
	for (const name of ["pointermove", "focus"]) element.addEventListener(name, show);
	for (const name of ["pointerleave", "blur"]) element.addEventListener(name, hide_tip);
	return element;
}

export function toast(message) {
	const box = h("div", { class: "toast" }, message);
	const all = document.getElementById("toasts");
	(document.querySelector("dialog[open]:last-of-type") ?? document.body).append(all);
	all.append(box);
	setTimeout(() => box.remove(), 4000);
}
export async function copy(text, done) {
	try {
		await navigator.clipboard.writeText(text);
		toast(done);
	} catch {
		prompt("", text);
	}
}
export function save_file(blob, name) {
	const link = h("a", { href: URL.createObjectURL(blob), download: name });
	link.click();
	setTimeout(() => URL.revokeObjectURL(link.href), 10_000);
}

/** `fill(body)` draws the content, `size`: "small", "" or "wide" */
export function dialog({ title, below, name, size = "", actions = [], close_text, onclose }, ...content) {
	const body = h("div", { class: "dialog-body" }, content);
	const box = h("dialog", { class: `dialog ${size}`, "aria-label": title, onclick(event) { if (event.target === box) box.close(); } },
		h("div", { class: "dialog-in" },
			h("header", null, name ? icon(name, 18, "soft") : null, h("div", { class: "grow" }, h("h2", null, title), below ? h("p", { class: "soft small" }, below) : null),
				actions, h("button", { type: "button", class: "btn ghost only", "aria-label": close_text, onclick: () => box.close() }, icon("x", 18))),
			body));
	let open = true;
	const closed = () => {
		if (!open) return;
		open = false;
		hide_tip();
		// They are used again by the page
		for (const id of ["tip", "toasts"]) document.body.append(document.getElementById(id));
		box.remove(); onclose?.();
	};
	// The event only comes with the next frame, the address should change right away
	box.close = () => { HTMLDialogElement.prototype.close.call(box); closed(); };
	box.addEventListener("close", closed);
	document.body.append(box);
	box.showModal();
	return { box, body };
}
