const Types = require("@s/types")

export type AnomalyKind = "Sunflower Beams" | "Bramble" | "Bamboo Shoots"

export type AnomalyData = {
	read Kind: AnomalyKind,
	read Field: string,
	--- workspace.Happenings.<name>, its attributes and children have the levels, meters and positions
	read Folder: Instance,

	--- Server time, nil if it started before Atlas was loaded
	End: number?,

	--- Bamboo Shoots: the token at the top. Status is "Locked", "Unlocked" or "Claimed"
	Status: string?,
	TokenPos: Vector3?,
}

--- Vines that run through the field and hold a player they hit for a while
export type BrambleWave = {
	read From: Vector3,
	read Dir: Vector3,
	read Dist: number,
	read Speed: number,
	read Start: number,
}

export type AnomaliesState = {
	Anomaly: { [string]: AnomalyData? },
	BrambleWave: { [number]: BrambleWave? },
	--- BrambleID -> server time until its thorns are out
	BrambleThorns: { [number]: number? },

	--- They only fly at night
	Firefly: { [BasePart]: boolean? },
}

return function(items: Types.ItemsState)
	items.Anomaly = {}
	items.BrambleWave = {}
	items.BrambleThorns = {}
	items.Firefly = {}
end
