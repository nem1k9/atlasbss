// The connection and everything that came over it

import { t } from "./text.js";

const KEY = /^[A-Za-z0-9]{32,64}$/;
const ONLINE_SECONDS = 50;
const AWAY_SECONDS = 900;

export const accounts = new Map();
export const store = { key: null, connected: false, loaded: false, shares: [], locked: false, password: false };
export const settings = { streamer: localStorage.atlas_streamer === "1" };

let socket = null, retry = 1000, offset = 0;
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

function connect() {
	const mine = new WebSocket(`${location.protocol === "https:" ? "wss" : "ws"}://${location.host}/api/ws`, ["atlas", store.key, ...(localStorage.atlas_token ? [localStorage.atlas_token] : [])]);
	socket = mine;
	let alive = Date.now();
	const ping = setInterval(() => {
		if (Date.now() - alive > 45_000) mine.close();
		else if (mine.readyState === 1) mine.send("ping");
	}, 15_000);
	mine.onmessage = (event) => {
		alive = Date.now();
		if (event.data !== "pong" && socket === mine) receive(JSON.parse(event.data));
	};
	mine.onclose = () => {
		clearInterval(ping);
		if (socket !== mine) return;
		store.connected = false;
		changed(["status"]);
		setTimeout(() => { if (socket === mine) connect(); }, retry);
		retry = Math.min(retry * 2, 30_000);
	};
}

const fresh = (id) => ({ id, name: "", nick: "", seen: 0, state: {}, points: {}, reports: {}, logs: null, values: {}, menu: null, has_menu: false });

function receive(message) {
	const account = accounts.get(message.id);
	if (message.type === "locked") {
		// Nothing of before stays on the screen
		accounts.clear();
		Object.assign(store, { locked: true, connected: false, loaded: false, shares: [] });
		retry = 1000;
		changed(["locked"]);
		if (message.again) reload();
	} else if (message.type === "denied") {
		changed(["denied"], null, message);
	} else if (message.type === "token") {
		if (message.token) localStorage.atlas_token = message.token; else delete localStorage.atlas_token;
		if (store.locked) reload();
		else { store.password = message.password; changed(["access"]); }
	} else if (message.type === "init") {
		store.locked = false; store.password = message.password;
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

/** What the server gets instead of the password. Slow on purpose, so that guessing takes long */
async function proof_of(password) {
	const text = new TextEncoder(), key = await crypto.subtle.importKey("raw", text.encode(password), "PBKDF2", false, ["deriveBits"]);
	const bits = await crypto.subtle.deriveBits({ name: "PBKDF2", hash: "SHA-256", salt: text.encode(`atlas ${store.key}`), iterations: 300_000 }, key, 256);
	return [...new Uint8Array(bits)].map((b) => b.toString(16).padStart(2, "0")).join("");
}
export const unlock = async (password) => send({ type: "unlock", proof: await proof_of(password) });
export const set_password = async (password) => send({ type: "password", proof: password === null ? null : await proof_of(password) });

/** Asks for everything again */
export function reload() {
	const old = socket;
	socket = null; old?.close();
	if (store.key) connect();
}
function forget() {
	const old = socket;
	socket = null; old?.close();
	accounts.clear();
	Object.assign(store, { key: null, connected: false, loaded: false, shares: [], locked: false, password: false });
}
export function sign_in(value) {
	const key = String(value ?? "").trim().replace(/^.*#/, "");
	if (!KEY.test(key)) return false;
	forget();
	if (localStorage.atlas_key !== key) delete localStorage.atlas_token;
	store.key = localStorage.atlas_key = key;
	connect();
	return true;
}
export function sign_out() {
	delete localStorage.atlas_key;
	delete localStorage.atlas_token;
	forget();
}
