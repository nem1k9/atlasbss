// Signs in like a browser, with the pretend Discord
const cookies = (response) => response.headers.getSetCookie().map((c) => c.split(";")[0]).filter((c) => !c.endsWith("="));

export async function sign_in(url, id) {
	const login = await fetch(`${url}/api/login`, { redirect: "manual" });
	const state = new URL(login.headers.get("location")).searchParams.get("state");
	const back = await fetch(`${url}/api/callback?code=${id}&state=${state}`, { redirect: "manual", headers: { Cookie: cookies(login)[0] } });
	const cookie = cookies(back)[0];
	return { cookie, ...(await (await fetch(`${url}/api/me`, { headers: { Cookie: cookie } })).json()) };
}
