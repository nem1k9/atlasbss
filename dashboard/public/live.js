// Parts of the page that are drawn again when their data changes

import { h, hide_tip } from "./dom.js";
import { now } from "./store.js";
import { duration, clock, t } from "./text.js";

const parts = new Set();

/** `names`: what it depends on, `id`: only for this account */
export function live(names, render, { tag = "div", id, ...props } = {}) {
	const element = h(tag, props);
	const part = { names, id, element, mounted: false, fill() {
		// What the person is looking at stays where it is
		const scrolls = [...element.querySelectorAll("[data-scroll]")].map((e) => [e.dataset.scroll, e.scrollTop]);
		const focus = element.contains(document.activeElement) ? document.activeElement.dataset.key : null;
		// The one it belongs to is gone after this
		if (part.mounted && element.matches(":hover")) hide_tip();
		element.replaceChildren(...[render()].flat(3).filter(Boolean));
		tick(element);
		for (const [key, top] of scrolls) if (top) { const same = element.querySelector(`[data-scroll="${CSS.escape(key)}"]`); if (same) same.scrollTop = top; }
		if (focus) element.querySelector(`[data-key="${CSS.escape(focus)}"]`)?.focus({ preventScroll: true });
	} };
	parts.add(part);
	part.fill();
	return element;
}
export function refresh(names, id) {
	for (const part of [...parts]) {
		if (part.element.isConnected) part.mounted = true;
		else if (part.mounted) { parts.delete(part); continue; }
		if ((id === undefined || id === null || part.id === undefined || part.id === id) && part.names.some((name) => names.includes(name))) part.fill();
	}
}

/** Counts down on its own until the time `ends`. `format`: "clock", "short" (without seconds) or "words" */
export const left = (ends, format = "words", done = t("ready")) => h("span", { class: "num", "data-ends": ends, "data-format": format, "data-done": done });
export function tick(root = document) {
	for (const element of root.querySelectorAll("[data-ends]")) {
		const seconds = Number(element.dataset.ends) - now(), format = element.dataset.format;
		const text = seconds <= 0 ? element.dataset.done : format === "clock" ? clock(seconds) : format === "short" ? clock(seconds, false) : duration(seconds);
		if (element.textContent !== text) element.textContent = text;
	}
}
setInterval(tick, 1000);
setInterval(() => refresh(["status"]), 10_000);
