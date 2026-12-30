import { h, s, show_tip, hide_tip } from "./dom.js";
import { t, short, locale } from "./text.js";

const TOP = 12, BOTTOM = 26, LEFT = 62, RIGHT = 12, HEIGHT = 320;

function nice(max) {
	const size = 10 ** Math.floor(Math.log10(max));
	const step = [1, 2, 2.5, 5, 10].map((n) => n * size / 4).find((n) => n * 4 >= max) ?? size * 2.5;
	return step;
}
const clock = (time, seconds) => new Date(time * 1000).toLocaleString(locale(), seconds > 86400
	? { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" } : { hour: "2-digit", minute: "2-digit" });

/** `points`: { t, rate, honey, pollen }, `step`: seconds between points, a longer gap means that the script was off */
export function chart(points, { seconds, step, end, width }) {
	const start = end - seconds;
	const shown = points.filter((p) => p.t >= start - step);
	const max = Math.max(...shown.map((p) => p.rate), 1);
	const tick = nice(max), top = tick * 4;
	const x = (time) => LEFT + Math.max(0, (time - start) / seconds) * (width - LEFT - RIGHT);
	const y = (rate) => TOP + (1 - rate / top) * (HEIGHT - TOP - BOTTOM);

	const parts = [];
	for (const point of shown) {
		const last = parts.at(-1);
		if (last && point.t - last.at(-1).t <= step * 2.5) last.push(point);
		else parts.push([point]);
	}
	const path = (part) => part.map((p, i) => `${i ? "L" : "M"}${x(p.t).toFixed(1)} ${y(p.rate).toFixed(1)}`).join("");

	const cross = s("line", { class: "cross", y1: TOP, y2: HEIGHT - BOTTOM, visibility: "hidden" });
	const mark = s("circle", { class: "mark", r: 5, visibility: "hidden" });
	const svg = s("svg", { class: "chart", viewBox: `0 0 ${width} ${HEIGHT}`, role: "img", tabindex: 0, "aria-label": `${t("per_hour")}: ${short(shown.at(-1)?.rate ?? 0)}` });

	for (let i = 0; i <= 4; i++) {
		svg.append(s("line", { class: "grid", x1: LEFT, x2: width - RIGHT, y1: y(tick * i), y2: y(tick * i) }),
			s("text", { x: LEFT - 8, y: y(tick * i) + 4, "text-anchor": "end" }, short(tick * i)));
	}
	const count = width < 480 ? 2 : 4;
	for (let i = 0; i <= count; i++) {
		const time = start + seconds * i / count;
		const label = new Date(time * 1000).toLocaleString(locale(), seconds > 86400 ? { day: "numeric", month: "short" } : { hour: "2-digit", minute: "2-digit" });
		svg.append(s("text", { x: x(time), y: HEIGHT - 6, "text-anchor": i === 0 ? "start" : i === count ? "end" : "middle" }, label));
	}
	for (const part of parts) {
		if (part.length === 1) svg.append(s("circle", { class: "mark", cx: x(part[0].t), cy: y(part[0].rate), r: 4 }));
		else svg.append(s("path", { class: "area", d: `${path(part)}L${x(part.at(-1).t)} ${y(0)}L${x(part[0].t)} ${y(0)}Z` }), s("path", { class: "line", d: path(part) }));
	}
	svg.append(cross, mark);

	let index = shown.length - 1;
	const select = (i) => {
		index = Math.max(0, Math.min(shown.length - 1, i));
		const point = shown[index];
		if (!point) return;
		const px = x(point.t), py = y(point.rate);
		for (const [name, value] of [["x1", px], ["x2", px]]) cross.setAttribute(name, value);
		mark.setAttribute("cx", px); mark.setAttribute("cy", py);
		cross.setAttribute("visibility", "visible"); mark.setAttribute("visibility", "visible");
		const box = svg.getBoundingClientRect();
		show_tip(box.left + px / width * box.width, box.top + py, `${short(point.rate)}`, t("per_hour"), clock(point.t, seconds), `${t("honey")}: ${short(point.honey)}`);
	};
	const leave = () => { cross.setAttribute("visibility", "hidden"); mark.setAttribute("visibility", "hidden"); hide_tip(); };
	svg.addEventListener("pointermove", (event) => {
		const box = svg.getBoundingClientRect();
		const at = (event.clientX - box.left) / box.width * width;
		let best = 0;
		shown.forEach((p, i) => { if (Math.abs(x(p.t) - at) < Math.abs(x(shown[best].t) - at)) best = i; });
		select(best);
	});
	svg.addEventListener("pointerleave", leave);
	svg.addEventListener("blur", leave);
	svg.addEventListener("keydown", (event) => {
		if (event.key === "ArrowLeft") select(index - 1);
		else if (event.key === "ArrowRight") select(index + 1);
		else return;
		event.preventDefault();
	});
	return svg;
}

export function chart_table(points, seconds) {
	return h("div", { class: "table-box", tabIndex: 0 }, h("table", null,
		h("thead", null, h("tr", null, h("th", null, t("time")), h("th", null, t("per_hour")), h("th", null, t("honey")))),
		h("tbody", null, points.toReversed().map((p) => h("tr", null, h("td", null, clock(p.t, seconds)), h("td", null, short(p.rate)), h("td", null, short(p.honey)))))));
}

/** Only the shape, for a button */
export function spark(points) {
	if (!points || points.length < 2) return null;
	const most = Math.max(...points.map((p) => p.rate)) || 1, start = points[0].t, long = points.at(-1).t - start || 1;
	const line = points.map((p) => `${((p.t - start) / long * 200).toFixed(1)} ${(58 - p.rate / most * 52).toFixed(1)}`).join("L");
	return s("svg", { class: "spark", viewBox: "0 0 200 60", preserveAspectRatio: "none", "aria-hidden": "true" }, s("path", { d: `M${line}L200 60L0 60Z`, fill: "#00c950", opacity: 0.16 }), s("path", { d: `M${line}`, fill: "none", stroke: "#00c950", "stroke-width": 2, "vector-effect": "non-scaling-stroke" }));
}
