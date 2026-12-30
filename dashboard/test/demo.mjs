// node test/demo.mjs [url] [id] [seconds]: pretend scripts of the person that test/discord.mjs lets in
import { readFileSync } from "node:fs";
import { sign_in } from "./user.mjs";

const url = process.argv[2] ?? "http://127.0.0.1:8787";
const { key } = await sign_in(url, process.argv[3] ?? "80351110224678912");
const now = () => Math.floor(Date.now() / 1000);
const start = now();
const stickers = JSON.parse(readFileSync(new URL("stickers.json", import.meta.url)));
const names = Object.keys(stickers);
const pick = (list, seed) => list[(seed * 7919 + 13) % list.length];

const kinds = "Buoyant Tadpole Diamond Music Ninja Bucko Cobalt Fuzzy Vector Windy Digital Bubble Honey Basic Puppy Bear Tabby Festive Shocked Cool Looker Commander Spicy Demon".split(" ");
const mutations = ["Convert Amount", "Gather Amount", "Ability Rate", "Attack", "Movespeed"];
const cells = (seed, count) => Array.from({ length: count }, (_, i) => ({ x: i % 5 + 1, y: Math.floor(i / 5) + 1, t: i % 3 ? pick(kinds.slice(0, 4), i + seed) : pick(kinds, i * 3 + seed), l: 14 + (i + seed) % 7, g: (i + seed) % 5 !== 0, m: i % 4 === 0 ? [mutations[i % 5]] : [], e: i % 6 === 0 ? 1 : 0, ...(i % 6 === 0 ? { q: ["Elf Cap"] } : {}) }));
const menu = { menu: [
	{ Kind: "tab", Title: "Farming", Children: [{ Kind: "folder", Title: "Farming", Children: [
		{ Kind: "switch", Title: "Autofarm", ID: "autofarm" }, { Kind: "dropdown", Title: "Field", ID: "field", Values: ["Pine Tree Forest", "Rose Field"] },
		{ Kind: "slider", Title: "Speed", ID: "speed", Min: 10, Max: 50 }, { Kind: "textbox", Title: "Name <b>x</b>", ID: "name", Options: { ShowIf: { Id: "autofarm" } } },
		{ Kind: "button", Title: "Reset", ID: "reset", Options: { Confirm: "Sure?" } } ] },
	{ Kind: "folder", Title: "Tokens", Children: [{ Kind: "dropdown", Title: "Collect", ID: "tokens", Options: { Multiple: true }, Values: ["Honey", "Blueberry", "Strawberry", "Ticket"] }, { Kind: "label", Text: "Label", ID: "lab" }] }] },
	{ Kind: "tab", Title: "Toys", Children: [{ Kind: "folder", Title: "Toys", Children: [{ Kind: "switch", Title: "Samovar", ID: "samovar" }] }] }] };

// What happens in a minute, every 10 seconds
function detail(minute) {
	const phase = minute % 9, a = phase < 6 ? "gggggg" : phase === 6 ? "gggooc" : "cccccc";
	const u = { Haste: [], "Bomb Combo": [], Focus: [], Melody: [], "Bear Morph": [] };
	const h = [], b = [];
	for (let i = 0; i < 6; i++) {
		const at = phase * 6 + i;
		h.push(Math.floor(a[i] === "c" ? 9e10 * (1 - Math.abs(at - 47) / 9) + 1e9 : 8e8 * (1 + Math.random())));
		b.push(a[i] === "c" ? Math.max(0, 100 - (at - 41) * 9) : Math.min(100, Math.round(at * 2.9)));
		u.Haste.push(a[i] === "g" ? 4 + Math.floor(Math.random() * 7) : 0); u["Bomb Combo"].push(Math.floor(Math.random() * 10)); u.Focus.push(a[i] === "g" ? 6 + i % 5 : 2); u.Melody.push(at % 11 < 8 ? 1 : 0); u["Bear Morph"].push(phase % 3 ? 1 : 0);
	}
	return { a, h, b, u, f: minute % 27 < 18 ? "Pine Tree Forest" : "Rose Field" };
}
const icons = { items: {}, buffs: { Haste: "65867881" }, amulets: {}, stickers, beequips: {} };
const files = (list) => list.map(([n, q, l, b]) => ({ n, q, l, b }));

function make(id, name, seed, honey, rate) {
	const values = { autofarm: seed !== 2, field: "Pine Tree Forest", speed: 29, name: "bee", tokens: { Honey: true }, samovar: false, lab: "King Beetle: Ready" };
	const lines = [["Info", "Buying Beret from Dapper Bear Shop"], ["Info", "Collecting Fireflies (Bee Bear: Night Lights)"], ["Warn", "Path failed, trying again"], ["Info", "Harvesting Hydroponic Planter in Pine Tree Forest"], ["Error", "Failed to reach <img src=x onerror=alert(1)>"], ["Info", "Snow Machine is unlocked and turned on"], ["Info", "Doing Wealth Clock"]];
	let n = 0, full = true, replies = [], changed = null, menu_wanted = seed !== 2;
	const t0 = start;
	const slow = {
		hive: { cells: cells(seed, 50 - seed * 6), slots: 50 - seed * 5 },
		planters: [{ n: "Pesticide Planter", f: "Strawberry Field", p: 100 }, { n: "Blue Clay Planter", f: "Blue Flower Field", p: 63.4, e: t0 + 7860 }, { n: "Red Clay Planter", f: "Pepper Patch", p: 12.5, e: t0 + 10900 }].slice(0, 3 - (seed === 2 ? 1 : 0)),
		quests: [
			{ t: "🔎 Sticker-Seeker: Rank 1", n: "Sticker-Seeker", k: [{ d: "Find 2 Seeker-Stickers Hidden in the 5 Bee Zone.", p: 0, c: 0, a: 2, s: "Doing" }, { d: "Collect Pollen", p: 1, s: "Done" }, { d: "Donate a Sticker to the Public Sticker Board.", p: 0, c: 0, a: 1, s: "Manual", r: "no way to get this yet" }] },
			{ t: "Bucko Bee: Picnic", n: "Bucko Bee", k: [{ d: "Collect 362,000,000 Pollen from the Blue Flower Field.", p: 1, s: "Done" }, { d: "Collect 205 Blueberry Tokens.", p: 1, s: "Done" }, { d: "Defeat 190 Ants.", p: 0.4, c: 76, a: 190, s: "Disabled", r: "the setting for \"Mobs\" is disabled" }] },
			{ t: "Black Bear: Pepper Patrol", n: "Black Bear", k: [{ d: "Collect 400,000,000 Pollen from the Pepper Patch.", p: 0.932, c: 373.1e6, a: 4e8, s: "Doing" }] },
			{ t: "Polar Bear: Pumpkin Pie", n: "Polar Bear", x: true, k: [{ d: "Collect 150,000 Pollen from the Pumpkin Patch.", p: 1, s: "Done" }, { d: "Defeat 8 Mantises.", p: 0.375, c: 3, a: 8, s: "Doing" }] },
			{ t: "Sticker Style", n: "Dapper Bear", k: [{ d: "Collect 2 Days 12 Hours of Motivating Nectar.", p: 0.96, c: 207296, a: 216000, s: "Doing" }, { d: "Collect 100,000,000 Goo from Blue Flowers.", p: 1, s: "Done" }, { d: "Obtain 3 Sprout Stickers to give to Dapper Bear.", p: 0, c: 0, a: 3, s: "Doing" }] }],
		items: { Treat: 2458123, "Royal Jelly": 114753, "Sunflower Seed": 98082, Pineapple: 47604, "Moon Charm": 13313, Gumdrops: 10205, Blueberry: 8043, "Soft Wax": 4364, Neonberry: 3493, Bitterberry: 3411, Strawberry: 2930, Glitter: 373, "Micro-Converter": 1, "Swirled Wax": 22, "Red Extract": 603, "Blue Extract": 259, Oil: 498, Enzymes: 148, Glue: 505, Ticket: 19, "Star Jelly": 676, "Magic Bean": 82, Honeysuckle: 272, "Tropical Drink": 1088, "Purple Potion": 12 },
		gains: { "Sunflower Seed": 202, Coconut: 30, "Royal Jelly": -9900, Treat: 160712, Ticket: 5, Strawberry: 698, Blueberry: 1307, Oil: 3, Glue: 4 },
		amulets: ["Ant Amulet", "Cog Amulet", "King Beetle Amulet", "Moon Amulet", "Shell Amulet", "Star Amulet", "Stick Bug Amulet"].map((a) => ({ n: a, d: ["+12% Capacity", "+3% Critical Chance", "x1.2 Pollen"] })),
		blender: { n: "Red Extract", c: 288, a: 768, e: t0 + 144000 },
		dapper: [["Paperclip", 0.3], ["Smiley Sticker", 1], ["Camo Bandana", 1.1], ["Beret", 3.8], ["Rose Headband", 4.6]].map(([name_, q], i) => ({ n: name_, q, e: t0 + 7000 + i * 5000, locked: i === 4 || undefined, sold: i === 3 || undefined, cost: [{ n: "Ticket", a: 50 * (i + 1) }] })),
		stickers: { size: 60, book: Object.fromEntries(names.slice(seed * 5, 35).map((s, i) => [s, i % 6 === 0 ? 3 : 1])), inbox: Object.fromEntries(names.slice(30, 48 - seed * 4).map((s, i) => [s, i % 4 === 0 ? 7 : 1])) },
		index: { Sticker: names.slice(0, 50), "Cub Skin": names.slice(50, 58), "Hive Skin": names.slice(58) },
		beequips: { case: files([["Beesmas Tree Hat", 1, 10, "Buoyant"], ["Bead Lizard", 0.5, 9, "Tadpole"], ["Elf Cap", 3.2, 3, "Diamond"], ["Candy Ring", 2.8, 14], ["Pinecone", 2.9, 9], ["Kazoo", 4.3, 9, "Music"]]), storage: files([["Beret", 3.8, 11], ["Whistle", 4.9, 8], ["Bang Snap", 1.7, 10], ["Icicles", 4.4, 10]]), inbox: [] },
		toys: [{ n: "Night Memory Match", e: t0 + 12000 }, { n: "Wealth Clock", e: t0 + 1900 }], tickets: 412 + seed * 90, icons, info: { version: "demo" },
	};
	return {
		async push(extra = {}) {
			const t = now();
			const state = { live: { honey: honey += rate / 1200, pollen: 3.1e8 + Math.random() * 2e8, capacity: 6.4e8, field: "Pine Tree Forest", farming: values.autofarm, task: "set_field", status: "Farming Pine Tree Forest",
				uptime: "04:57:39", gain: "7.38T", rate: `${(rate / 1e12).toFixed(3)}T`, hour: "2.35T", clock: 13.65, players: 4, balloon: 5.1e10,
				buffs: [{ n: "Haste", c: 10, e: t + 21 }, { n: "Pine Tree Forest Boost", c: 4, e: t + 610 }, { n: "Super Smoothie", c: 1, e: t + 940 }], nectars: [["Comforting", 0.87], ["Motivating", 0.68], ["Satisfying", 0.77], ["Refreshing", 0.38], ["Invigorating", 0.36]].slice(0, 5 - seed).map(([nectar, share]) => ({ n: nectar, e: t0 + Math.round(share * 86400) })),
				bosses: [{ n: "King Beetle", s: "Ready" }, { n: "Tunnel Bear", s: "12:04" }, { n: "Stump Snail", s: "3:41:20" }], tasks: { set_field: 7200, toys: 900, planters: 420, claim_quests: 260, mobs: 800 } } };
			if (full) Object.assign(state, slow);
			const many = extra.many ?? 1;
			const logs = Array.from({ length: many }, (_, i) => { const [l, s] = lines[n % lines.length]; return { t: t - (many - i) * 40, n: n++, l, s }; });
			const body = { id, name, control: seed !== 2, state, logs, replies, ...(changed ? { values: changed } : {}), ...(menu_wanted ? { menu, values } : {}), ...extra };
			replies = []; changed = null;
			const answer = await (await fetch(`${url}/api/push`, { method: "POST", headers: { "X-Dashboard-Key": key }, body: JSON.stringify(body) })).json();
			full = answer.full; menu_wanted = answer.menu;
			for (const command of answer.commands ?? []) { if (command.type === "set") { values[command.setting] = command.value; changed = { ...changed, [command.setting]: command.value }; } replies.push({ id: command.id, status: "success", message: "" }); }
		},
		async fill(minutes) {
			full = true;
			const samples = [];
			for (let i = minutes; i > 0; i--) if (i < 700 || i > 900) samples.push({ t: start - i * 60, h: honey - i * rate / 60, r: rate * (0.95 + Math.sin(i / 90) * 0.3 + Math.random() * 0.25), p: 1e9, ...(i < 150 ? { d: detail(i) } : {}) });
			for (let i = 0; i < samples.length; i += 60) await this.push({ samples: samples.slice(i, i + 60), many: i ? 1 : 60 });
			full = true;
		},
	};
}
const scripts = [make("123456", "DemoBee", 0, 1.308e14, 1.774e12), make("123457", "Blueberry", 1, 3.621e10, 2.54e9), make("123458", "PollenPal", 2, 3.658e9, 5.167e7)];
await Promise.all(scripts.map((script, i) => script.fill(i ? 200 : 1800)));
console.log(url);
const until = Date.now() + Number(process.argv[4] ?? 600) * 1000;
await scripts[2].push();
while (Date.now() < until) { await scripts[0].push(); await scripts[1].push(); await new Promise((done) => setTimeout(done, 2500)); }
process.exit(0);
