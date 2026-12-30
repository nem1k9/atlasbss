import { h, s, show_tip, hide_tip } from "./dom.js";
import { t } from "./text.js";

export const RARITY = {
	Common: "Basic", Rare: "Bomber Rascal Bumble Cool Brave Hasty Rad Looker Stubborn",
	Epic: "Shocked Demo Bubble Rage Frosty Exhausted Bucko Riley Honey Fire Commander",
	Legendary: "Baby Diamond Lion Shy Demon Ninja Music Carpenter", Mythic: "Tadpole Vector Spicy Fuzzy Buoyant Precise",
	Event: "Bear Photon Tabby Gummy Cobalt Crimson Puppy Vicious Festive Windy Digital",
};
const rarity = Object.fromEntries(Object.entries(RARITY).flatMap(([name, bees]) => bees.split(" ").map((bee) => [bee, name])));
export const rarity_of = (bee) => rarity[bee] ?? "Event";
export const color_of = (name) => `var(--${name.toLowerCase()})`;

const R = 38, W = Math.sqrt(3) * R, COLUMNS = 5, ROWS = 10;
const hexagon = (cx, cy, r) => Array.from({ length: 6 }, (_, i) => {
	const a = Math.PI / 3 * i;
	return `${(cx + r * Math.cos(a)).toFixed(1)},${(cy + r * Math.sin(a)).toFixed(1)}`;
}).join(" ");
const star = (cx, cy, r) => Array.from({ length: 10 }, (_, i) => {
	const a = Math.PI / 5 * i - Math.PI / 2, size = i % 2 ? r * 0.45 : r;
	return `${(cx + size * Math.cos(a)).toFixed(1)},${(cy + size * Math.sin(a)).toFixed(1)}`;
}).join(" ");

export function describe(bee) {
	return [`${rarity_of(bee.t)}, ${t("level", bee.l)}`, bee.g ? t("gifted") : null, bee.m?.length ? t("mutation", bee.m.join(", ")) : null, bee.e ? t("beequips", bee.e) : null].filter(Boolean);
}

/** The hive the way it looks in the game: row 1 is at the bottom */
export function comb(hive) {
	const bees = new Map(hive.cells.map((bee) => [`${bee.x}:${bee.y}`, bee]));
	const width = R * 2 + (COLUMNS - 1) * R * 1.5, height = W * (ROWS + 0.5);
	const svg = s("svg", { class: "comb", viewBox: `0 0 ${width} ${height}`, role: "group", "aria-label": t("hive") });
	let slot = 0;

	for (let y = 1; y <= ROWS; y++) {
		for (let x = 1; x <= COLUMNS; x++) {
			slot++;
			const cx = R + (x - 1) * R * 1.5, cy = height - W / 2 - (y - 1) * W - (x % 2 ? 0 : W / 2);
			const bee = bees.get(`${x}:${y}`);
			if (!bee) {
				svg.append(s("polygon", { class: slot <= hive.slots ? "cell free" : "shut", points: hexagon(cx, cy, R - 1.5) }));
				continue;
			}
			const lines = describe(bee);
			const name = bee.t.length > 9 ? `${bee.t.slice(0, 8)}.` : bee.t;
			const show = (event) => {
				const box = event.currentTarget.getBoundingClientRect();
				show_tip(event.clientX || box.left + box.width / 2, event.clientY || box.top, bee.t, ...lines);
			};
			svg.append(s("g", { tabindex: 0, role: "img", "aria-label": `${bee.t}, ${lines.join(", ")}`, onpointermove: show, onpointerleave: hide_tip, onfocus: show, onblur: hide_tip },
				s("polygon", { class: "cell", points: hexagon(cx, cy, R - 1.5), fill: color_of(rarity_of(bee.t)) }),
				bee.g ? s("polygon", { class: "star", points: star(cx, cy - 21, 6) }) : null,
				s("text", { class: "lvl", x: cx, y: cy + 6 }, String(bee.l)),
				s("text", { class: "who", x: cx, y: cy + 20 }, name)));
		}
	}
	return svg;
}
export function comb_keys(hive) {
	const counts = {};
	for (const bee of hive.cells) counts[rarity_of(bee.t)] = (counts[rarity_of(bee.t)] ?? 0) + 1;
	return h("div", { class: "keys" }, Object.keys(RARITY).filter((name) => counts[name]).map((name) => {
		const box = h("i");
		box.style.background = color_of(name);
		return h("span", null, box, `${name} ${counts[name]}`);
	}), h("span", null, `★ ${t("gifted")} ${hive.cells.filter((bee) => bee.g).length}`));
}
