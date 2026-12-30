import { DurableObject } from "cloudflare:workers";

const LIVE_SECONDS = 3;
const IDLE_SECONDS = 15;
// The live part changes with every push, so it is only saved this often while someone is watching
const SAVE_SECONDS = 15;

const MAX_ACCOUNTS = 20;
const MAX_VIEWERS = 20;
const MAX_LOGS = 1000;
const MAX_STATE = 400_000;
const HISTORY_DAYS = 14;
const FORGET_DAYS = 30;
const COMMAND_SECONDS = 60;
const DAY = 86400;
const REPORT_HOURS = 26;
const MAX_DETAIL = 6000;
const MAX_SHARES = 20;
const MAX_SESSIONS = 20;

// Seconds that are shown, and seconds per point
const RANGES = { hour: [3600, 60], day: [DAY, 600], week: [7 * DAY, 3600], all: [HISTORY_DAYS * DAY, 7200] };

const now = () => Math.floor(Date.now() / 1000);
const is_object = (v) => typeof v === "object" && v !== null && !Array.isArray(v);
const text = (v, max) => (typeof v === "string" ? v.slice(0, max) : "");
const number = (v) => (typeof v === "number" && Number.isFinite(v) ? v : 0);
const list = (v, max) => (Array.isArray(v) ? v.slice(0, max) : []);

const hex = (bytes) => [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, "0")).join("");
const random = (bytes) => hex(crypto.getRandomValues(new Uint8Array(bytes)));
const hash = async (value) => hex(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value)));

/** Everything of one person: who it is, the key for the script, and the accounts */
export class Dashboard extends DurableObject {
	constructor(ctx, env) {
		super(ctx, env);
		this.sql = ctx.storage.sql;
		this.sql.exec(`
			CREATE TABLE IF NOT EXISTS accounts (
				id TEXT PRIMARY KEY, name TEXT, seen INTEGER, state TEXT, menu TEXT, vals TEXT
			) WITHOUT ROWID;
			CREATE TABLE IF NOT EXISTS samples (
				acc TEXT, t INTEGER, honey REAL, rate REAL, pollen REAL, PRIMARY KEY (acc, t)
			) WITHOUT ROWID;
			CREATE TABLE IF NOT EXISTS logs (
				acc TEXT, id INTEGER, t INTEGER, level TEXT, text TEXT, PRIMARY KEY (acc, id)
			) WITHOUT ROWID;
			CREATE TABLE IF NOT EXISTS commands (
				id INTEGER PRIMARY KEY, acc TEXT, t INTEGER, data TEXT
			);
		`);
		// Added later, older dashboards don't have them
		for (const [table, column] of [["samples", "detail TEXT"], ["accounts", "nick TEXT"]]) {
			const columns = this.sql.exec(`SELECT name FROM pragma_table_info('${table}')`).toArray().map((c) => c.name);
			if (!columns.includes(column.split(" ")[0])) this.sql.exec(`ALTER TABLE ${table} ADD COLUMN ${column}`);
		}
		this.sql.exec("CREATE TABLE IF NOT EXISTS shares (id TEXT PRIMARY KEY, title TEXT, t INTEGER) WITHOUT ROWID");
		this.sql.exec("CREATE TABLE IF NOT EXISTS person (name TEXT PRIMARY KEY, value TEXT) WITHOUT ROWID");
		this.sql.exec("CREATE TABLE IF NOT EXISTS sessions (token TEXT PRIMARY KEY, t INTEGER) WITHOUT ROWID");
		const person = Object.fromEntries(this.sql.exec("SELECT name, value FROM person").toArray().map((row) => [row.name, row.value]));
		this.key = person.key ?? null;
		this.profile = person.profile ? JSON.parse(person.profile) : null;
		ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair("ping", "pong"));

		this.accounts = new Map();
		for (const row of this.sql.exec("SELECT id, name, nick, seen, state, vals, menu IS NOT NULL AS has_menu FROM accounts")) {
			this.accounts.set(row.id, {
				name: row.name,
				nick: row.nick ?? "",
				seen: row.seen,
				state: JSON.parse(row.state),
				values: JSON.parse(row.vals),
				menu: row.has_menu === 1,
				saved: row.seen,
			});
		}
	}

	send(message, only) {
		const data = JSON.stringify(message);
		for (const socket of only ? [only] : this.ctx.getWebSockets()) {
			try {
				socket.send(data);
			} catch {
				// It closed in the meantime
			}
		}
	}

	keep(name, value) {
		this.sql.exec("INSERT OR REPLACE INTO person VALUES (?, ?)", name, value);
	}

	/** The key starts with who it belongs to, so that the script needs nothing else */
	new_key() {
		this.key = `${this.profile.id}x${random(20)}`;
		this.keep("key", this.key);
	}

	/** Discord said who it is. Returns the token for the cookie, only its hash is saved */
	async sign_in(profile) {
		const token = random(32), token_hash = await hash(token);
		this.profile = profile;
		this.keep("profile", JSON.stringify(profile));
		if (!this.key) this.new_key();
		this.sql.exec("INSERT INTO sessions VALUES (?, ?)", token_hash, Date.now());
		this.sql.exec("DELETE FROM sessions WHERE token NOT IN (SELECT token FROM sessions ORDER BY t DESC LIMIT ?)", MAX_SESSIONS);
		return token;
	}

	/** The hash of the token if it is signed in */
	async session(token) {
		const token_hash = await hash(token);
		return this.sql.exec("SELECT 1 FROM sessions WHERE token = ?", token_hash).toArray().length ? token_hash : null;
	}

	async me(token, change_key = false) {
		const session = await this.session(token);
		if (!session) return null;
		if (change_key) this.new_key();
		this.sql.exec("UPDATE sessions SET t = ? WHERE token = ?", Date.now(), session);
		return { ...this.profile, key: this.key };
	}

	async sign_out(token, everywhere) {
		const session = await this.session(token);
		if (!session) return;
		if (everywhere) this.sql.exec("DELETE FROM sessions");
		else this.sql.exec("DELETE FROM sessions WHERE token = ?", session);
		for (const socket of everywhere ? this.ctx.getWebSockets() : this.ctx.getWebSockets(session)) {
			// Closing can take a moment, the page clears itself right away
			this.send({ type: "signed_out" }, socket);
			try {
				socket.close(4001, "signed out");
			} catch {
				// Already closed
			}
		}
	}

	async push(key, body) {
		if (!this.key || key !== this.key) return { status: 401, body: { error: "bad key" } };
		if (!is_object(body) || !/^\d{1,20}$/.test(body.id)) return { status: 400, body: { error: "bad account" } };

		const id = body.id;
		const time = now();
		let account = this.accounts.get(id);
		const is_new = !account;
		if (is_new) {
			if (this.accounts.size >= MAX_ACCOUNTS) return { status: 403, body: { error: "too many accounts" } };
			account = { name: "", nick: "", seen: 0, state: {}, values: {}, menu: false, saved: 0 };
		}

		const patch = is_object(body.state) ? body.state : {};
		const state = { ...account.state, ...patch };
		if (JSON.stringify(state).length > MAX_STATE) return { status: 413, body: { error: "too large" } };
		if (is_new) {
			this.accounts.set(id, account);
			if ((await this.ctx.storage.getAlarm()) === null) await this.ctx.storage.setAlarm(Date.now() + DAY * 1000);
		}

		const name = text(body.name, 40) || id;
		let save = is_new || name !== account.name || Object.keys(patch).some((key) => key !== "live");
		Object.assign(account, { name, state, seen: time });

		// Without control there is no menu to change anything with
		if (body.control !== true) {
			if (account.menu) {
				this.sql.exec("UPDATE accounts SET menu = NULL WHERE id = ?", id);
				save = true;
			}
			account.menu = false;
			account.values = {};
		}

		const viewers = this.ctx.getWebSockets().length;
		if (is_object(body.values) && body.control === true) {
			account.values = is_object(body.menu) ? body.values : { ...account.values, ...body.values };
			save = true;
		}
		if (save || !viewers || time - account.saved >= SAVE_SECONDS) {
			account.saved = time;
			this.sql.exec(
				`INSERT INTO accounts (id, name, seen, state, vals) VALUES (?, ?, ?, ?, ?)
				ON CONFLICT (id) DO UPDATE SET name = excluded.name, seen = excluded.seen, state = excluded.state, vals = excluded.vals`,
				id, name, time, JSON.stringify(state), JSON.stringify(account.values),
			);
		}

		this.send({ type: "state", id, name, seen: time, state: patch, menu: account.menu || is_object(body.menu) });

		if (is_object(body.menu) && body.control === true) {
			account.menu = true;
			this.sql.exec("UPDATE accounts SET menu = ? WHERE id = ?", JSON.stringify(body.menu), id);
			this.send({ type: "menu", id, menu: body.menu, values: account.values });
		} else if (is_object(body.values) && account.menu) {
			this.send({ type: "values", id, values: body.values });
		}

		const logs = [];
		for (const entry of list(body.logs, 200)) {
			if (!is_object(entry)) continue;
			const t = Math.floor(number(entry.t));
			// The same line that is sent again, because the answer got lost, gets the same id
			const log = { id: t * 1000 + (Math.floor(number(entry.n)) % 1000), t, level: text(entry.l, 10), text: text(entry.s, 500) };
			const added = this.sql.exec(
				"INSERT OR IGNORE INTO logs VALUES (?, ?, ?, ?, ?) RETURNING id", id, log.id, log.t, log.level, log.text,
			).toArray();
			if (added.length) logs.push(log);
		}
		if (logs.length) {
			this.sql.exec(
				"DELETE FROM logs WHERE acc = ?1 AND id <= (SELECT id FROM logs WHERE acc = ?1 ORDER BY id DESC LIMIT 1 OFFSET ?2)",
				id, MAX_LOGS,
			);
			this.send({ type: "logs", id, logs });
		}

		for (const entry of list(body.samples, 60)) {
			if (!is_object(entry)) continue;
			const point = { t: Math.floor(number(entry.t)), honey: number(entry.h), rate: Math.max(number(entry.r), 0), pollen: Math.max(number(entry.p), 0) };
			if (Math.abs(point.t - time) > DAY) continue;
			const detail = is_object(entry.d) ? JSON.stringify(entry.d) : null;
			this.sql.exec(
				"INSERT OR IGNORE INTO samples (acc, t, honey, rate, pollen, detail) VALUES (?, ?, ?, ?, ?, ?)",
				id, point.t, point.honey, point.rate, point.pollen, detail && detail.length <= MAX_DETAIL ? detail : null,
			);
			this.send({ type: "sample", id, sample: point });
		}

		for (const reply of list(body.replies, 50)) {
			if (is_object(reply)) {
				this.send({ type: "reply", id, command: text(reply.id, 40), status: text(reply.status, 10), message: text(reply.message, 300) });
			}
		}

		const commands = this.sql.exec("SELECT id, t, data FROM commands WHERE acc = ? ORDER BY id", id).toArray();
		if (commands.length) this.sql.exec("DELETE FROM commands WHERE acc = ?", id);

		return {
			status: 200,
			body: {
				next: viewers ? LIVE_SECONDS : IDLE_SECONDS,
				// The script only sends what changed, a new dashboard needs everything
				full: is_new,
				menu: body.control === true && !account.menu,
				commands: commands.filter((c) => time - c.t < COMMAND_SECONDS).map((c) => JSON.parse(c.data)),
			},
		};
	}

	async fetch(request) {
		const session = await this.session(request.headers.get("X-Session") ?? "");
		if (!session) return new Response("sign in first", { status: 401 });
		if (this.ctx.getWebSockets().length >= MAX_VIEWERS) return new Response("too many viewers", { status: 429 });
		const [client, server] = Object.values(new WebSocketPair());
		this.ctx.acceptWebSocket(server, [session]);

		const accounts = [...this.accounts].map(([id, a]) => ({ id, name: a.name, nick: a.nick, seen: a.seen, state: a.state, menu: a.menu }));
		this.send({ type: "init", now: now(), accounts, shares: this.shares() }, server);
		return new Response(null, { status: 101, webSocket: client });
	}

	shares() {
		return this.sql.exec("SELECT id, title, t FROM shares ORDER BY t").toArray();
	}

	async webSocketMessage(socket, data) {
		if (typeof data !== "string" || data.length > 20_000) return;
		// It was signed out, but the connection isn't closed yet
		if (socket.readyState !== 1) return;
		let message;
		try {
			message = JSON.parse(data);
		} catch {
			return;
		}
		const id = message?.id;
		if (message?.type === "unshare") {
			const share = text(message.share, 40);
			if (!this.sql.exec("DELETE FROM shares WHERE id = ? RETURNING id", share).toArray().length) return;
			await this.env.SHARE.get(this.env.SHARE.idFromName(share)).remove();
			this.send({ type: "shares", shares: this.shares() });
			return;
		}
		const account = this.accounts.get(id);
		if (!account) return;

		if (message.type === "history") {
			const [seconds, step] = RANGES[message.range] ?? RANGES.hour;
			const points = this.sql.exec(
				// Numbers from here are never integers in SQL
				`SELECT t / CAST(?1 AS INTEGER) * CAST(?1 AS INTEGER) AS t, MAX(honey) AS honey, AVG(rate) AS rate, AVG(pollen) AS pollen
				FROM samples WHERE acc = ?2 AND t > ?3 GROUP BY 1 ORDER BY 1`,
				step, id, now() - seconds,
			).toArray();
			this.send({ type: "history", id, range: message.range, step, seconds, points }, socket);
		} else if (message.type === "report") {
			const from = Math.floor(number(message.from));
			const rows = this.sql.exec(
				"SELECT t, honey, rate, detail FROM samples WHERE acc = ?1 AND t > ?2 AND t <= ?3 ORDER BY t", id, from, from + 3600 + 60,
			).toArray();
			const [first] = this.sql.exec("SELECT MIN(t) AS t FROM samples WHERE acc = ? AND detail IS NOT NULL", id).toArray();
			const minutes = rows.map((r) => ({ t: r.t, honey: r.honey, rate: r.rate, detail: r.detail ? JSON.parse(r.detail) : null }));
			this.send({ type: "report", id, from, first: first?.t ?? null, minutes }, socket);
		} else if (message.type === "rename") {
			account.nick = text(message.nick, 40).trim();
			this.sql.exec("UPDATE accounts SET nick = ? WHERE id = ?", account.nick, id);
			this.send({ type: "nick", id, nick: account.nick });
		} else if (message.type === "share") {
			const hive = account.state.hive;
			if (!is_object(hive) || this.shares().length >= MAX_SHARES) return;
			const share = random(12);
			const title = text(message.title, 60).trim() || "Hive";
			await this.env.SHARE.get(this.env.SHARE.idFromName(share)).save({ title, hive });
			this.sql.exec("INSERT INTO shares VALUES (?, ?, ?)", share, title, now());
			this.send({ type: "shares", shares: this.shares(), added: share });
		} else if (message.type === "logs") {
			const logs = this.sql.exec("SELECT id, t, level, text FROM logs WHERE acc = ? ORDER BY id DESC LIMIT ?", id, MAX_LOGS).toArray();
			this.send({ type: "all_logs", id, logs: logs.reverse() }, socket);
		} else if (message.type === "menu") {
			const row = this.sql.exec("SELECT menu FROM accounts WHERE id = ?", id).toArray()[0];
			if (row?.menu) this.send({ type: "menu", id, menu: JSON.parse(row.menu), values: account.values }, socket);
		} else if (message.type === "command") {
			const command = message.command;
			if (!account.menu || !is_object(command) || !["set", "press"].includes(command.type)) return;
			const waiting = this.sql.exec("SELECT COUNT(*) AS n FROM commands").one().n;
			if (waiting >= 100) return;
			const clean = { id: text(command.id, 40), type: command.type, setting: text(command.setting, 100), value: command.value };
			this.sql.exec("INSERT INTO commands (acc, t, data) VALUES (?, ?, ?)", id, now(), JSON.stringify(clean));
		} else if (message.type === "forget") {
			this.forget(id);
		}
	}

	webSocketClose(socket) {
		try {
			socket.close();
		} catch {
			// Already closed
		}
	}

	forget(id) {
		this.accounts.delete(id);
		for (const [table, column] of [["accounts", "id"], ["samples", "acc"], ["logs", "acc"], ["commands", "acc"]]) {
			this.sql.exec(`DELETE FROM ${table} WHERE ${column} = ?`, id);
		}
		this.send({ type: "forgot", id });
	}

	async alarm() {
		const time = now();
		for (const [id, account] of this.accounts) {
			if (time - account.seen > FORGET_DAYS * DAY) this.forget(id);
		}
		this.sql.exec("DELETE FROM samples WHERE t < ?", time - HISTORY_DAYS * DAY);
		this.sql.exec("UPDATE samples SET detail = NULL WHERE t < ? AND detail IS NOT NULL", time - REPORT_HOURS * 3600);
		this.sql.exec("DELETE FROM commands WHERE t < ?", time - COMMAND_SECONDS);
		if (this.accounts.size) await this.ctx.storage.setAlarm(Date.now() + DAY * 1000);
	}
}

/** One hive that anyone with the link can look at, it doesn't change with the account */
export class Share extends DurableObject {
	async save(data) {
		await this.ctx.storage.put("data", { ...data, t: now() });
	}
	async read() {
		return (await this.ctx.storage.get("data")) ?? null;
	}
	async remove() {
		await this.ctx.storage.deleteAll();
	}
}
