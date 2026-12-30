import { h, s, with_tip } from "./dom.js";
import { t } from "./text.js";
import { picture, load, big } from "./pictures.js";
import { FACES as REAL } from "./game.js";

const RARITIES = {
	Common: ["#b07a3e", "Basic"], Rare: ["#d5dae0", "Bomber Rascal Bumble Cool Brave Hasty Rad Looker Stubborn"],
	Epic: ["#f6cb1c", "Shocked Demo Bubble Rage Frosty Exhausted Bucko Riley Honey Fire Commander"],
	Legendary: ["#4eeede", "Baby Diamond Lion Shy Demon Ninja Music Carpenter"], Mythic: ["#b8a0fa", "Tadpole Vector Spicy Fuzzy Buoyant Precise"],
	Event: ["#a0e667", "Bear Photon Tabby Gummy Cobalt Crimson Puppy Vicious Festive Windy Digital"],
};
const rarity = Object.fromEntries(Object.entries(RARITIES).flatMap(([name, [, bees]]) => bees.split(" ").map((bee) => [bee, name])));
export const rarity_of = (bee) => rarity[bee] ?? "Event";

// Own drawings: eyes, mouth and color of every bee
const INK = "#1c2733", BLUE = "#3a86cf", RED = "#d9442b";
const EYES = {
	dot: "M8 10.500a1.600 2 0 1 0 .01 0ZM16 10.500a1.600 2 0 1 0 .01 0Z", tall: "M7 6h2.600v6.500H7ZM14.400 6H17v6.500h-2.600Z", gem: "M8 6l2.200 3.800L8 13.500 5.800 9.800ZM16 6l2.200 3.800-2.200 3.700-2.200-3.700Z",
	sad: "M6 11.500q2-3 4.500-2.500M18 11.500q-2-3-4.500-2.500", happy: "M5.800 11q2-3.500 4.400 0M13.800 11q2-3.500 4.400 0", angry: "M5.500 7.500l5 3v2l-4.500-1.500ZM18.500 7.500l-5 3v2l4.500-1.500Z",
	band: "M3.500 8h17v4.500h-17Z", shades: "M4 8h16v1l-1.500 4H14l-1.500-3.500h-1L10 13H5.500L4 9Z", closed: "M5.500 11h5M13.500 11h5", wide: "M8 9.500a2.600 2.600 0 1 0 .01 0ZM16 9.500a2.600 2.600 0 1 0 .01 0Z", pixel: "M6 8h2v2H6ZM8 10h2v2H8ZM14 10h2v2h-2ZM16 8h2v2h-2Z",
	spiral: "M8 10a1 1 0 1 1-1 1 2.300 2.300 0 1 1 2.300 2.300M16 10a1 1 0 1 1-1 1 2.300 2.300 0 1 1 2.300 2.300", note: "M7 15.500V7l5-1.500v7M7 15.500a1.500 1.500 0 1 1-1.500-1.500M17 14V8M17 14a1.500 1.500 0 1 1-1.500-1.500M17 8l2 1.500",
};
const LINES = new Set(["sad", "happy", "closed", "spiral", "note"]);
const MOUTHS = { smile: "M8.500 15.500q3.500 3.200 7 0", flat: "M9 16.500h6", frown: "M8.500 17.500q3.500-3 7 0", open: "M10.500 15h3v3.200h-3Z", cat: "M8.500 15.500q1.800 2.500 3.500 0 1.700 2.500 3.500 0", teeth: "M8 15h8v2.600H8ZM10.700 15v2.600M13.300 15v2.600", none: "", whisker: "M9.500 15.500q2.500 2.500 5 0M3.500 14l3.500.6M3.500 16.500l3.500-.6M20.500 14l-3.500.6M20.500 16.500l-3.500-.6" };
const FACES = {
	Basic: ["dot", "smile"], Bomber: ["wide", "open"], Rascal: ["angry", "smile", RED], Bumble: ["dot", "flat", BLUE], Cool: ["closed", "smile", BLUE], Brave: ["angry", "flat"], Hasty: ["tall", "none"], Rad: ["shades", "smile", RED], Looker: ["tall", "flat"], Stubborn: ["band", "frown"],
	Shocked: ["tall", "open"], Demo: ["angry", "teeth"], Bubble: ["sad", "open", BLUE], Rage: ["angry", "frown", RED], Frosty: ["wide", "smile", BLUE], Exhausted: ["sad", "frown"], Bucko: ["angry", "whisker", BLUE], Riley: ["angry", "whisker", RED], Honey: ["happy", "smile"], Fire: ["happy", "teeth", RED], Commander: ["shades", "flat"],
	Baby: ["wide", "cat"], Diamond: ["gem", "smile", BLUE], Lion: ["dot", "whisker"], Shy: ["sad", "flat", RED], Demon: ["angry", "teeth", RED], Ninja: ["band", "none", BLUE], Music: ["note", "none"], Carpenter: ["closed", "flat"],
	Tadpole: ["happy", "smile", BLUE], Vector: ["pixel", "flat"], Spicy: ["angry", "smile", RED], Fuzzy: ["happy", "cat"], Buoyant: ["happy", "open", BLUE], Precise: ["dot", "flat", RED],
	Bear: ["tall", "cat"], Photon: ["wide", "none"], Tabby: ["dot", "whisker"], Gummy: ["wide", "smile", "#c23fa8"], Cobalt: ["angry", "flat", BLUE], Crimson: ["angry", "flat", RED], Puppy: ["wide", "cat"], Vicious: ["angry", "teeth"], Festive: ["happy", "smile", RED], Windy: ["spiral", "open"], Digital: ["pixel", "smile"],
};
function face(bee, x, y, size, color) {
	const [eyes, mouth, own] = FACES[bee] ?? ["dot", "smile"];
	const ink = color ?? own ?? INK, line = { fill: "none", stroke: ink, "stroke-width": 1.700, "stroke-linecap": "round", "stroke-linejoin": "round" };
	return s("g", { transform: `translate(${x} ${y}) scale(${size / 24})` }, s("path", { d: EYES[eyes], ...(LINES.has(eyes) ? line : { fill: ink }) }), s("path", { d: MOUTHS[mouth], ...line }));
}

const MUTATIONS = [[/convert/i, "#ffd23f"], [/gather/i, "#8ef58e"], [/attack/i, "#ff8a8a"], [/ability/i, "#d6a6ff"], [/energy/i, "#d9a066"], [/movespeed|speed/i, "#7fc8ff"], [/critical/i, "#ffb3e2"]];
const level_color = (bee) => { const name = bee.m?.[0]; return name ? (MUTATIONS.find(([pattern]) => pattern.test(name))?.[1] ?? "#fff") : "#fff"; };

const R = 40, W = Math.sqrt(3) * R, COLUMNS = 5, ROWS = 10;
const hexagon = (cx, cy, r) => Array.from({ length: 6 }, (_, i) => `${(cx + r * Math.cos(Math.PI / 3 * i)).toFixed(1)},${(cy + r * Math.sin(Math.PI / 3 * i)).toFixed(1)}`).join(" ");
const cells_of = (hive) => (Array.isArray(hive?.cells) ? hive.cells : []);

// The pictures of the faces are white, so they are used to cut the face out of its color
let combs = 0;
function face_maker(svg) {
	const id = `face-${++combs}`, cut = new Map();
	return (bee, x, y, size) => {
		const group = s("g", null, face(bee, x - size * 0.13, y - size * 0.13, size * 1.26));
		if (!REAL[bee]) return group;
		const [number, color] = REAL[bee], name = `${id}-${bee}`;
		if (!cut.has(bee)) {
			const image = s("image", { width: 1, height: 1 });
			svg.append(s("mask", { id: name, maskContentUnits: "objectBoundingBox" }, image));
			const shown = [];
			cut.set(bee, shown);
			load(number, (url) => { image.addEventListener("load", () => { for (const show of shown) show(); shown.done = true; }); image.setAttribute("href", url); });
		}
		const show = () => group.replaceChildren(s("rect", { x, y, width: size, height: size, fill: color, mask: `url(#${name})` }));
		if (cut.get(bee).done) show(); else cut.get(bee).push(show);
		return group;
	};
}
/** A small hive to look at, `wide` puts it on its side */
export function mini_comb(hive, wide) {
	const cells = cells_of(hive), across = R * 2 + (COLUMNS - 1) * R * 1.5, along = W * (ROWS + 0.5);
	const svg = s("svg", { class: "mini-comb", viewBox: wide ? `0 0 ${along} ${across}` : `0 0 ${across} ${along}`, "aria-hidden": "true" });
	const bees = new Map(cells.map((bee) => [`${bee.x}:${bee.y}`, bee])), make = face_maker(svg);
	for (let y = 1; y <= ROWS; y++) for (let x = 1; x <= COLUMNS; x++) {
		const a = R + (x - 1) * R * 1.5, b = W / 2 + (y - 1) * W + (x % 2 ? 0 : W / 2), [cx, cy] = wide ? [b, a] : [a, along - b], bee = bees.get(`${x}:${y}`);
		const shape = (r) => Array.from({ length: 6 }, (_, i) => { const angle = Math.PI / 3 * i + (wide ? Math.PI / 6 : 0); return `${(cx + r * Math.cos(angle)).toFixed(1)},${(cy + r * Math.sin(angle)).toFixed(1)}`; }).join(" ");
		if (!bee) { svg.append(s("polygon", { points: shape(R - 2), fill: "#ffffff", opacity: 0.06 })); continue; }
		svg.append(s("polygon", { points: shape(R - 1), fill: bee.g ? "#ffef14" : "#8a5a1c" }), s("polygon", { points: shape(R - 6), fill: RARITIES[rarity_of(bee.t)][0] }), make(bee.t, cx - 23, cy - 23, 46));
	}
	return svg;
}

/** The hive the way it looks in the game: row 1 is at the bottom */
export function comb(hive) {
	const bees = new Map(cells_of(hive).map((bee) => [`${bee.x}:${bee.y}`, bee]));
	const width = R * 2 + (COLUMNS - 1) * R * 1.500, height = W * (ROWS + 0.500);
	const svg = s("svg", { class: "comb", viewBox: `0 0 ${width} ${height}`, role: "group", "aria-label": t("hive") });
	const gear = [], make = face_maker(svg);
	let slot = 0;
	for (let y = 1; y <= ROWS; y++) {
		for (let x = 1; x <= COLUMNS; x++) {
			slot++;
			const cx = R + (x - 1) * R * 1.500, cy = height - W / 2 - (y - 1) * W - (x % 2 ? 0 : W / 2), bee = bees.get(`${x}:${y}`);
			if (!bee) {
				svg.append(s("polygon", { class: slot <= hive.slots ? "cell free" : "cell shut", points: hexagon(cx, cy, R - 2) }));
				continue;
			}
			const worn = Array.isArray(bee.q) ? bee.q : [];
			const lines = [`${rarity_of(bee.t)}, ${t("level", bee.l)}`, bee.g ? t("gifted") : null, bee.m?.length ? t("mutation", bee.m.join(", ")) : null, worn.length || bee.e ? t("wears", worn.join(", ") || bee.e) : null].filter(Boolean);
			svg.append(with_tip(s("g", { class: "bee", tabindex: 0, role: "img", "aria-label": `${bee.t} Bee, ${lines.join(", ")}` },
				s("polygon", { points: hexagon(cx, cy, R - 1), fill: bee.g ? "#ffef14" : "#8a5a1c" }), s("polygon", { points: hexagon(cx, cy, R - 5.500), fill: RARITIES[rarity_of(bee.t)][0] }),
				make(bee.t, cx - 23, cy - 26, 46), s("text", { class: "lvl", x: cx - 27, y: cy + 21, fill: level_color(bee) }, String(bee.l))), { ...big("bees", bee.t), name: `${bee.t} Bee` }, ...lines));
			for (const [i, name] of worn.slice(0, 2).entries()) {
				const box = h("span", { class: "gear" }, picture("beequips", name));
				Object.assign(box.style, { left: `${(cx + 12 - i * 13) / width * 100}%`, top: `${(cy + 8) / height * 100}%` });
				gear.push(box);
			}
		}
	}
	return h("div", { class: "comb-box" }, h("div", { class: "comb-in" }, svg, gear));
}

export function facts(hive) {
	const cells = cells_of(hive);
	return { bees: cells.length, slots: hive?.slots ?? 0, level: cells.length ? cells.reduce((sum, bee) => sum + bee.l, 0) / cells.length : 0, gifted: cells.filter((bee) => bee.g).length, mutated: cells.filter((bee) => bee.m?.length).length };
}
export function kinds(hive) {
	const counts = {};
	for (const bee of cells_of(hive)) counts[bee.t] = (counts[bee.t] ?? 0) + 1;
	return Object.entries(counts).toSorted((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]));
}
export const bee_row = (bee, value) => h("li", null, picture("bees", bee, "bee-pic"), h("span", { class: "grow" }, `${bee} Bee`), value);

export function composition(hive) {
	const all = facts(hive);
	const fact = (name, value) => h("div", null, h("dt", null, name), h("dd", null, value));
	return h("div", { class: "comb-side" }, h("h3", null, t("composition")),
		h("dl", null, fact(t("bees"), `${all.bees}/${all.slots}`), fact(t("average_level"), all.level.toFixed(1)), fact(t("gifted"), all.gifted), fact(t("mutated"), all.mutated)),
		h("ul", { tabIndex: 0 }, kinds(hive).map(([bee, n]) => bee_row(bee, h("b", null, `x${n}`)))));
}
export const hive_view = (hive) => (cells_of(hive).length ? h("div", { class: "hive-view" }, comb(hive), composition(hive)) : h("p", { class: "empty" }, t("no_hive")));
