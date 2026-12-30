// Atlas dashboard: the script posts to /api/push, the page listens on /api/ws.
// One key is one dashboard, and everything about it lives in one Durable Object.

import { Dashboard } from "./dashboard.js";
export { Dashboard };

const KEY = /^[A-Za-z0-9]{32,64}$/;
const MAX_BODY = 600_000;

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

export default {
	async fetch(request, env) {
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

		return json({ error: "not found" }, 404);
	},
};
