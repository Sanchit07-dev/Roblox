--!strict
--[[
	AnomalyConfig.luau
	Shared configuration module for SHIFT 13: The Night Audit (Milestone 6)
	
	Defines the master list of anomaly categories, display names, descriptions,
	and reward parameters used by both Server (validation) and Client (HUD reporting).
]]

export type AnomalyCategory = {
	id: string,
	displayName: string,
	icon: string,
	hint: string,
	evidenceReward: number,
}

local AnomalyConfig = {}

AnomalyConfig.Categories = {
	Normal = {
		id = "Normal",
		displayName = "Normal (No Anomaly)",
		icon = "✅",
		hint = "No reportable change was found in the building.",
		evidenceReward = 15,
	},
	ClockTime = {
		id = "ClockTime",
		displayName = "Clock / Time",
		icon = "🕰️",
		hint = "Wall clock hands are spinning wildly or frozen in impossible time.",
		evidenceReward = 20,
	},
	FurnitureShift = {
		id = "FurnitureShift",
		displayName = "Furniture Shift",
		icon = "🪑",
		hint = "A piece of furniture or an object has moved, rotated, or levitated.",
		evidenceReward = 20,
	},
	TerminalError = {
		id = "TerminalError",
		displayName = "Terminal Glitch",
		icon = "💻",
		hint = "Monitor screen displays corrupted static or ominous broadcast text.",
		evidenceReward = 20,
	},
	DoorAjar = {
		id = "DoorAjar",
		displayName = "Door / Passage",
		icon = "🚪",
		hint = "A sealed service door has opened on its own.",
		evidenceReward = 20,
	},
	FlickeringLight = {
		id = "FlickeringLight",
		displayName = "Electrical / Lights",
		icon = "💡",
		hint = "A light or electrical device behaves differently from baseline.",
		evidenceReward = 20,
	},
	PaintingChange = {
		id = "PaintingChange",
		displayName = "Painting / Decor",
		icon = "🖼️",
		hint = "Artwork, a portrait or a wall marking has changed.",
		evidenceReward = 20,
	},
	Records = {
		id = "Records", displayName = "Signage / Records", icon = "≡",
		hint = "A sign, calendar, or written record contradicts the baseline.", evidenceReward = 20,
	},
	MissingObject = {
		id = "MissingObject", displayName = "Missing Object", icon = "□",
		hint = "A baseline object is no longer where it belongs.", evidenceReward = 20,
	},
} :: { [string]: AnomalyCategory }

-- Ordered list for rendering buttons in UI
AnomalyConfig.CategoryList = {
	"Normal",
	"ClockTime",
	"FurnitureShift",
	"TerminalError",
	"DoorAjar",
	"FlickeringLight",
	"PaintingChange",
	"Records",
	"MissingObject",
}

-- Base settings
AnomalyConfig.Settings = {
	OrientationDuration = 30,
	PreparationDuration = 8,
	ShiftDuration = 75,
	ResultsDuration = 6,
	IntermissionDuration = 8,
	MaxReportDistance = 12,
	ReportRequestInterval = 0.5,
	TerminalRequestInterval = 0.5,
	SnapshotRequestInterval = 1,
	IncorrectPenalty = 5, -- Evidence deducted for inaccurate report
	AnomalyProbability = 0.75, -- 75% chance an anomaly occurs; 25% normal
}

return AnomalyConfig

