// Everything from the script is text and never markup

export function h(tag, props, ...children) {
	const element = document.createElement(tag);
	apply(element, props);
	element.append(...children.flat().filter((c) => c !== null && c !== undefined && c !== false));
	return element;
}
export function s(tag, props, ...children) {
	const element = document.createElementNS("http://www.w3.org/2000/svg", tag);
	for (const [key, value] of Object.entries(props ?? {})) {
		if (key.startsWith("on")) element.addEventListener(key.slice(2), value);
		else if (value !== null && value !== undefined) element.setAttribute(key, value);
	}
	element.append(...children.flat().filter(Boolean));
	return element;
}
function apply(element, props) {
	for (const [key, value] of Object.entries(props ?? {})) {
		if (value === null || value === undefined) continue;
		if (key.startsWith("on")) element.addEventListener(key.slice(2), value);
		else if (key === "class") element.className = value;
		else if (key in element && key !== "list") element[key] = value;
		else element.setAttribute(key, value);
	}
}
export const bar = (share) => {
	const fill = h("i");
	fill.style.width = `${Math.max(0, Math.min(1, share || 0)) * 100}%`;
	return h("span", { class: "bag", "aria-hidden": "true" }, fill);
};

const tip = () => document.getElementById("tip");
export function show_tip(x, y, title, ...lines) {
	const box = tip();
	box.replaceChildren(h("b", null, title), ...lines.filter(Boolean).map((line) => h("div", null, line)));
	box.hidden = false;
	const { width, height } = box.getBoundingClientRect();
	box.style.left = `${Math.max(8, Math.min(x + 14, innerWidth - width - 8))}px`;
	box.style.top = `${y - height - 14 < 8 ? y + 18 : y - height - 14}px`;
}
export const hide_tip = () => { tip().hidden = true; };

export function toast(message) {
	const box = h("div", { class: "toast" }, message);
	document.getElementById("toasts").append(box);
	setTimeout(() => box.remove(), 4000);
}
