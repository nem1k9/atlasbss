// Atlas dashboard: the script posts to /api/push, the page listens on /api/ws.
// People sign in with Discord. Everything about one person lives in one Durable Object.

import { Dashboard, Share } from "./dashboard.js";
export { Dashboard, Share };

const KEY = /^(\d{5,20})x[0-9a-f]{40}$/;
const SESSION = /^(\d{5,20})\.([0-9a-f]{64})$/;
const SESSION_COOKIE = "__Host-atlas";
const STATE_COOKIE = "__Host-atlas_state";
// The longest that browsers allow, and it starts again with every visit
const SESSION_SECONDS = 400 * 86400;
const SHARE = /^[0-9a-f]{24}$/;
const MAX_BODY = 600_000;
const ICON_SECONDS = 86400;

const json = (data, status = 200) =>
	new Response(JSON.stringify(data), {
		status,
		headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
	});

const open = (env, person) => env.DASHBOARD.get(env.DASHBOARD.idFromName(`discord ${person}`));

const cookie = (name, value, seconds) => `${name}=${value}; Path=/; Max-Age=${seconds}; HttpOnly; Secure; SameSite=Lax`;
const read_cookie = (request, name) => (request.headers.get("Cookie") ?? "").split(";").map((s) => s.trim()).find((s) => s.startsWith(`${name}=`))?.slice(name.length + 1) ?? "";
function redirect(to, ...cookies) {
	const headers = new Headers({ Location: to, "Cache-Control": "no-store" });
	for (const value of cookies) headers.append("Set-Cookie", value);
	return new Response(null, { status: 302, headers });
}
/** Who the browser is signed in as. It still has to be checked by their dashboard */
function read_session(request) {
	const [, person, token] = SESSION.exec(read_cookie(request, SESSION_COOKIE)) ?? [];
	return person ? { person, token } : null;
}

const discord_url = (env) => env.DISCORD_URL ?? "https://discord.com";
const is_set_up = (env) => Boolean(env.DISCORD_ID && env.DISCORD_SECRET);

function login(url, env) {
	if (!is_set_up(env)) return redirect("/?login=setup");
	const state = [...crypto.getRandomValues(new Uint8Array(16))].map((b) => b.toString(16).padStart(2, "0")).join("");
	const query = new URLSearchParams({ client_id: env.DISCORD_ID, response_type: "code", redirect_uri: `${url.origin}/api/callback`, scope: "identify", state });
	return redirect(`${discord_url(env)}/oauth2/authorize?${query}`, cookie(STATE_COOKIE, state, 600));
}

/** Discord sends the browser here with a code, which is worth the name and id of the person */
async function callback(request, url, env) {
	const done = cookie(STATE_COOKIE, "", 0);
	const state = read_cookie(request, STATE_COOKIE), code = url.searchParams.get("code");
	if (url.searchParams.get("error") === "access_denied") return redirect("/", done);
	// Someone else's link could sign you in to their dashboard without this
	if (!is_set_up(env) || !code || !state || state !== url.searchParams.get("state")) return redirect("/?login=failed", done);

	const agent = { "User-Agent": `DiscordBot (${url.origin}, 1.0)` };
	try {
		const answer = await fetch(`${discord_url(env)}/api/v10/oauth2/token`, {
			method: "POST",
			headers: agent,
			body: new URLSearchParams({ client_id: env.DISCORD_ID, client_secret: env.DISCORD_SECRET, grant_type: "authorization_code", code, redirect_uri: `${url.origin}/api/callback` }),
		});
		if (!answer.ok) {
			// "invalid_client" means that the secret is wrong
			console.error("Discord token", answer.status, (await answer.json().catch(() => ({}))).error);
			return redirect("/?login=failed", done);
		}
		const { access_token } = await answer.json();
		const user = await (await fetch(`${discord_url(env)}/api/v10/users/@me`, { headers: { ...agent, Authorization: `Bearer ${access_token}` } })).json();
		if (!/^\d{5,20}$/.test(user.id ?? "")) throw new Error("no user");

		const profile = { id: user.id, name: String(user.global_name || user.username).slice(0, 40), avatar: /^\w{1,60}$/.test(user.avatar ?? "") ? user.avatar : null };
		const token = await open(env, user.id).sign_in(profile);
		return redirect("/", done, cookie(SESSION_COOKIE, `${user.id}.${token}`, SESSION_SECONDS));
	} catch (error) {
		console.error("Discord", error.message);
		return redirect("/?login=failed", done);
	}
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
			const person = KEY.exec(key)?.[1];
			if (!person) return json({ error: "bad key" }, 401);
			if (Number(request.headers.get("Content-Length") ?? 0) > MAX_BODY) return json({ error: "too large" }, 413);

			const text = await request.text();
			if (text.length > MAX_BODY) return json({ error: "too large" }, 413);

			let body;
			try {
				body = JSON.parse(text);
			} catch {
				return json({ error: "bad json" }, 400);
			}
			const result = await open(env, person).push(key, body);
			return json(result.body, result.status);
		}

		if (url.pathname === "/api/login") return login(url, env);
		if (url.pathname === "/api/callback") return callback(request, url, env);

		const session = read_session(request);
		const own_page = request.headers.get("Origin") === url.origin;

		if (url.pathname === "/api/me" || (url.pathname === "/api/key" && request.method === "POST")) {
			const change = url.pathname === "/api/key";
			if (change && !own_page) return json({ error: "wrong page" }, 403);
			const me = session ? await open(env, session.person).me(session.token, change) : null;
			if (!me) return json({ error: "sign in first", setup: is_set_up(env) }, 401);
			const response = json(me);
			response.headers.set("Set-Cookie", cookie(SESSION_COOKIE, `${session.person}.${session.token}`, SESSION_SECONDS));
			return response;
		}

		if (url.pathname === "/api/sign-out" && request.method === "POST") {
			if (!own_page) return json({ error: "wrong page" }, 403);
			if (session) await open(env, session.person).sign_out(session.token, url.searchParams.has("everywhere"));
			const response = json({});
			response.headers.set("Set-Cookie", cookie(SESSION_COOKIE, "", 0));
			return response;
		}

		if (url.pathname === "/api/ws") {
			if (request.headers.get("Upgrade") !== "websocket") return json({ error: "websocket only" }, 426);
			if (!own_page) return json({ error: "wrong page" }, 403);
			if (!session) return json({ error: "sign in first" }, 401);
			const inner = new Request(request);
			inner.headers.set("X-Session", session.token);
			return open(env, session.person).fetch(inner);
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
