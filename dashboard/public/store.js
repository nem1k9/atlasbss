// The connection and everything that came over it

import { t } from "./text.js";

const ONLINE_SECONDS = 50;
const AWAY_SECONDS = 900;

export const accounts = new Map();
/** `user` is undefined until the server said who is signed in, and null if nobody is */
export const store = { user: undefined, setup: true, connected: false, loaded: false, shares: [] };
export const settings = { streamer: localStorage.atlas_streamer === "1" };

let socket = null, attempt = null, retry = 1000, offset = 0;
const listeners = new Set();
/** `listener(names, id, message)`: what changed and for which account */
export const listen = (listener) => { listeners.add(listener); return () => listeners.delete(listener); };
const changed = (names, id, message) => { for (const listener of [...listeners]) listener(names, id, message); };

export const now = () => Date.now() / 1000 + offset;
export const send = (message) => { if (socket?.readyState === 1) socket.send(JSON.stringify(message)); };
export const list = (value) => (Array.isArray(value) ? value : []);
export const entries = (value) => Object.entries(value && typeof value === "object" && !Array.isArray(value) ? value : {});

export const is_online = (account) => !!account && store.connected && now() - account.seen < ONLINE_SECONDS;
export const status_of = (account) => (is_online(account) ? "on" : now() - account.seen < AWAY_SECONDS ? "away" : "off");
export const name_of = (account) => account.nick || (settings.streamer ? `${t("account")} ${[...accounts.keys()].indexOf(account.id) + 1}` : account.name);
export const sorted_accounts = () => [...accounts.values()].toSorted((a, b) => name_of(a).localeCompare(name_of(b)));

async function connect() {
	const mine_now = attempt = {};
	const again = () => {
		if (attempt !== mine_now) return;
		store.connected = false;
		changed(["status"]);
		setTimeout(() => { if (attempt === mine_now) connect(); }, retry);
		retry = Math.min(retry * 2, 30_000);
	};
	try {
		const answer = await fetch("/api/me"), data = await answer.json();
		if (attempt !== mine_now) return;
		if (answer.status === 401) { store.setup = data.setup; return nobody(); }
		if (!answer.ok) return again();
		const is_new = store.user?.id !== data.id;
		store.user = data;
		changed(is_new ? ["user"] : ["key"]);
	} catch { return again(); }

	const mine = socket = new WebSocket(`${location.protocol === "https:" ? "wss" : "ws"}://${location.host}/api/ws`);
	let alive = Date.now();
	const ping = setInterval(() => {
		if (Date.now() - alive > 45_000) mine.close();
		else if (mine.readyState === 1) mine.send("ping");
	}, 15_000);
	mine.onmessage = (event) => {
		alive = Date.now();
		if (event.data !== "pong" && socket === mine) receive(JSON.parse(event.data));
	};
	mine.onclose = () => { clearInterval(ping); again(); };
}

const fresh = (id) => ({ id, name: "", nick: "", seen: 0, state: {}, points: {}, reports: {}, logs: null, values: {}, menu: null, has_menu: false });

function receive(message) {
	const account = accounts.get(message.id);
	if (message.type === "signed_out") {
		nobody();
	} else if (message.type === "init") {
		store.connected = store.loaded = true; retry = 1000; offset = message.now - Date.now() / 1000;
		store.shares = message.shares;
		for (const id of [...accounts.keys()]) if (!message.accounts.some((a) => a.id === id)) accounts.delete(id);
		for (const { id, menu, ...data } of message.accounts) accounts.set(id, { ...fresh(id), ...accounts.get(id), ...data, has_menu: menu, menu: null });
		changed(["init"]);
	} else if (message.type === "shares") {
		store.shares = message.shares;
		changed(["shares"], null, message);
	} else if (message.type === "state") {
		const is_new = !account, target = account ?? fresh(message.id);
		offset = message.seen - Date.now() / 1000;
		const menu_changed = target.has_menu !== message.menu;
		Object.assign(target, { name: message.name, seen: message.seen, has_menu: message.menu });
		Object.assign(target.state, message.state);
		if (!message.menu) target.menu = null;
		accounts.set(message.id, target);
		changed(is_new ? ["init"] : ["status", ...Object.keys(message.state), ...(menu_changed ? ["menu"] : [])], message.id);
	} else if (!account) {
		return;
	} else if (message.type === "sample") {
		account.points.hour?.points.push(message.sample);
		changed(["points"], message.id, message);
	} else if (message.type === "history") {
		account.points[message.range] = message;
		changed(["points"], message.id);
	} else if (message.type === "report") {
		account.reports[message.from] = message;
		changed(["report"], message.id);
	} else if (message.type === "all_logs") {
		account.logs = message.logs;
		changed(["logs"], message.id);
	} else if (message.type === "logs") {
		if (account.logs) account.logs = account.logs.concat(message.logs).slice(-1000);
		changed(["logs"], message.id);
	} else if (message.type === "nick") {
		account.nick = message.nick;
		changed(["name", "status"], message.id);
	} else if (message.type === "menu") {
		Object.assign(account, { menu: message.menu, values: message.values, has_menu: true });
		changed(["menu"], message.id);
	} else if (message.type === "values") {
		Object.assign(account.values, message.values);
		changed(["values"], message.id, message);
	} else if (message.type === "reply") {
		changed(["reply"], message.id, message);
	} else if (message.type === "forgot") {
		accounts.delete(message.id);
		changed(["init"]);
	}
}

function stop() {
	const old = socket;
	socket = attempt = null; old?.close();
}
function nobody() {
	stop();
	accounts.clear();
	Object.assign(store, { user: null, connected: false, loaded: false, shares: [] });
	changed(["user"]);
}
/** Asks for everything again */
export function reload() { stop(); connect(); }
export async function new_key() {
	const answer = await fetch("/api/key", { method: "POST" });
	if (!answer.ok) return false;
	store.user = await answer.json();
	changed(["key"]);
	return true;
}
export async function sign_out(everywhere) {
	try { await fetch(`/api/sign-out${everywhere ? "?everywhere" : ""}`, { method: "POST" }); } catch { return false; }
	nobody();
	return true;
}
