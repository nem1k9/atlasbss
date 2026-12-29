const Types = require("@s/types")

export type ItemData = {
	Name: Types.Material | Types.PlanterTypeDisplayName | "Sprinkler Builder" | "Coconut" | "Whirligig" | "Magic Bean",
}

export type EquipData = {
	Type: string,
	Category: "Accessory" | "Collector",
}

export type PurchaseData = {
	Type: string,
	Category: "Bundle",
	Amount: number,
}

export type EggTypes = {
	[string]: {
		DisplayName: string,
		PluralDisplayName: string,
		DonatableToWindShrine: boolean?,
	},
}

export type Events = {
	-- RemoteEvents
	PlayerActivesCommand: (data: ItemData) -> (),
	StickerPrinterActivate: (egg_name: string) -> (),
	--- Picks up a sticker from a wall
	HiddenStickerEvent: (id: number) -> (),
	StickerClaimFromInbox: (sticker: { number }) -> (),
	StickerDiscard: (sticker: { number }, inbox: boolean) -> (),
	PlayerSettingsEvent: (setting: string, value: boolean) -> (),
	PlanterModelCollect: (actor_id: number) -> (),
	WindShrineTrigger: () -> (),
	StickerStackActivate: (sticker: { number } | "Tickets") -> (),
	BeequipEvent: (action: "Discard", data: { BeequipIDs: { number } }) -> (),
	NectarCondenser: (nectar: string) -> (),
	BadgeEvent: (action: string, set_name: string) -> (),

	RoboBearQuestSelect: (option: number) -> (),
	RoboBearBeeSelect: (option: number) -> (),
	RoboBearUpgradeSelect: (option: number) -> (),
	RoboBearUpgradeLock: (option: number, locked: boolean) -> (),
	RoboBearReroll: () -> (),
	RoboBearRoundStart: () -> (),
	RoboBearRoundEnd: (quit: boolean) -> (),
	RoboBearClaimRewards: () -> (),

	-- RemoteFunctions
	WindShrineDonation: (item: string, amount: number) -> { unknown }?,
	ItemPackageEvent: (action: string, data: EquipData | PurchaseData) -> boolean,
}
