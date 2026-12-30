// Every text of the page, and names that the script sends in English

const RU = {
	overview: "Обзор", hive: "Улей", quests: "Квесты", items: "Предметы", logs: "Логи", control: "Управление",
	online: "онлайн", offline: "офлайн", seen: "Был в сети {0} назад", language: "English", exit: "Выйти",
	entry: "Дашборд Atlas", entry_1: "Открой в Atlas вкладку Webhook", entry_2: "Включи Website Dashboard", entry_3: "Нажми Copy Link и открой ссылку здесь",
	entry_key: "Или вставь ключ", open: "Открыть", bad_key: "Ключ состоит из 32–64 букв и цифр. Скопируй его в Atlas ещё раз.",
	waiting: "Жду данные от Atlas", waiting_text: "Ссылка работает, но скрипт ещё ничего не прислал. Включи в нём Website Dashboard с этим же ключом.",
	reconnecting: "Нет связи с сервером, подключаюсь снова", farming: "Фармит: {0}", paused: "Автофарм выключен", away: "Atlas сейчас не запущен",
	honey: "Мёд", per_hour: "Мёд в час", last_hour: "За последний час", session: "За сессию", uptime: "Работает", server: "Сервер работает", bag: "Рюкзак", balloon: "Шар в улье",
	chart: "Мёд в час", hour: "Час", day: "День", week: "Неделя", all: "14 дней", as_table: "Показать таблицей", as_chart: "Показать графиком", time: "Время",
	no_chart: "Первая точка появится через минуту работы скрипта.", average: "В среднем {0}/ч, лучшее {1}/ч",
	planters: "Плантеры", no_planters: "Сейчас ничего не посажено.", grown: "вырос", nectars: "Нектары", no_nectars: "Нектаров нет.",
	buffs: "Бусты", no_buffs: "Активных бустов нет.", bosses: "Боссы", ready: "готов", doing_time: "На что уходит время", toys: "Перезарядка тойсов", no_toys: "Все тойсы готовы.",
	recent: "Последние записи", more: "Показать все", bees: "Пчёлы", level: "уровень {0}", average_level: "Средний уровень", gifted: "Gifted", slots: "Слоты",
	by_kind: "По видам", mutation: "мутация: {0}", beequips: "бипы: {0}", free: "Пустой слот", no_hive: "Улей ещё не пришёл.",
	no_quests: "Незаконченных заданий нет.", Doing: "делает", Disabled: "выключено", Manual: "только вручную",
	search: "Найти", no_items: "Предметы ещё не пришли.", nothing: "Ничего не найдено.", gained: "Изменилось за сессию", owned: "Всё, что есть", stickers: "Стикеры", drives: "Драйвы",
	all_levels: "Все", problems: "Только проблемы", no_logs: "Записей пока нет.", 
	no_control: "Управление выключено", no_control_text: "Чтобы менять настройки отсюда, включи в Atlas переключатель Allow Control: вкладка Webhook, папка Website Dashboard.",
	need_online: "Atlas офлайн, изменить настройки сейчас нельзя.", timeout: "Atlas не ответил. Попробуй ещё раз.", done: "Готово: {0}", sure: "Нажми ещё раз для подтверждения",
	find_setting: "Найти настройку", pollen: "Пыльца", field: "Поле", health: "Здоровье", speed: "Скорость", players: "Игроков", clock: "Время в игре", night: "ночь", daytime: "день", forget: "Убрать аккаунт", d: "д", h: "ч", m: "мин", s: "с",
};
const EN = {
	overview: "Overview", hive: "Hive", quests: "Quests", items: "Items", logs: "Logs", control: "Control",
	online: "online", offline: "offline", seen: "Last seen {0} ago", language: "Русский", exit: "Sign out",
	entry: "Atlas dashboard", entry_1: "Open the Webhook tab in Atlas", entry_2: "Turn on Website Dashboard", entry_3: "Press Copy Link and open the link here",
	entry_key: "Or paste the key", open: "Open", bad_key: "The key is 32 to 64 letters and digits. Copy it from Atlas again.",
	waiting: "Waiting for Atlas", waiting_text: "The link works, but the script didn't send anything yet. Turn on Website Dashboard there with this key.",
	reconnecting: "No connection to the server, trying again", farming: "Farming {0}", paused: "Autofarm is off", away: "Atlas isn't running",
	honey: "Honey", per_hour: "Honey per hour", last_hour: "Last hour", session: "This session", uptime: "Running for", server: "Server is up", bag: "Backpack", balloon: "Hive balloon",
	chart: "Honey per hour", hour: "Hour", day: "Day", week: "Week", all: "14 days", as_table: "Show as table", as_chart: "Show as chart", time: "Time",
	no_chart: "The first point comes after the script ran for a minute.", average: "{0}/h on average, best {1}/h",
	planters: "Planters", no_planters: "Nothing is planted.", grown: "grown", nectars: "Nectars", no_nectars: "No nectar.",
	buffs: "Boosts", no_buffs: "No active boosts.", bosses: "Bosses", ready: "ready", doing_time: "Where the time goes", toys: "Toy cooldowns", no_toys: "Every toy is ready.",
	recent: "Latest log lines", more: "Show all", bees: "Bees", level: "level {0}", average_level: "Average level", gifted: "Gifted", slots: "Slots",
	by_kind: "By type", mutation: "mutation: {0}", beequips: "beequips: {0}", free: "Empty slot", no_hive: "The hive didn't arrive yet.",
	no_quests: "No unfinished quest tasks.", Doing: "doing", Disabled: "turned off", Manual: "by hand only",
	search: "Search", no_items: "The items didn't arrive yet.", nothing: "Nothing found.", gained: "Changed this session", owned: "Everything you own", stickers: "Stickers", drives: "Drives",
	all_levels: "All", problems: "Problems only", no_logs: "No log lines yet.",
	no_control: "Control is off", no_control_text: "To change settings from here, turn on Allow Control in Atlas: Webhook tab, Website Dashboard folder.",
	need_online: "Atlas is offline, settings can't be changed now.", timeout: "Atlas didn't answer. Try again.", done: "Done: {0}", sure: "Press again to confirm",
	find_setting: "Find a setting", pollen: "Pollen", field: "Field", health: "Health", speed: "Speed", players: "Players", clock: "Game time", night: "night", daytime: "day", forget: "Remove account", d: "d", h: "h", m: "min", s: "s",
};

const TASKS = {
	set_field: ["Фарм поля", "Farming the field"], menus: ["Меню", "Menus"], interrupt: ["Прочее", "Other"], ant: ["Муравьи", "Ant challenge"],
	bosses: ["Боссы", "Bosses"], claim_quests: ["Сдача квестов", "Claiming quests"], follow: ["Следование", "Following"], gummy_siege: ["Gummy Siege", "Gummy Siege"],
	huntvicious: ["Vicious Bee", "Vicious Bee"], mobs: ["Мобы", "Mobs"], mondo: ["Mondo Chick", "Mondo Chick"], planters: ["Плантеры", "Planters"],
	quest_actions: ["Действия для квестов", "Quest actions"], rbc: ["Robo Bear Challenge", "Robo Bear Challenge"], roboparty: ["Robo Party", "Robo Party"],
	runes: ["Руны", "Runes"], snail: ["Stump Snail", "Stump Snail"], snowbear: ["Snowbear", "Snowbear"], sprouts: ["Спрауты", "Sprouts"], toys: ["Тойсы", "Toys"],
	windy: ["Windy Bee", "Windy Bee"], puffshrooms: ["Паффшрумы", "Puffshrooms"], fireflies: ["Светлячки", "Fireflies"], progression: ["Прогрессия", "Progression"],
	stickbug: ["Stick Bug", "Stick Bug"], wreath: ["Honey Wreath", "Honey Wreath"], wall_stickers: ["Стикеры", "Stickers"], amulets: ["Амулеты", "Amulets"],
	items: ["Предметы", "Items"], boostfirst: ["Бустеры", "Boosters"], convert: ["Конвертация", "Converting"], idle: ["Ожидание", "Idle"],
};

export let language = localStorage.atlas_language ?? (navigator.language.startsWith("ru") || navigator.language.startsWith("uk") ? "ru" : "en");
export function switch_language() {
	language = language === "ru" ? "en" : "ru";
	localStorage.atlas_language = language;
}
export const t = (key, ...values) => ((language === "ru" ? RU : EN)[key] ?? key).replace(/\{(\d)\}/g, (_, i) => values[i]);
export const task_name = (name) => TASKS[name]?.[language === "ru" ? 0 : 1] ?? name.replaceAll("_", " ");
export const missing = () => Object.keys(RU).filter((k) => !(k in EN)).concat(Object.keys(EN).filter((k) => !(k in RU)));

const SUFFIX = ["", "k", "M", "B", "T", "Qd", "Qn", "Sx", "Sp"];
export function short(value) {
	if (typeof value !== "number" || !Number.isFinite(value)) return "?";
	let size = Math.abs(value), i = 0;
	while (size >= 1000 && i < SUFFIX.length - 1) { size /= 1000; i++; }
	const digits = i === 0 || size >= 100 ? 0 : size >= 10 ? 1 : 2;
	const factor = 10 ** digits;
	return `${value < 0 ? "-" : ""}${Math.floor(size * factor + 1e-6) / factor}${SUFFIX[i]}`;
}
export function duration(seconds) {
	seconds = Math.max(0, Math.floor(seconds));
	const d = Math.floor(seconds / 86400), h = Math.floor(seconds / 3600) % 24, m = Math.floor(seconds / 60) % 60;
	if (d) return `${d} ${t("d")} ${h} ${t("h")}`;
	if (h) return `${h} ${t("h")} ${m} ${t("m")}`;
	if (m) return `${m} ${t("m")}${m < 10 ? ` ${seconds % 60} ${t("s")}` : ""}`;
	return `${seconds} ${t("s")}`;
}
