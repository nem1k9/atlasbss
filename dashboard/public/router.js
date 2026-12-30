const listeners = [];
export const on_route = (listener) => listeners.push(listener);
export function go(path, replace) {
	if (path !== location.pathname + location.search) history[replace ? "replaceState" : "pushState"](null, "", path);
	for (const listener of listeners) listener();
}
addEventListener("popstate", () => { for (const listener of listeners) listener(); });
// Links on the page don't load it again
addEventListener("click", (event) => {
	const link = event.target.closest?.("a[href^='/']:not([href^='/api/'])");
	if (!link || event.defaultPrevented || event.button || event.ctrlKey || event.metaKey || event.shiftKey || link.target) return;
	event.preventDefault();
	go(link.getAttribute("href"));
});
