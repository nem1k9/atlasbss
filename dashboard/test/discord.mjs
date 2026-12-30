// node test/discord.mjs: a pretend Discord for local tests, everyone is let in.
// .dev.vars needs DISCORD_URL=http://127.0.0.1:8788, DISCORD_ID=1 and DISCORD_SECRET=test
import { createServer } from "node:http";

createServer(async (request, response) => {
	const url = new URL(request.url, "http://127.0.0.1:8788");
	const answer = (status, data) => { response.writeHead(status, { "Content-Type": "application/json" }); response.end(JSON.stringify(data)); };
	if (url.pathname === "/oauth2/authorize") {
		const back = new URL(url.searchParams.get("redirect_uri"));
		back.search = new URLSearchParams({ code: "80351110224678912", state: url.searchParams.get("state") });
		response.writeHead(302, { Location: back.href }); response.end();
	} else if (url.pathname === "/api/v10/oauth2/token") {
		let body = ""; for await (const part of request) body += part;
		const form = new URLSearchParams(body);
		if (form.get("client_secret") !== "test" || form.get("grant_type") !== "authorization_code" || !/^\d+$/.test(form.get("code"))) return answer(400, { error: "invalid_grant" });
		answer(200, { access_token: form.get("code") });
	} else if (url.pathname === "/api/v10/users/@me") {
		const id = request.headers.authorization?.replace("Bearer ", "");
		answer(200, { id, username: "tester", global_name: `Tester <b>${id.slice(0, 3)}</b>`, avatar: null });
	} else answer(404, {});
}).listen(8788, "127.0.0.1");
