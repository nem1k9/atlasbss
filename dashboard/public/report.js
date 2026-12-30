// The hourly report: one picture that is made from what Atlas wrote down every 10 seconds

import { s } from "./dom.js";
import { t, short, clock, duration, language, locale } from "./text.js";
import { NECTARS, number_of, load } from "./pictures.js";
import { DARK } from "./game.js";
import { list, now, name_of } from "./store.js";

const STEPS = 360, STEP = 10;
const W = 1320, LEFT = 170, PLOT = 660, SIDE = 960, SIDE_W = 340;
const KINDS = { g: ["gather", "#8fe35f"], c: ["convert", "#f6b93b"], o: ["other", "#8494ab"] };
const COLORS = ["#4f8fe8", "#e8e8e8", "#3fd33f", "#e6e04a", "#b0b7c3", "#5b6cf0", "#ff7a45", "#a35be8", "#d8c04a", "#e06fb0", "#d58a4a", "#73c7d8", "#ef6a6a", "#7fd6a8", "#c9a6ff", "#9fb86a"];
const FONT = "'Segoe UI', system-ui, sans-serif";

/** The hour as 360 steps, null where nothing is known */
export function read(minutes, from) {
	const data = { kind: Array(STEPS).fill(null), honey: Array(STEPS).fill(null), bag: Array(STEPS).fill(null), field: Array(STEPS).fill(null), total: Array(STEPS).fill(null), buffs: {} };
	for (const minute of minutes) {
		const detail = minute.detail;
		if (!detail || typeof detail.a !== "string") continue;
		const n = detail.a.length;
		for (let i = 0; i < n; i++) {
			const at = Math.floor((minute.t - (n - i) * STEP - from) / STEP);
			if (at < 0 || at >= STEPS) continue;
			data.kind[at] = KINDS[detail.a[i]] ? detail.a[i] : "o";
			data.honey[at] = Number(detail.h?.[i]) || 0;
			data.bag[at] = Number(detail.b?.[i]) || 0;
			data.field[at] = detail.a[i] === "g" && detail.f ? String(detail.f) : null;
			data.total[at] = minute.honey;
			for (const [name, combos] of Object.entries(detail.u ?? {})) (data.buffs[name] ??= Array(STEPS).fill(0))[at] = Number(combos?.[i]) || 0;
		}
	}
	return data;
}
/** Neighbours with the same value: [value, first step, number of steps] */
function runs(values) {
	const result = [];
	values.forEach((value, i) => { const last = result.at(-1); if (last && last[0] === value) last[2]++; else result.push([value, i, 1]); });
	return result;
}

export function report(account, from, minutes) {
	const data = read(minutes, from);
	const known = data.kind.filter((k) => k !== null).length;
	if (!known) return null;

	const text = (x, y, value, { size = 12, color = "#fafafa", weight = 400, anchor = "start" } = {}) => s("text", { x, y, fill: color, "font-size": size, "font-weight": weight, "text-anchor": anchor }, value);
	const panel = (x, y, w, height) => s("rect", { x, y, width: w, height, rx: 8, fill: "#1b1b1b" });
	const soft = "#a1a1a1", x_of = (i) => LEFT + i / STEPS * PLOT;
	const parts = [];
	/** A picture of the game, returns false if there is none */
	const image = (kind, name, x, y, size) => {
		const id = number_of(kind, name);
		if (!id) return false;
		const box = s("image", { x, y, width: size, height: size, class: DARK.has(id) ? "dark" : null });
		load(id, (url) => box.setAttribute("href", url));
		parts.push(box);
		return true;
	};
	const honey = data.honey.reduce((sum, n) => sum + (n ?? 0), 0);
	const seconds = { g: 0, c: 0, o: 0 };
	for (const kind of data.kind) if (kind) seconds[kind] += STEP;
	const pace = honey / known * STEPS;

	const day = new Date(from * 1000);
	const hour = (time) => new Date(time * 1000).toLocaleTimeString(locale(), { hour: "2-digit", minute: "2-digit" });
	parts.push(text(20, 38, t("report"), { size: 22, weight: 700 }), text(20 + (language === "ru" ? 170 : 160), 38, `${day.toLocaleDateString(locale(), { weekday: "long", day: "numeric", month: "long" })}, ${hour(from)} – ${hour(from + 3600)}`, { size: 13, color: soft }), text(W - 20, 38, name_of(account), { size: 13, color: soft, anchor: "end" }));

	[[t("honey_hour"), short(honey), "#00c950"], [t("per_hour"), `${short(pace)}/${t("h")}`, "#a78bfa"], [t("recorded"), duration(known * STEP), "#51a2ff"], [t("current_honey"), short(data.total.findLast((n) => n !== null)), "#f0b100"], [t("day_pace"), short(pace * 24), "#fafafa"]].forEach(([name, value, color], i) => {
		const w = (W - 40 - 4 * 10) / 5, x = 20 + i * (w + 10);
		parts.push(panel(x, 56, w, 72), text(x + 14, 80, name, { size: 12, color: soft }), text(x + 14, 110, value, { size: 24, weight: 700, color }));
	});

	let y = 146;
	const axis = () => { for (let i = 0; i <= 6; i++) parts.push(text(x_of(i * 60), y + 10, hour(from + i * 600), { size: 10, color: soft, anchor: "middle" })); y += 16; };
	/** A row with its name, the plot and one or two lines on the right */
	const row = (name, height, draw, big, below, kind) => {
		parts.push(panel(20, y, SIDE - 40, height));
		const top = y + 6, inner = height - 12;
		const middle = Math.min(height / 2 + 4, 26), shift = kind && image(kind, name, 30, y + middle - 14, 20) ? 24 : 0, most = shift ? 17 : 20;
		parts.push(text(32 + shift, y + middle, name.length > most ? `${name.slice(0, most - 1)}…` : name, { size: 12, weight: 600 }));
		// Darker while it isn't gathering, so that every row can be compared with the first one
		for (const [kind, start, n] of runs(data.kind)) if (kind !== "g") parts.push(s("rect", { x: x_of(start), y: top, width: n / STEPS * PLOT, height: inner, fill: kind === null ? "#141414" : KINDS[kind][1], opacity: kind === null ? 1 : 0.1 }));
		draw(top, inner);
		const right = LEFT + PLOT + 12;
		if (big) parts.push(text(right, y + (below ? height / 2 - 1 : height / 2 + 4), big, { size: 13, weight: 700 }));
		if (below) parts.push(text(right, y + height / 2 + 13, below, { size: 10, color: soft }));
		y += height + 6;
	};
	const area = (values, max, color, top, height, by_kind) => {
		const y_of = (value) => top + height - Math.min(value / (max || 1), 1) * height;
		for (const [ok, start, n] of runs(values.map((v) => v !== null))) {
			if (!ok) continue;
			const pieces = by_kind ? runs(data.kind.slice(start, start + n)).map(([kind, first, count]) => [KINDS[kind]?.[1] ?? color, start + first, count]) : [[color, start, n]];
			for (const [fill, first, count] of pieces) {
				const end = Math.min(first + count, start + n - 1), points = [];
				for (let i = first; i <= end; i++) points.push(`${x_of(i + 0.5).toFixed(1)} ${y_of(values[i]).toFixed(1)}`);
				if (points.length < 2) continue;
				parts.push(s("path", { d: `M${points.join("L")}L${x_of(end + 0.5).toFixed(1)} ${top + height}L${x_of(first + 0.5).toFixed(1)} ${top + height}Z`, fill, opacity: 0.22 }), s("path", { d: `M${points.join("L")}`, fill: "none", stroke: fill, "stroke-width": 1.6, "stroke-linejoin": "round" }));
			}
		}
	};

	axis();
	row(t("activity"), 30, (top, height) => {
		for (const [kind, start, n] of runs(data.kind)) {
			if (!kind) continue;
			const width = n / STEPS * PLOT;
			parts.push(s("rect", { x: x_of(start) + 0.5, y: top, width: Math.max(width - 1, 0.5), height, rx: 2, fill: KINDS[kind][1] }));
			if (width > 38) parts.push(text(x_of(start) + width / 2, top + height / 2 + 4, clock(n * STEP).slice(3), { size: 10, weight: 600, color: "#111", anchor: "middle" }));
		}
	}, String(runs(data.kind).filter(([kind]) => kind === "c").length), t("conversions").toLowerCase());
	row(t("field"), 28, (top, height) => {
		// The same field again after a conversion is one piece
		let field = null;
		const fields = data.field.map((name, i) => (data.kind[i] === null ? (field = null) : (field = name ?? field)));
		for (const [name, start, n] of runs(fields)) {
			if (!name) continue;
			const width = n / STEPS * PLOT, fits = Math.floor((width - 8) / 6);
			parts.push(s("rect", { x: x_of(start), y: top, width: Math.max(width - 1, 0.5), height, rx: 2, fill: "#333" }));
			if (fits > 3) parts.push(text(x_of(start) + width / 2, top + height / 2 + 4, name.length > fits ? `${name.slice(0, fits - 1)}…` : name, { size: 10, anchor: "middle" }));
		}
	});
	const speed = data.honey.map((n) => (n === null ? null : n / STEP)), peak = Math.max(...speed.map((n) => n ?? 0));
	row(t("honey_second"), 130, (top, height) => area(speed, peak, "#8fe35f", top, height, true), `${short(honey / known / STEP)}/${t("s")}`, t("peak", short(peak)));
	Object.values(KINDS).forEach(([name, color], i) => parts.push(s("circle", { cx: 37, cy: y - 96 + i * 16, r: 4, fill: color }), text(47, y - 92 + i * 16, t(name), { size: 11, color: soft })));
	let sum = 0;
	const grown = data.honey.map((n) => (n === null ? null : (sum += n)));
	row(t("total_honey"), 56, (top, height) => area(grown, sum, "#8fe35f", top, height), `+${short(honey)}`);
	const full = data.bag.filter((n) => n !== null && n >= 99).length * STEP;
	row(t("bag"), 66, (top, height) => data.bag.forEach((n, i) => { if (n) parts.push(s("rect", { x: x_of(i), y: top + height * (1 - n / 100), width: PLOT / STEPS + 0.3, height: height * n / 100, fill: `hsl(${Math.round(130 - n * 1.3)} 80% 48%)`, opacity: 0.85 })); }), duration(full), t("full_bag"));

	const buffs = Object.entries(data.buffs).map(([name, values]) => ({ name, values, active: values.filter((n, i) => n > 0 && data.kind[i] !== null).length, max: Math.max(...values) })).filter((b) => b.active).toSorted((a, b) => (b.max > 1) - (a.max > 1) || b.active - a.active).slice(0, 16);
	if (buffs.length) axis();
	buffs.forEach(({ name, values, active, max }, i) => row(name, max > 1 ? 40 : 26, (top, height) => {
		if (max > 1) area(values.map((n, at) => (data.kind[at] === null ? null : n)), max, COLORS[i], top, height);
		else for (const [on, start, n] of runs(values.map((n) => n > 0))) if (on) parts.push(s("rect", { x: x_of(start), y: top, width: Math.max(n / STEPS * PLOT - 0.5, 0.5), height, fill: COLORS[i] }));
	}, t("active_time", Math.round(active / known * 100)), max > 1 ? t("at_most", max) : null, "buffs"));
	axis();

	// The right side
	let side = 146;
	const box = (title, lines, height = 40 + lines.length * 20, kind = null) => {
		parts.push(panel(SIDE, side, SIDE_W, height), text(SIDE + 14, side + 24, title, { size: 14, weight: 700 }));
		lines.forEach(([name, value, color, thing = name], i) => parts.push(text(SIDE + 14 + (kind && image(kind, thing, SIDE + 12, side + 34 + i * 20, 17) ? 23 : 0), side + 48 + i * 20, name, { size: 12, color: color ?? soft }), text(SIDE + SIDE_W - 14, side + 48 + i * 20, value, { size: 12, weight: 600, anchor: "end" })));
		side += height + 8;
	};
	const pie_top = side;
	box(t("time"), [], 132);
	let angle = -Math.PI / 2;
	Object.entries(KINDS).forEach(([kind, [name, color]], i) => {
		const share = seconds[kind] / (known * STEP), end = angle + share * Math.PI * 2, cx = SIDE + 64, cy = pie_top + 80, r = 40;
		if (share > 0.999) parts.push(s("circle", { cx, cy, r, fill: color }));
		else if (share > 0) parts.push(s("path", { d: `M${cx} ${cy}L${cx + r * Math.cos(angle)} ${cy + r * Math.sin(angle)}A${r} ${r} 0 ${share > 0.5 ? 1 : 0} 1 ${cx + r * Math.cos(end)} ${cy + r * Math.sin(end)}Z`, fill: color, stroke: "#1b1b1b", "stroke-width": 1.5 }));
		angle = end;
		const line = pie_top + 58 + i * 24;
		parts.push(s("circle", { cx: SIDE + 132, cy: line - 4, r: 4, fill: color }), text(SIDE + 144, line, t(name), { size: 12, color: soft }), text(SIDE + SIDE_W - 74, line, `${Math.round(share * 100)}%`, { size: 12, weight: 700, anchor: "end" }), text(SIDE + SIDE_W - 14, line, duration(seconds[kind]), { size: 10, color: soft, anchor: "end" }));
	});

	let best = 0, best_at = 0, window = 0;
	data.honey.forEach((n, i) => { window += (n ?? 0) - (i >= 60 ? data.honey[i - 60] ?? 0 : 0); if (window > best) { best = window; best_at = Math.max(i - 59, 0); } });
	const longest = (test) => runs(data.kind.map((k) => (k === null ? null : test(k)))).filter(([ok]) => ok).toSorted((a, b) => b[2] - a[2])[0];
	const gather = longest((k) => k === "g"), rest = longest((k) => k !== "g");
	box(t("highlights"), [seconds.g ? [t("per_gather"), short(honey / seconds.g * 3600)] : null, [`${t("best_10")}, ${hour(from + best_at * STEP)}`, short(best)], gather ? [`${t("longest_gather")}, ${hour(from + gather[1] * STEP)}`, duration(gather[2] * STEP)] : null, rest ? [`${t("longest_other")}, ${hour(from + rest[1] * STEP)}`, duration(rest[2] * STEP)] : null].filter(Boolean));

	const conversions = runs(data.kind).filter(([kind]) => kind === "c").map(([, start, n]) => [`${hour(from + start * STEP)}, ${duration(n * STEP)}`, short(data.honey.slice(start, start + n + 1).reduce((a, b) => a + (b ?? 0), 0))]);
	if (conversions.length) box(t("conversions"), conversions.slice(-10));
	const planters = list(account.state.planters);
	if (planters.length) box(t("planters"), planters.map((p) => [`${p.n}, ${p.f}`.slice(0, 38), p.e && p.e > now() ? clock(p.e - now(), false) : t("ready"), null, p.n]), undefined, "items");
	const nectars = list(account.state.live?.nectars).filter((n) => n.e > now());
	if (nectars.length) box(t("nectars"), nectars.map((n) => [n.n, `${Math.min(100, Math.round((n.e - now()) / 864))}%`, NECTARS[n.n]]));
	const fields = {};
	for (const name of data.field) if (name) fields[name] = (fields[name] ?? 0) + STEP;
	const by_time = Object.entries(fields).toSorted((a, b) => b[1] - a[1]).slice(0, 6);
	if (by_time.length) box(t("by_field"), by_time.map(([name, n]) => [name, duration(n)]), undefined, "fields");

	const height = Math.max(y, side) + 12;
	return s("svg", { xmlns: "http://www.w3.org/2000/svg", class: "report", viewBox: `0 0 ${W} ${height}`, width: W, height, "font-family": FONT, role: "img", "aria-label": `${t("report")}: ${short(honey)}` }, s("rect", { width: W, height, fill: "#121212" }), parts);
}

export async function to_png(svg) {
	const { width, height } = svg.viewBox.baseVal;
	// A picture can only have others in it if they are part of the file
	const copy = svg.cloneNode(true);
	await Promise.all([...copy.querySelectorAll("image")].map(async (image) => {
		try {
			const blob = await (await fetch(image.getAttribute("href"))).blob(), reader = new FileReader();
			await new Promise((done, fail) => { reader.onload = done; reader.onerror = fail; reader.readAsDataURL(new Blob([blob], { type: "image/png" })); });
			image.setAttribute("href", reader.result);
			if (image.classList.contains("dark")) image.setAttribute("style", "filter:invert(1)");
		} catch {
			image.remove();
		}
	}));
	const url = URL.createObjectURL(new Blob([new XMLSerializer().serializeToString(copy)], { type: "image/svg+xml" }));
	try {
		const image = new Image();
		image.src = url;
		await image.decode();
		const canvas = document.createElement("canvas");
		canvas.width = width * 2; canvas.height = height * 2;
		canvas.getContext("2d").drawImage(image, 0, 0, canvas.width, canvas.height);
		return await new Promise((done, fail) => canvas.toBlob((blob) => (blob ? done(blob) : fail(new Error("no picture"))), "image/png"));
	} finally {
		URL.revokeObjectURL(url);
	}
}
