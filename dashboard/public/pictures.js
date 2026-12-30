// Pictures of the game. Roblox has the files, their numbers are in game.js and Atlas sends the ones that are newer.
// Until they are there a drawing is shown

import { h, s, icon } from "./dom.js";
import { accounts } from "./store.js";
import { GAME, DARK } from "./game.js";

const KEEP = 3 * 86400_000;
const known = new Map();
try {
	for (const [id, [url, time]] of Object.entries(JSON.parse(localStorage.atlas_pictures ?? "{}"))) if (Date.now() - time < KEEP) known.set(id, [url, time]);
} catch {
	// Broken storage, they are asked for again
}

const waiting = new Map(), asked = new Set();
let timer;
async function ask() {
	timer = null;
	const ids = [...waiting.keys()].filter((id) => !asked.has(id));
	for (let i = 0; i < ids.length; i += 50) {
		const part = ids.slice(i, i + 50);
		for (const id of part) asked.add(id);
		try {
			const found = await (await fetch(`/api/icons?ids=${part.join(",")}`)).json();
			for (const id of part) {
				if (!found[id]) continue;
				known.set(id, [found[id], Date.now()]);
				for (const fill of waiting.get(id) ?? []) fill(found[id]);
				waiting.delete(id);
			}
		} catch {
			// The drawings stay
		}
		// The ones that weren't ready can be asked for again later
		setTimeout(() => { for (const id of part) if (!known.has(id)) asked.delete(id); }, 60_000);
	}
	try {
		localStorage.atlas_pictures = JSON.stringify(Object.fromEntries(known));
	} catch {
		// Full
	}
}

const POTS = { Plastic: "#f5d32c", "Blue Clay": "#3557c9", "Red Clay": "#d8502c", Tacky: "#d9a441", Candy: "#e7b6e6", Pesticide: "#3f9b3a", "Heat-Treated": "#b0432a", Hydroponic: "#4aa3d8", Petal: "#f0a7c4", "Planter Of Plenty": "#e2b93b", Paper: "#d9d4c4", Festive: "#c43838" };
const pot = (color) => s("svg", { viewBox: "0 0 24 24", "aria-hidden": "true" },
	s("path", { d: "M4 9h16l-2 11.5a1.5 1.5 0 0 1-1.5 1.5h-9A1.5 1.5 0 0 1 6 20.5Z", fill: color }), s("path", { d: "M3 5.5A2.5 2.5 0 0 1 5.500 3h13A2.500 2.500 0 0 1 21 5.500V9H3Z", fill: color }), s("path", { d: "M4.500 9h15l-.4 2H4.900Z", fill: "#000", opacity: 0.22 }));
export const NECTARS = { Comforting: "#5f86c4", Motivating: "#a78bfa", Satisfying: "#fb7185", Refreshing: "#4ade80", Invigorating: "#c2584c" };
const drop = (color) => s("svg", { viewBox: "0 0 24 24", "aria-hidden": "true" }, s("circle", { cx: 12, cy: 12, r: 10, fill: "#1d1d1d", stroke: color, "stroke-width": 2.5 }), s("path", { d: "M12 5.500c3 3.800 4.500 6 4.500 8a4.500 4.500 0 0 1-9 0c0-2 1.500-4.200 4.500-8Z", fill: color }));
const BEARS = { "Black Bear": "#3b3b40", "Brown Bear": "#8a5a35", "Mother Bear": "#b27a4b", "Polar Bear": "#e6edf2", "Panda Bear": "#f2f2f2", "Science Bear": "#8d6a4a", "Dapper Bear": "#7d5a44", "Spirit Bear": "#8fd8e8", "Bee Bear": "#e9b93a", "Gummy Bear": "#ee7fd0", "Sun Bear": "#d98a2b", "Stick Bug": "#8bb04a", Onett: "#d2b48c", "Robo Bear": "#8c96a0", "Glitched Bear": "#50c878", "Cub Buddy": "#a87246" };
function npc_drawing(name) {
	const color = BEARS[name] ?? (/Bee/.test(name) ? "#f0c330" : "#9a7b5c");
	return /Bee$/.test(name) ? s("svg", { viewBox: "0 0 24 24", "aria-hidden": "true" },
		s("path", { d: "M8 5C7 3 5.500 2.500 4.500 3M16 5c1-2 2.500-2.500 3.500-2", stroke: "#8a8a8a", fill: "none", "stroke-width": 1.500 }), s("rect", { x: 4, y: 5, width: 16, height: 15, rx: 4, fill: color }), s("rect", { x: 4, y: 14, width: 16, height: 3, fill: "#2a2a2a" }), s("circle", { cx: 9, cy: 10, r: 1.300, fill: "#111" }), s("circle", { cx: 15, cy: 10, r: 1.300, fill: "#111" }))
		: s("svg", { viewBox: "0 0 24 24", "aria-hidden": "true" }, s("circle", { cx: 6, cy: 6.500, r: 3.500, fill: color }), s("circle", { cx: 18, cy: 6.500, r: 3.500, fill: color }), s("rect", { x: 3.500, y: 5, width: 17, height: 16, rx: 6, fill: color }),
			s("ellipse", { cx: 12, cy: 15.500, rx: 4.500, ry: 3.500, fill: "#fff", opacity: 0.35 }), s("circle", { cx: 8.500, cy: 11, r: 1.300, fill: name === "Black Bear" ? "#fff" : "#111" }), s("circle", { cx: 15.500, cy: 11, r: 1.300, fill: name === "Black Bear" ? "#fff" : "#111" }), s("ellipse", { cx: 12, cy: 14, rx: 1.600, ry: 1.100, fill: "#111" }));
}

const DRAWN = { bosses: "skull", toys: "timer", amulets: "gem", gear: "shopping-bag", fields: "flower" };
function drawing(kind, name) {
	if (kind === "npcs") return npc_drawing(name);
	if (DRAWN[kind]) return icon(DRAWN[kind], 24, "soft");
	const planter = /planter/i.test(name) ? Object.keys(POTS).find((key) => name.includes(key)) : null;
	if (planter) return pot(POTS[planter]);
	const nectar = NECTARS[name.replace(/ Nectar$/, "")];
	if (nectar) return drop(nectar);
	return h("span", { class: "letter", "aria-hidden": "true" }, name.slice(0, 1));
}

const find = (kind, name) => {
	for (const account of accounts.values()) { const id = account.state.icons?.[kind]?.[name]; if (id) return id; }
	return Object.hasOwn(GAME[kind] ?? {}, name) ? GAME[kind][name] : null;
};
/** The number of a picture, some things are shown with the picture of something else */
export function number_of(kind, name) {
	if (kind === "npcs") return find("npcs", name.replace(/ \d+$/, ""));
	if (kind === "bosses") return find("mobs", name) ?? find("amulets", `${name} Amulet`);
	if (kind === "items" && !find(kind, name)) return find("items", `The ${name}`) ?? find("beequips", name) ?? find("stickers", name);
	if (kind === "buffs" && !find(kind, name)) return find("items", name) ?? find("fields", name.replace(/ (Winds|Boost)$/, "")) ?? find("npcs", name.replace(/ Morph$/, ""));
	return find(kind, name);
}
/** Calls `fill` with the address as soon as it is known */
export function load(id, fill) {
	if (known.has(id)) return fill(known.get(id)[0]);
	waiting.set(id, [...(waiting.get(id) ?? []), fill]);
	if (!asked.has(id)) timer ??= setTimeout(ask, 60);
}

/** `kind`: "items", "buffs", "amulets", "stickers", "beequips", "bees", "gear", "npcs", "toys", "bosses", "fields" or "photos" */
export function picture(kind, name, className = "") {
	const nectar = kind === "buffs" ? NECTARS[name.replace(/ Nectar$/, "")] : null;
	const box = h("span", { class: `pic ${className}` }, drawing(kind, name)), id = number_of(kind, name);
	if (id) load(id, (url) => {
		const image = h("img", { alt: "", draggable: false, onerror: () => { image.replaceWith(drawing(kind, name)); box.classList.remove("round"); box.style.background = ""; } });
		image.src = url;
		if (DARK.has(id)) image.className = "dark";
		if (nectar) { box.classList.add("round"); box.style.background = nectar; }
		box.replaceChildren(image);
	});
	return box;
}
/** For tooltips: a big one */
export const big = (kind, name) => ({ name, image: () => picture(kind, name, "huge") });

const KINDS = ["fields", "toys", "npcs", "items", "beequips", "mobs"];
const names = new Map();
for (const kind of KINDS) for (const name of Object.keys(GAME[kind])) if (!names.has(name)) names.set(name, kind);
for (const bee of Object.keys(GAME.bees)) if (!names.has(`${bee} Bee`)) names.set(`${bee} Bee`, "bees");
for (const nectar of Object.keys(NECTARS)) names.set(`${nectar} Nectar`, "buffs");
for (const [name, boost] of [["Red Pollen", "Red Boost"], ["Blue Pollen", "Blue Boost"], ["White Pollen", "White Boost"]]) names.set(name, ["buffs", boost]);
const pattern = new RegExp(`\\b(${[...names.keys()].sort((a, b) => b.length - a.length).map((name) => RegExp.escape?.(name) ?? name.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join("|")})(?:e?s)?\\b`);
/** The picture of the first thing in `text` that has one, or null */
export function guess(text, className = "tiny") {
	const name = String(text).match(pattern)?.[1];
	if (!name) return null;
	const kind = names.get(name);
	return Array.isArray(kind) ? picture(...kind, className) : kind === "mobs" ? picture("bosses", name, className) : picture(kind, kind === "bees" ? name.slice(0, -4) : name, className);
}
