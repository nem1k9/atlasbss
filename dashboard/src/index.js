// Atlas dashboard: the script posts to /api/push, the page listens on /api/ws.
// One key is one dashboard, and everything about it lives in one Durable Object.

import { Dashboard, Share } from "./dashboard.js";
export { Dashboard, Share };

const KEY = /^[A-Za-z0-9]{32,64}$/;
const SHARE = /^[0-9a-f]{24}$/;
const MAX_BODY = 600_000;
const ICON_SECONDS = 86400;

const json = (data, status = 200) =>
	new Response(JSON.stringify(data), {
		status,
		headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
	});

async function open(env, key) {
	const bytes = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(key));
	const name = [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, "0")).join("");
	return env.DASHBOARD.get(env.DASHBOARD.idFromName(name));
}

/** Addresses of pictures on Roblox. Their API can't be asked from another website, so it goes through here */
async function icons(request, ctx) {
	const ids = [...new Set((new URL(request.url).searchParams.get("ids") ?? "").split(","))].filter((id) => /^\d{1,20}$/.test(id)).sort();
	if (!ids.length || ids.length > 100) return json({ error: "bad ids" }, 400);

	const cache = caches.default;
	const address = new Request(`${new URL(request.url).origin}/api/icons?ids=${ids.join(",")}`);
	const known = await cache.match(address);
	if (known) return known;

	const answer = await fetch(`https://thumbnails.roblox.com/v1/assets?assetIds=${ids.join(",")}&size=150x150&format=Png&isCircular=false`);
	if (!answer.ok) return json({ error: "roblox doesn't answer" }, 502);
	const { data } = await answer.json();
	const found = {};
	for (const entry of data) {
		if (entry.state === "Completed" && entry.imageUrl?.startsWith("https://tr.rbxcdn.com/")) found[entry.targetId] = entry.imageUrl;
	}
	const response = json(found);
	// Pictures that Roblox is still making are asked for again soon
	response.headers.set("Cache-Control", `public, max-age=${Object.keys(found).length === ids.length ? ICON_SECONDS : 60}`);
	ctx.waitUntil(cache.put(address, response.clone()));
	return response;
}

export default {
	async fetch(request, env, ctx) {
		const url = new URL(request.url);
		if (!url.pathname.startsWith("/api/")) return env.ASSETS.fetch(request);

		const ip = request.headers.get("CF-Connecting-IP") ?? "local";
		if (env.LIMITER && !(await env.LIMITER.limit({ key: ip })).success) return json({ error: "slow down" }, 429);

		if (url.pathname === "/api/push" && request.method === "POST") {
			const key = request.headers.get("X-Dashboard-Key") ?? "";
			if (!KEY.test(key)) return json({ error: "bad key" }, 401);
			if (Number(request.headers.get("Content-Length") ?? 0) > MAX_BODY) return json({ error: "too large" }, 413);

			const text = await request.text();
			if (text.length > MAX_BODY) return json({ error: "too large" }, 413);

			let body;
			try {
				body = JSON.parse(text);
			} catch {
				return json({ error: "bad json" }, 400);
			}
			const result = await (await open(env, key)).push(body);
			return json(result.body, result.status);
		}

		if (url.pathname === "/api/ws") {
			if (request.headers.get("Upgrade") !== "websocket") return json({ error: "websocket only" }, 426);
			// The key is a subprotocol, so that it is never part of an address
			const [protocol, key] = (request.headers.get("Sec-WebSocket-Protocol") ?? "").split(",").map((s) => s.trim());
			if (protocol !== "atlas" || !KEY.test(key ?? "")) return json({ error: "bad key" }, 401);
			return (await open(env, key)).fetch(request);
		}

		if (url.pathname === "/api/icons") return icons(request, ctx);

		if (url.pathname.startsWith("/api/share/")) {
			const id = url.pathname.slice("/api/share/".length);
			const data = SHARE.test(id) ? await env.SHARE.get(env.SHARE.idFromName(id)).read() : null;
			return data ? json(data) : json({ error: "not found" }, 404);
		}

		return json({ error: "not found" }, 404);
	},
};
