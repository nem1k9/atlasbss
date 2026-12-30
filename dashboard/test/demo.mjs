// node test/demo.mjs [url]: a pretend script, prints the link of its dashboard
const url = process.argv[2] ?? "http://127.0.0.1:8787";
const key = process.argv[3] ?? "demo".repeat(10);
const now = () => Math.floor(Date.now() / 1000);
const kinds = "Buoyant Tadpole Diamond Music Ninja Bucko Cobalt Fuzzy Vector Windy Digital Bubble Honey Basic Puppy".split(" ");
const cells = Array.from({ length: 43 }, (_, i) => ({ x: i % 5 + 1, y: Math.floor(i / 5) + 1, t: kinds[i * 7 % kinds.length], l: 14 + i % 7, g: i % 3 !== 0, m: i % 11 === 0 ? ["Convert Amount"] : [], e: i % 4 === 0 ? 1 : 0 }));
const menu = { menu: [
	{ Kind: "tab", Title: "Farming", Children: [{ Kind: "folder", Title: "Farming", Children: [
		{ Kind: "switch", Title: "Autofarm", ID: "autofarm" }, { Kind: "dropdown", Title: "Field", ID: "field", Values: ["Pine Tree Forest", "Rose Field"] },
		{ Kind: "slider", Title: "Speed", ID: "speed", Min: 10, Max: 50 }, { Kind: "textbox", Title: "Name <b>x</b>", ID: "name", Options: { ShowIf: { Id: "autofarm" } } },
		{ Kind: "button", Title: "Reset", ID: "reset", Options: { Confirm: "Sure?" } } ] },
	{ Kind: "folder", Title: "Tokens", Children: [{ Kind: "dropdown", Title: "Collect", ID: "tokens", Options: { Multiple: true }, Values: ["Honey", "Blueberry", "Strawberry", "Ticket"] }, { Kind: "label", Text: "Label", ID: "lab" }] }] },
	{ Kind: "tab", Title: "Toys", Children: [{ Kind: "folder", Title: "Toys", Children: [{ Kind: "switch", Title: "Samovar", ID: "samovar" }] }] }] };
const values = { autofarm: true, field: "Pine Tree Forest", speed: 29, name: "bee", tokens: { Honey: true }, samovar: false, lab: "King Beetle: Ready" };
const start = now();
const samples = [];
for (let i = 60 * 30; i > 0; i--) if (i < 700 || i > 900) samples.push({ t: start - i * 60, h: 4.1e13 - i * 1.6e10, r: (0.95 + Math.sin(i / 90) * 0.3 + Math.random() * 0.25) * 1e12, p: 1e9 });
let n = 0, honey = 4.1858e13, full = true, replies = [], changed = null, menu_wanted = true;
const lines = [["Info", "Farming Pine Tree Forest"], ["Info", "Collecting Fireflies (Bee Bear: Night Lights)"], ["Warn", "Path failed, trying again"], ["Info", "Harvesting Hydroponic Planter in Pine Tree Forest"], ["Error", "Failed to reach <img src=x onerror=alert(1)>"], ["Info", "Snow Machine is unlocked and turned on"]];
async function push(extra = {}) {
	const t = now();
	const state = { live: { honey: honey += 8e8, pollen: 3.1e8 + Math.random() * 2e8, capacity: 6.4e8, field: "Pine Tree Forest", farming: values.autofarm, task: "set_field", status: "Farming Pine Tree Forest", note: "(Bee Bear: Night Lights)",
		uptime: "03:12:45", gain: "3.1T", rate: "972.5B", hour: "1.02T", clock: 13.65, players: 4, balloon: 5.1e10,
		buffs: [{ n: "Haste", c: 10, e: t + 21 }, { n: "Pine Tree Forest Boost", c: 4, e: t + 610 }, { n: "Super Smoothie", c: 1, e: t + 940 }], nectars: [{ n: "Comforting", e: t + 40000 }, { n: "Invigorating", e: t + 7600 }],
		bosses: [{ n: "King Beetle", s: "Ready" }, { n: "Tunnel Bear", s: "12:04" }, { n: "Stump Snail", s: "3:41:20" }], tasks: { set_field: 7200, toys: 900, planters: 420, claim_quests: 260, mobs: 800 } } };
	if (full) Object.assign(state, { hive: { cells, slots: 45 }, planters: [{ n: "Hydroponic Planter", f: "Pine Tree Forest", p: 63.4, e: start + 5400 }, { n: "Tacky Planter", f: "Sunflower Field", p: 100 }, { n: "Pesticide Planter", f: "Strawberry Field", p: 12.5, e: start + 30000 }],
		quests: [{ t: "Bee Bear: Night Lights", d: "Collect 30 Tokens From Fireflies", p: 0.4, s: "Doing" }, { t: "Bee Bear: Night Lights", d: "Defeat 5 Werewolves", p: 0.2, s: "Disabled", r: "the setting for \"Mobs\" is disabled" }, { t: "Dapper Bear: Leaf Lookout", d: "Collect 4 Hastate Leaf stickers", p: 0.75, s: "Manual", r: "no way to get this yet" }],
		items: { "Royal Jelly": 5800123, Glitter: 41, "Micro-Converter": 512, "Swirled Wax": 7, Gumdrops: 1833, "Red Extract": 220, Oil: 91, Enzymes: 77, Ticket: 12030, Snowflake: 804 }, gains: { Snowflake: 51, Ticket: 12, "Royal Jelly": -9900 }, totals: { stickers: 56 }, toys: [{ n: "Night Memory Match", e: start + 12000 }, { n: "Wealth Clock", e: start + 1900 }] });
	const logs = Array.from({ length: extra.many ?? 1 }, (_, i) => { const [l, s] = lines[n % lines.length]; return { t: t - ((extra.many ?? 1) - i) * 40, n: n++, l, s }; });
	const body = { id: "123456", name: "DemoBee", control: true, state, logs, replies, ...(changed ? { values: changed } : {}), ...(menu_wanted ? { menu, values } : {}), ...extra };
	replies = []; changed = null;
	const answer = await (await fetch(`${url}/api/push`, { method: "POST", headers: { "X-Dashboard-Key": key }, body: JSON.stringify(body) })).json();
	full = answer.full; menu_wanted = answer.menu;
	for (const command of answer.commands ?? []) { if (command.type === "set") { values[command.setting] = command.value; changed = { [command.setting]: command.value }; } replies.push({ id: command.id, status: "success", message: "" }); }
	return answer;
}
for (let i = 0; i < samples.length; i += 60) await push({ samples: samples.slice(i, i + 60), many: i ? 1 : 60 });
full = menu_wanted = true;
console.log(`${url}/#${key}`);
const until = Date.now() + Number(process.argv[4] ?? 600) * 1000;
while (Date.now() < until) { await push(); await new Promise((done) => setTimeout(done, 2500)); }
process.exit(0);
