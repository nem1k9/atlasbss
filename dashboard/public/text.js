// Every text of the page, and names that the script sends in English

const TEXTS = {
	// frame
	dashboard: ["Главная", "Dashboard"], compare: ["Сравнение ульев", "Hive Comparison"], calculators: ["Калькуляторы", "Calculators"], settings: ["Настройки", "Settings"],
	recipe: ["Рецепты", "Recipe Calculator"], bond: ["Уровни пчёл", "Bond Calculator"], route: ["Авто-прогрессия", "Auto Progression"], ticket: ["Тикеты", "Ticket Shop"],
	menu: ["Меню", "Menu"], close: ["Закрыть", "Close"], back: ["К аккаунтам", "Back to accounts"], cancel: ["Отмена", "Cancel"], save: ["Сохранить", "Save"],
	connected: ["Обновляется само", "Updates by itself"], reconnecting: ["Нет связи с сервером, подключаюсь снова", "No connection to the server, trying again"],
	// sign in
	welcome: ["Добро пожаловать в", "Welcome to"], welcome_text: ["Открой ссылку из Atlas или вставь ключ, чтобы увидеть свои аккаунты.", "Open the link from Atlas or paste the key to see your accounts."],
	entry_1: ["Открой в Atlas вкладку Webhook", "Open the Webhook tab in Atlas"], entry_2: ["Включи Website Dashboard", "Turn on Website Dashboard"], entry_3: ["Нажми Copy Link и открой ссылку здесь", "Press Copy Link and open the link here"],
	entry_key: ["Ключ или ссылка", "Key or link"], open: ["Открыть", "Open"], bad_key: ["Ключ состоит из 32–64 букв и цифр. Скопируй его в Atlas ещё раз.", "The key is 32 to 64 letters and digits. Copy it from Atlas again."],
	waiting: ["Жду данные от Atlas", "Waiting for Atlas"], waiting_text: ["Ссылка работает, но скрипт ещё ничего не прислал. Включи в нём Website Dashboard с этим же ключом.", "The link works, but the script didn't send anything yet. Turn on Website Dashboard there with this key."],
	// accounts
	accounts: ["Аккаунты", "Accounts"], refresh: ["Обновить", "Refresh"], select: ["Выбрать", "Select"], done_select: ["Готово", "Done"], cards: ["Карточки", "Cards"], rows: ["Список", "List"],
	online: ["Онлайн", "Online"], ago: ["{0} назад", "{0} ago"], honey: ["Мёд", "Honey"], hive: ["Улей", "Hive"], graph: ["График", "Graph"], rename: ["Переименовать", "Rename"],
	nick: ["Имя на сайте", "Name on this website"], nick_text: ["Пустое поле вернёт имя из Roblox.", "Leave it empty for the name from Roblox."],
	remove: ["Удалить", "Delete"], remove_account: ["Удалить аккаунт", "Delete Account"], remove_text: ["Графики и логи удалятся насовсем. Если Atlas ещё работает с этой ссылкой, аккаунт появится снова.", "The graphs and logs are deleted for good. The account comes back if Atlas still runs with this link."],
	remove_many: ["Удалить: {0}", "Delete: {0}"], shared: ["Общие ульи", "Shared Hives"], copy_link: ["Скопировать ссылку", "Copy link"], copied: ["Ссылка скопирована", "Copied the link"],
	unshare_text: ["Ссылка на этот улей перестанет работать.", "The link of this hive stops working."], ready: ["Готово", "Ready"],
	// account
	current_honey: ["Мёд сейчас", "Current Honey"], per_hour: ["Мёд в час", "Honey Per Hour"], per_hour_short: ["В час", "Per hour"], uptime: ["Работает", "Uptime"], stickers: ["Стикеры", "Stickers"], beequips: ["Бипы", "Beequips"], control: ["Управление", "Control"],
	control_on: ["Настройки Atlas", "Atlas settings"], control_off: ["Выключено", "Turned off"], book: ["Книга", "Book"], inbox: ["Входящие", "Inbox"], case: ["Кейс", "Case"], storage: ["Хранилище", "Storage"],
	doing: ["Сейчас", "Now"], farming: ["Фармит: {0}", "Farming {0}"], paused: ["Автофарм выключен", "Autofarm is off"], away: ["Atlas не запущен", "Atlas isn't running"], bag: ["Рюкзак", "Backpack"], session: ["За сессию", "This session"], last_hour: ["За час", "Last hour"], balloon: ["Шар в улье", "Hive balloon"], night: ["Ночь", "Night"], daytime: ["День", "Day"], players: ["Игроков", "Players"],
	logs: ["Логи", "Logs"], timestamp: ["Время", "Timestamp"], message: ["Сообщение", "Message"], show_all: ["Показать все", "Show all"], show_less: ["Свернуть", "Show less"], all_levels: ["Все", "All"], problems: ["Проблемы", "Problems"], no_logs: ["Записей пока нет.", "No log lines yet."],
	amulets: ["Амулеты", "Amulets"], blender: ["Блендер", "Blender"], dapper: ["Магазин Dapper Bear", "Dapper Bear Shop"], locked: ["Нужны квесты", "Needs quests"], sold: ["Куплено", "Bought"],
	quests: ["Активные квесты", "Active Quests"], hide_done: ["Скрыть выполненные", "Hide completed tasks"], collapse_all: ["Свернуть все", "Collapse all"], expand_all: ["Развернуть все", "Expand all"], hide_completed: ["Скрыть выполненные", "Hide completed"], show_completed: ["Показать выполненные", "Show completed"], no_quests: ["Активных квестов нет.", "No active quests."],
	Doing: ["Atlas делает", "Atlas does this"], Disabled: ["Выключено", "Turned off"], Manual: ["Только вручную", "By hand only"],
	nectars: ["Нектары", "Nectar Timers"], planters: ["Плантеры", "Planters"], no_planters: ["Сейчас ничего не посажено.", "Nothing is planted."], buffs: ["Бусты", "Boosts"], no_buffs: ["Активных бустов нет.", "No active boosts."],
	bosses: ["Боссы", "Bosses"], toys: ["Перезарядка тойсов", "Toy Cooldowns"], no_toys: ["Все тойсы готовы.", "Every toy is ready."], time_spent: ["На что уходит время", "Where The Time Goes"],
	inventory: ["Инвентарь", "Inventory"], full_inventory: ["Полный инвентарь", "Full Inventory"], view_inventory: ["Весь инвентарь", "View Full Inventory"], changes: ["Изменения за сессию", "Recent changes"], no_changes: ["За эту сессию ничего не изменилось.", "Nothing changed this session."], one_account: ["Один аккаунт", "One account"], all_accounts: ["Все аккаунты", "All accounts"],
	search_in: ["Найти: {0}", "Search {0}"], nothing: ["Ничего не найдено.", "Nothing found."], not_yet: ["Данные ещё не пришли.", "This didn't arrive yet."],
	// dialogs
	share: ["Поделиться", "Share"], share_title: ["Название", "Title"], share_text: ["Улей увидит любой, у кого есть ссылка. Мёд, логи и имя аккаунта в неё не попадают.", "Anyone with the link can see this hive. The honey, the logs and the account name aren't in it."], share_make: ["Создать ссылку", "Create link"],
	composition: ["Состав улья", "Hive Composition"], bees: ["Пчёлы", "Bees"], average_level: ["Средний уровень", "Average level"], gifted: ["Gifted", "Gifted"], mutated: ["С мутацией", "Mutated"], level: ["уровень {0}", "level {0}"], mutation: ["Мутация: {0}", "Mutation: {0}"], wears: ["Бипы: {0}", "Beequips: {0}"], no_hive: ["Улей ещё не пришёл.", "The hive didn't arrive yet."],
	last_60: ["Последние 60 минут", "Last 60 minutes"], report: ["Отчёт за час", "Hourly report"], history: ["История", "History"], earlier: ["Час раньше", "One hour earlier"], later: ["Час позже", "One hour later"], download: ["Скачать", "Download"], copy: ["Копировать", "Copy"], copied_picture: ["Картинка скопирована", "Copied the picture"],
	hour: ["Час", "Hour"], day: ["День", "Day"], week: ["Неделя", "Week"], all: ["14 дней", "14 days"], as_table: ["Таблицей", "As table"], as_chart: ["Графиком", "As chart"], time: ["Время", "Time"], no_chart: ["Первая точка появится через минуту работы скрипта.", "The first point comes after the script ran for a minute."], average: ["В среднем {0}/ч, лучшее {1}/ч", "{0}/h on average, best {1}/h"],
	no_report: ["За этот час подробностей нет. Они копятся, пока Atlas работает, и хранятся сутки.", "No details for this hour. They are collected while Atlas runs and kept for a day."],
	sort: ["Порядок", "Sort"], by_name: ["По имени", "Name"], by_count: ["По числу", "Count"], index: ["Все виды", "Index"], check_alts: ["Искать везде", "Check Alts"], owned_by: ["Есть у: {0}", "Owned by {0}"],
	wishlist: ["Список желаний", "Wishlist"], add: ["Добавить", "Add"], no_items: ["Пусто", "No items"], wish_text: ["Нужный бип подсветится здесь и в магазине Dapper Bear.", "A beequip from the list lights up here and in Dapper Bear's shop."], stars_from: ["Звёзд от", "Stars from"], beequip: ["Бип", "Beequip"], worn_by: ["Надет: {0}", "Worn by {0}"], waxes: ["Восков: {0}", "Waxes: {0}"],
	// control
	no_control: ["Управление выключено", "Control is off"], no_control_text: ["Чтобы менять настройки отсюда, включи в Atlas переключатель Allow Control: вкладка Webhook, папка Website Dashboard.", "To change settings from here, turn on Allow Control in Atlas: Webhook tab, Website Dashboard folder."],
	need_online: ["Atlas офлайн, изменить настройки сейчас нельзя.", "Atlas is offline, settings can't be changed now."], timeout: ["Atlas не ответил. Попробуй ещё раз.", "Atlas didn't answer. Try again."], done: ["Готово: {0}", "Done: {0}"], sure: ["Нажми ещё раз для подтверждения", "Press again to confirm"], find_setting: ["Найти настройку", "Find a setting"],
	// comparison
	choose_hive: ["Выбрать улей", "Choose hive"], choose_n: ["Выбор улья {0}", "Choose hive {0}"], tab_compare: ["Сравнить", "Compare"], library: ["Библиотека", "Library"], saved: ["Сохранённые", "Saved"], tab_shared: ["Общие", "Shared"], save_hive: ["Сохранить в библиотеку", "Save to library"], saved_done: ["Улей сохранён в этом браузере", "Saved the hive in this browser"], library_empty: ["Здесь будут ульи, которые ты сохранишь при сравнении.", "Hives that you save while comparing show up here."], shared_empty: ["Общих ульев пока нет.", "No shared hives yet."], difference: ["Разница", "Difference"], same: ["Состав одинаковый.", "The same bees."], share_link: ["Ссылка на общий улей", "Link of a shared hive"], no_share: ["Такого улья нет. Возможно, ссылку удалили.", "This hive doesn't exist. The link may have been deleted."], clear: ["Убрать", "Clear"], from_day: ["Сохранён {0}", "Saved {0}"],
	// calculators
	account: ["Аккаунт", "Account"], choose_account: ["Без аккаунта", "Manual entry"], recipe_name: ["Рецепт", "Recipe"], amount: ["Сколько", "Amount"], need: ["Нужно", "Needed"], have: ["Есть", "Owned"], missing: ["Не хватает", "Missing"], enough: ["Хватает", "Enough"], bees_of: ["{0} из {1} пчёл", "{0} of {1} bees"], kinds_n: ["{0} видов", "{0} kinds"], is_on: ["включён", "on"], is_off: ["выключен", "off"], password: ["Пароль", "Password"], password_set: ["Поставить пароль", "Set a password"], password_change: ["Новый пароль", "New password"], change: ["Сменить", "Change"], password_remove: ["Убрать пароль?", "Remove the password?"],
	password_on: ["Стоит. На новом устройстве нужны ссылка и пароль.", "It is on. A new device needs the link and the password."], password_off: ["Не стоит. Любой, у кого есть ссылка, видит всё.", "It is off. Anyone with the link sees everything."],
	password_new_text: ["Не меньше 6 символов. Это устройство останется открытым, на всех остальных попросит пароль.", "At least 6 characters. This device stays signed in, all others have to enter it."], password_remove_text: ["Дашборд снова увидит любой, у кого есть ссылка.", "Anyone with the link will see the dashboard again."],
	password_done: ["Пароль сохранён", "The password is saved"], password_wrong: ["Пароль не подходит", "Wrong password"], password_wait: ["Слишком много попыток. Подожди {0} мин.", "Too many tries. Wait {0} min."],
	locked_text: ["Дашборд закрыт паролем.", "This dashboard has a password."], locked_help: ["Забыл пароль? Нажми New Key в Atlas и открой новую ссылку. Старые графики и логи удалятся.", "Forgot it? Press New Key in Atlas and open the new link. The old graphs and logs get deleted."],
	crafted: ["Скрафтится", "Gets crafted"], can_make: ["Хватит материалов на", "Materials are enough for"], craft_time: ["Время в блендере", "Time in the blender"], from_scratch: ["Крафтить недостающее", "Craft what is missing"], 
	load_hive: ["Улей из аккаунта", "Load hive from"], bonus: ["Бонус к бонду, %", "Bond bonus (%)"], bees_n: ["Сколько пчёл", "Number of bees"], current_level: ["Текущий уровень", "Current level"], level_up: ["Уровень", "Level up"], treats: ["Нужно Treats", "Treats needed"], honey_cost: ["Цена в мёде", "Honey cost"], total: ["Всего", "Cumulative honey"], bond_note: ["Для улья из аккаунта поднимаются пчёлы ниже этого уровня. Набранный бонд пчёл не учитывается.", "For a loaded hive only the bees below each level count. Bond that the bees already have is ignored."],
	bought: ["Уже куплено тикетов", "Tickets bought so far"], ticket_price: ["Следующий стоит {0}", "The next one costs {0}"], custom_amount: ["Своё число", "Custom amount"], quantity: ["Количество", "Quantity"], range: ["Номера тикетов", "Ticket range"], total_cost: ["Всего", "Total cost"], no_price: ["Atlas ещё не прислал число покупок.", "Atlas didn't send the number of purchases yet."],
	add_step: ["Добавить шаг", "Add a step"], no_steps: ["Шагов нет. Добавь первый или загрузи готовый маршрут.", "No steps yet. Add the first one or load a ready route."], load_route: ["Готовый маршрут", "Ready route"], route_text: ["Текст маршрута", "Route text"], copy_text: ["Копировать текст", "Copy text"], copied_text: ["Скопировано", "Copied"], send_route: ["Отправить в Atlas", "Send to Atlas"], route_sent: ["Маршрут отправлен: {0}", "Sent the route to {0}"], route_help: ["Atlas купит всё по порядку, когда включён Auto Progression.", "Atlas buys everything in this order while Auto Progression is on."], hive_slots: ["Слоты улья", "Hive slots"], up: ["Выше", "Move up"], down: ["Ниже", "Move down"], no_control_account: ["Нет аккаунта в сети с включённым Allow Control.", "No online account has Allow Control on."],
	// settings
	appearance: ["Вид и приватность", "Appearance & Privacy"], streamer: ["Режим стримера", "Streamer Mode"], streamer_text: ["Прячет имена из Roblox. Имена, которые ты дал сам, остаются.", "Hides Roblox names. Names that you gave stay visible."], language: ["Язык", "Language"], access: ["Доступ", "Access"], my_link: ["Ссылка на этот дашборд", "Link of this dashboard"], my_link_locked: ["Без пароля по ней ничего не видно, но всё равно никому её не давай.", "It shows nothing without the password, but still keep it to yourself."], my_link_text: ["Кто её откроет, увидит все аккаунты и сможет менять настройки, если включён Allow Control.", "Whoever opens it sees every account and can change settings if Allow Control is on."], sign_out: ["Выйти", "Sign out"], sign_out_text: ["Данные останутся, ссылка из Atlas откроет их снова.", "The data stays, the link from Atlas opens it again."],
	// report
	activity: ["Занятие", "Activity"], gather: ["Сбор", "Gather"], convert: ["Конвертация", "Convert"], other: ["Другое", "Other"], field: ["Поле", "Field"], honey_second: ["Мёд в секунду", "Honey per second"], total_honey: ["Весь мёд", "Total honey"], honey_hour: ["Мёд за этот час", "Honey this hour"], recorded: ["Записано", "Recorded"], day_pace: ["За день в таком темпе", "In a day at this pace"], highlights: ["Главное", "Highlights"], per_gather: ["Мёд за час сбора", "Honey per hour of gathering"], best_10: ["Лучшие 10 минут", "Best 10 minutes"], longest_gather: ["Самый долгий сбор", "Longest gathering"], longest_other: ["Самый долгий перерыв", "Longest other activity"], conversions: ["Конвертации", "Conversions"], by_field: ["Сбор по полям", "Gathering by field"], full_bag: ["был полным", "was full"], peak: ["пик {0}", "{0} peak"], active_time: ["{0}% времени", "{0}% uptime"], at_most: ["×{0} максимум", "×{0} at most"],
	d: ["д", "d"], h: ["ч", "h"], m: ["м", "m"], s: ["с", "s"],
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

export let language = localStorage.atlas_language ?? (/^(ru|uk|be)/.test(navigator.language) ? "ru" : "en");
export function set_language(value) {
	language = localStorage.atlas_language = value;
}
export const t = (key, ...values) => (TEXTS[key]?.[language === "ru" ? 0 : 1] ?? key).replace(/\{(\d)\}/g, (_, i) => values[i]);
export const task_name = (name) => TASKS[name]?.[language === "ru" ? 0 : 1] ?? name.replaceAll("_", " ");

const SUFFIX = ["", "k", "m", "b", "t", "qd", "qn", "sx", "sp"];
/** 130.8t, 2.458m and 114,753: four digits, but nothing is cut from numbers under a million */
export function short(value) {
	if (typeof value !== "number" || !Number.isFinite(value)) return "?";
	const sign = value < 0 ? "-" : "";
	let size = Math.abs(value);
	if (size < 1e6) return sign + Math.floor(size).toLocaleString("en-US");
	let i = 0;
	while (size >= 1000 && i < SUFFIX.length - 1) { size /= 1000; i++; }
	const factor = 10 ** (size >= 1000 ? 0 : size >= 100 ? 1 : size >= 10 ? 2 : 3);
	return `${sign}${Math.floor(size * factor + 1e-6) / factor}${SUFFIX[i]}`;
}
/** 2d 5h, 20h 46m, 5m 10s */
export function duration(seconds) {
	seconds = Math.max(0, Math.floor(seconds));
	const d = Math.floor(seconds / 86400), hours = Math.floor(seconds / 3600) % 24, m = Math.floor(seconds / 60) % 60;
	if (d) return `${d}${t("d")} ${hours}${t("h")}`;
	if (hours) return `${hours}${t("h")} ${m}${t("m")}`;
	if (m) return `${m}${t("m")} ${seconds % 60}${t("s")}`;
	return `${seconds}${t("s")}`;
}
const two = (n) => String(n).padStart(2, "0");
/** 02:11:03, or 02:11 without the seconds */
export function clock(seconds, with_seconds = true) {
	seconds = Math.max(0, Math.floor(seconds));
	return [Math.floor(seconds / 3600), Math.floor(seconds / 60) % 60, ...(with_seconds ? [seconds % 60] : [])].map(two).join(":");
}
export const locale = () => (language === "ru" ? "ru-RU" : "en-GB");
export const day_time = (time) => new Date(time * 1000).toLocaleString(locale(), { day: "2-digit", month: "2-digit", year: "numeric", hour: "2-digit", minute: "2-digit", second: "2-digit" });
export const only_time = (time) => new Date(time * 1000).toLocaleTimeString(locale(), { hour: "2-digit", minute: "2-digit" });
