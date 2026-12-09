extends RefCounted
# LudoCatalog.gd — Katalog & loader JSON modular untuk papan Ludo 3D.
# Membaca papan bawaan di res://modes/ludo/boards/*.json dan papan DLC di user://dlc/ludo/*.json.

const BUILTIN_DIR: String = "res://modes/ludo/boards"
const DLC_DIR: String = "user://dlc/ludo"
const PlayerProfile = preload("res://scripts/PlayerProfile.gd")
const Loc = preload("res://scripts/Loc.gd")

# Default semua map bawaan Lobby Utama terbuka gratis.
# Status kunci/buka per map dapat diatur secara live dari Admin Panel (paket config `board_<id>` atau `ludo` `<id>` di server DLC).
const BUILTIN_UNLOCK_RULES: Dictionary = {}

const BUILTIN_ORDER: Array = ["samudra_karang", "bromo_lava", "pasar_apung", "taman_sakura", "raja_ampat", "hutan_jamur", "istana_langit", "monas_jakarta", "kutub_kristal", "candy_lollipop", "sky_island", "copper_lab", "rumah_adat", "sawah_padi", "sawah_aurora", "candi_nusantara", "royal_gold", "neon_nexus", "gurun_malam", "kastil_penyihir", "hutan_naga"]
const DEFAULT_BOARD_ID: String = "samudra_karang"

const DLC_DICE_DIR: String = "user://dlc/dice"
# Urutan 4 kolom selaras warna base: [MERAH, KUNING, BIRU, HIJAU] per baris
const BUILTIN_DICE_ORDER: Array = [
	"cyber_samurai", "mecha_titanium", "quantum_core", "matrix_cipher",
	"dragon_crimson", "solar_fusion", "ion_thruster", "toxic_volt",
	"ruby_emperor", "royal_gold", "classic", "hijau_pandan",
	"plasma_vortex", "solar_star", "cyber_neon", "cryo_zero",
	"amethyst_king", "omega_singularity", "sapphire_bolt", "holo_prism",
	"jingga_permen", "emas_garuda", "crystal_ice", "perak_bulan",
	"cosmic_void", "nebula_ungu", "arctic_nova", "hitam_mutiara",
]
const DEFAULT_DICE_ID: String = "classic"

const DLC_FLAG_DIR: String = "user://dlc/flags"
const BUILTIN_FLAG_ORDER: Array = [
	"classic",
	"royal_crown",
	"neon_cyber",
	"flame_star",
	"flag_komodo_flame",
	"flag_cyber_pulse",
	"flag_neon_hex",
	"flag_quantum_core",
	"flag_hyper_bolt",
	"flag_laser_grid",
	"flag_plasma_wing",
	"flag_glitch_nova",
	"flag_synth_sunset",
	"flag_volt_circuit",
	"flag_omega_shield",
	"flag_emperor_crown",
	"flag_phoenix_crest",
	"flag_dragon_fang",
	"flag_valkyrie_wing",
	"flag_titan_shield",
	"flag_solar_flare",
	"flag_lunar_eclipse",
	"flag_aurora_sky",
	"flag_frost_crystal",
	"flag_inferno_lava",
	"flag_tsunami_wave",
	"flag_emerald_leaf",
	"flag_galaxy_spiral",
	"flag_thunder_storm",
	"flag_sakura_bloom",
	"flag_checkered_gp",
	"flag_lucky_dice",
	"flag_champion_cup",
	"flag_wolf_pack",
	"flag_tiger_claw",
	"flag_viper_fang",
	"flag_hawk_strike",
	"flag_bear_iron",
	"flag_shark_fin",
	"flag_lion_gold",
	"flag_owl_night",
	"flag_bull_fury",
	"flag_fox_spirit",
	"flag_cendrawasih",
	"flag_mecha_unit",
	"flag_cyber_eye",
	"flag_atom_fusion",
	"flag_shuriken_neon",
	"flag_chess_king",
	"flag_prism_crystal",
	"flag_stealth_wing",
	"flag_radar_pulse",
	"flag_pixel_heart",
	"flag_retro_wave",
	"flag_anchor_royal",
	"flag_compass_gold",
	"flag_steampunk_gear",
	"flag_hourglass_time",
	"flag_meteor_strike",
	"flag_emerald_dragon",
	"flag_ruby_rose",
	"flag_diamond_ace",
	"flag_mountain_peak",
	"flag_coral_reef",
	"flag_bamboo_mist",
	"flag_desert_dune",
	"flag_northern_pine",
	"flag_volcano_ember",
	"flag_esport_gg",
	"flag_esport_headset",
	"flag_esport_gamepad",
	"flag_esport_mvp",
	"flag_esport_clutch",
	"flag_esport_ace",
	"flag_panther_shadow",
	"flag_falcon_crest",
	"flag_rhino_charge",
	"flag_octopus_neon",
	"flag_stag_royal",
	"flag_cobra_strike",
	"flag_coffee_espresso",
	"flag_coffee_latte",
	"flag_coffee_roast",
	"flag_coffee_mocha",
	"flag_coffee_coldbrew",
	"flag_coffee_barista",
	"flag_metal_guitar",
	"flag_metal_amp",
	"flag_metal_vinyl",
	"flag_metal_horn",
	"flag_metal_lightning",
	"flag_metal_spikes",
]
const DEFAULT_FLAG_ID: String = "classic"

const BUILTIN_FLAGS: Dictionary = {
	"classic": {
		"title": "Klasik Tim",
		"pattern": "stripe",
		"pole_color": "#dce6f5",
		"accent_color": "#ffffff",
		"emission_energy": 0.14,
		"tint_with_team": true,
	},
	"royal_crown": {
		"title": "Royal Crown",
		"pattern": "crown",
		"pole_color": "#ffcc29",
		"accent_color": "#ffd84d",
		"emission_energy": 0.22,
		"tint_with_team": true,
	},
	"neon_cyber": {
		"title": "Neon Cyber",
		"pattern": "cyber",
		"pole_color": "#28dcff",
		"accent_color": "#28dcff",
		"emission_energy": 0.36,
		"tint_with_team": true,
	},
	"flame_star": {
		"title": "Bintang Juara",
		"pattern": "star",
		"pole_color": "#f5b014",
		"accent_color": "#fff2a8",
		"emission_energy": 0.24,
		"tint_with_team": true,
	},
	"flag_komodo_flame": {
		"title": "Komodo Api",
		"pattern": "custom",
		"pole_color": "#ff7822",
		"accent_color": "#ff5722",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_komodo_flame.png",
	},
	"flag_cyber_pulse": {
		"title": "Cyber Pulse",
		"pattern": "custom",
		"pole_color": "#00f0ff",
		"accent_color": "#00f0ff",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_cyber_pulse.png",
	},
	"flag_neon_hex": {
		"title": "Neon Hex",
		"pattern": "custom",
		"pole_color": "#e879f9",
		"accent_color": "#f43f5e",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_neon_hex.png",
	},
	"flag_quantum_core": {
		"title": "Quantum Core",
		"pattern": "custom",
		"pole_color": "#00f5d4",
		"accent_color": "#00f5d4",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_quantum_core.png",
	},
	"flag_hyper_bolt": {
		"title": "Hyper Bolt",
		"pattern": "custom",
		"pole_color": "#facc15",
		"accent_color": "#facc15",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_hyper_bolt.png",
	},
	"flag_laser_grid": {
		"title": "Laser Grid",
		"pattern": "custom",
		"pole_color": "#ff2a85",
		"accent_color": "#ff2a85",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_laser_grid.png",
	},
	"flag_plasma_wing": {
		"title": "Plasma Wing",
		"pattern": "custom",
		"pole_color": "#38e8ff",
		"accent_color": "#38e8ff",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_plasma_wing.png",
	},
	"flag_glitch_nova": {
		"title": "Glitch Nova",
		"pattern": "custom",
		"pole_color": "#22d3ee",
		"accent_color": "#f43f5e",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_glitch_nova.png",
	},
	"flag_synth_sunset": {
		"title": "Synth Sunset",
		"pattern": "custom",
		"pole_color": "#ff62b0",
		"accent_color": "#ff2e93",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_synth_sunset.png",
	},
	"flag_volt_circuit": {
		"title": "Volt Circuit",
		"pattern": "custom",
		"pole_color": "#4ade80",
		"accent_color": "#4ade80",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_volt_circuit.png",
	},
	"flag_omega_shield": {
		"title": "Omega Shield",
		"pattern": "custom",
		"pole_color": "#38bdf8",
		"accent_color": "#38bdf8",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_omega_shield.png",
	},
	"flag_emperor_crown": {
		"title": "Emperor Crown",
		"pattern": "custom",
		"pole_color": "#ffd236",
		"accent_color": "#ffd236",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_emperor_crown.png",
	},
	"flag_phoenix_crest": {
		"title": "Phoenix Crest",
		"pattern": "custom",
		"pole_color": "#facc15",
		"accent_color": "#fde047",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_phoenix_crest.png",
	},
	"flag_dragon_fang": {
		"title": "Dragon Fang",
		"pattern": "custom",
		"pole_color": "#ff2a38",
		"accent_color": "#ff2a38",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_dragon_fang.png",
	},
	"flag_valkyrie_wing": {
		"title": "Valkyrie Wing",
		"pattern": "custom",
		"pole_color": "#e2e8f0",
		"accent_color": "#e2e8f0",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_valkyrie_wing.png",
	},
	"flag_titan_shield": {
		"title": "Titan Shield",
		"pattern": "custom",
		"pole_color": "#f59e0b",
		"accent_color": "#f59e0b",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_titan_shield.png",
	},
	"flag_solar_flare": {
		"title": "Solar Flare",
		"pattern": "custom",
		"pole_color": "#ffbe18",
		"accent_color": "#ffbe18",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_solar_flare.png",
	},
	"flag_lunar_eclipse": {
		"title": "Lunar Eclipse",
		"pattern": "custom",
		"pole_color": "#c7d2fe",
		"accent_color": "#e2e8f0",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_lunar_eclipse.png",
	},
	"flag_aurora_sky": {
		"title": "Aurora Sky",
		"pattern": "custom",
		"pole_color": "#2dd4bf",
		"accent_color": "#34d399",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_aurora_sky.png",
	},
	"flag_frost_crystal": {
		"title": "Frost Crystal",
		"pattern": "custom",
		"pole_color": "#7dd3fc",
		"accent_color": "#bae6fd",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_frost_crystal.png",
	},
	"flag_inferno_lava": {
		"title": "Inferno Lava",
		"pattern": "custom",
		"pole_color": "#ff4500",
		"accent_color": "#ff4500",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_inferno_lava.png",
	},
	"flag_tsunami_wave": {
		"title": "Tsunami Wave",
		"pattern": "custom",
		"pole_color": "#38bdf8",
		"accent_color": "#38bdf8",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_tsunami_wave.png",
	},
	"flag_emerald_leaf": {
		"title": "Emerald Leaf",
		"pattern": "custom",
		"pole_color": "#4ade80",
		"accent_color": "#22c55e",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_emerald_leaf.png",
	},
	"flag_galaxy_spiral": {
		"title": "Galaxy Spiral",
		"pattern": "custom",
		"pole_color": "#c084fc",
		"accent_color": "#c084fc",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_galaxy_spiral.png",
	},
	"flag_thunder_storm": {
		"title": "Thunder Storm",
		"pattern": "custom",
		"pole_color": "#38bdf8",
		"accent_color": "#38bdf8",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_thunder_storm.png",
	},
	"flag_sakura_bloom": {
		"title": "Sakura Bloom",
		"pattern": "custom",
		"pole_color": "#f9a8d4",
		"accent_color": "#f9a8d4",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_sakura_bloom.png",
	},
	"flag_checkered_gp": {
		"title": "Checkered GP",
		"pattern": "custom",
		"pole_color": "#f8fafc",
		"accent_color": "#ef4444",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_checkered_gp.png",
	},
	"flag_lucky_dice": {
		"title": "Lucky Dice 6",
		"pattern": "custom",
		"pole_color": "#ffd236",
		"accent_color": "#f8fafc",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_lucky_dice.png",
	},
	"flag_champion_cup": {
		"title": "Champion Cup",
		"pattern": "custom",
		"pole_color": "#ffd236",
		"accent_color": "#ffd236",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_champion_cup.png",
	},
	"flag_wolf_pack": {
		"title": "Wolf Pack",
		"pattern": "custom",
		"pole_color": "#38bdf8",
		"accent_color": "#e2e8f0",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_wolf_pack.png",
	},
	"flag_tiger_claw": {
		"title": "Tiger Claw",
		"pattern": "custom",
		"pole_color": "#fb923c",
		"accent_color": "#fb923c",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_tiger_claw.png",
	},
	"flag_viper_fang": {
		"title": "Viper Fang",
		"pattern": "custom",
		"pole_color": "#4ade80",
		"accent_color": "#4ade80",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_viper_fang.png",
	},
	"flag_hawk_strike": {
		"title": "Hawk Strike",
		"pattern": "custom",
		"pole_color": "#818cf8",
		"accent_color": "#c7d2fe",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_hawk_strike.png",
	},
	"flag_bear_iron": {
		"title": "Iron Bear",
		"pattern": "custom",
		"pole_color": "#d1d5db",
		"accent_color": "#d1d5db",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_bear_iron.png",
	},
	"flag_shark_fin": {
		"title": "Shark Fin",
		"pattern": "custom",
		"pole_color": "#38bdf8",
		"accent_color": "#38bdf8",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_shark_fin.png",
	},
	"flag_lion_gold": {
		"title": "Golden Lion",
		"pattern": "custom",
		"pole_color": "#ffd236",
		"accent_color": "#ffd236",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_lion_gold.png",
	},
	"flag_owl_night": {
		"title": "Night Owl",
		"pattern": "custom",
		"pole_color": "#c084fc",
		"accent_color": "#c084fc",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_owl_night.png",
	},
	"flag_bull_fury": {
		"title": "Bull Fury",
		"pattern": "custom",
		"pole_color": "#f43f5e",
		"accent_color": "#f43f5e",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_bull_fury.png",
	},
	"flag_fox_spirit": {
		"title": "Fox Spirit",
		"pattern": "custom",
		"pole_color": "#fb923c",
		"accent_color": "#ff6b35",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_fox_spirit.png",
	},
	"flag_cendrawasih": {
		"title": "Cendrawasih",
		"pattern": "custom",
		"pole_color": "#fbbf24",
		"accent_color": "#fbbf24",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_cendrawasih.png",
	},
	"flag_mecha_unit": {
		"title": "Mecha Unit",
		"pattern": "custom",
		"pole_color": "#ef4444",
		"accent_color": "#ef4444",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_mecha_unit.png",
	},
	"flag_cyber_eye": {
		"title": "Cyber Eye",
		"pattern": "custom",
		"pole_color": "#00f0ff",
		"accent_color": "#00f0ff",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_cyber_eye.png",
	},
	"flag_atom_fusion": {
		"title": "Atom Fusion",
		"pattern": "custom",
		"pole_color": "#38bdf8",
		"accent_color": "#38bdf8",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_atom_fusion.png",
	},
	"flag_shuriken_neon": {
		"title": "Neon Shuriken",
		"pattern": "custom",
		"pole_color": "#f43f5e",
		"accent_color": "#f43f5e",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_shuriken_neon.png",
	},
	"flag_chess_king": {
		"title": "Grandmaster",
		"pattern": "custom",
		"pole_color": "#ffd236",
		"accent_color": "#ffd236",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_chess_king.png",
	},
	"flag_prism_crystal": {
		"title": "Prism Crystal",
		"pattern": "custom",
		"pole_color": "#e879f9",
		"accent_color": "#38bdf8",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_prism_crystal.png",
	},
	"flag_stealth_wing": {
		"title": "Stealth Wing",
		"pattern": "custom",
		"pole_color": "#38e8ff",
		"accent_color": "#475569",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_stealth_wing.png",
	},
	"flag_radar_pulse": {
		"title": "Radar Pulse",
		"pattern": "custom",
		"pole_color": "#34d399",
		"accent_color": "#34d399",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_radar_pulse.png",
	},
	"flag_pixel_heart": {
		"title": "Arcade Heart",
		"pattern": "custom",
		"pole_color": "#ff2e93",
		"accent_color": "#ff2e93",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_pixel_heart.png",
	},
	"flag_retro_wave": {
		"title": "Retro Wave",
		"pattern": "custom",
		"pole_color": "#f472b6",
		"accent_color": "#f472b6",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_retro_wave.png",
	},
	"flag_anchor_royal": {
		"title": "Royal Anchor",
		"pattern": "custom",
		"pole_color": "#fbbf24",
		"accent_color": "#fbbf24",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_anchor_royal.png",
	},
	"flag_compass_gold": {
		"title": "Golden Compass",
		"pattern": "custom",
		"pole_color": "#fbbf24",
		"accent_color": "#fbbf24",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_compass_gold.png",
	},
	"flag_steampunk_gear": {
		"title": "Copper Gear",
		"pattern": "custom",
		"pole_color": "#f59e0b",
		"accent_color": "#f59e0b",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_steampunk_gear.png",
	},
	"flag_hourglass_time": {
		"title": "Chrono Sand",
		"pattern": "custom",
		"pole_color": "#fbbf24",
		"accent_color": "#fbbf24",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_hourglass_time.png",
	},
	"flag_meteor_strike": {
		"title": "Meteor Strike",
		"pattern": "custom",
		"pole_color": "#f97316",
		"accent_color": "#f97316",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_meteor_strike.png",
	},
	"flag_emerald_dragon": {
		"title": "Jade Crest",
		"pattern": "custom",
		"pole_color": "#34d399",
		"accent_color": "#34d399",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_emerald_dragon.png",
	},
	"flag_ruby_rose": {
		"title": "Crimson Rose",
		"pattern": "custom",
		"pole_color": "#fb7185",
		"accent_color": "#fb7185",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_ruby_rose.png",
	},
	"flag_diamond_ace": {
		"title": "Diamond Ace",
		"pattern": "custom",
		"pole_color": "#38bdf8",
		"accent_color": "#38bdf8",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_diamond_ace.png",
	},
	"flag_mountain_peak": {
		"title": "Alpine Peak",
		"pattern": "custom",
		"pole_color": "#fde047",
		"accent_color": "#38bdf8",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_mountain_peak.png",
	},
	"flag_coral_reef": {
		"title": "Coral Reef",
		"pattern": "custom",
		"pole_color": "#fb7185",
		"accent_color": "#22d3ee",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_coral_reef.png",
	},
	"flag_bamboo_mist": {
		"title": "Bamboo Mist",
		"pattern": "custom",
		"pole_color": "#6ee7b7",
		"accent_color": "#34d399",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_bamboo_mist.png",
	},
	"flag_desert_dune": {
		"title": "Desert Dune",
		"pattern": "custom",
		"pole_color": "#fde047",
		"accent_color": "#f97316",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_desert_dune.png",
	},
	"flag_northern_pine": {
		"title": "Pine Forest",
		"pattern": "custom",
		"pole_color": "#34d399",
		"accent_color": "#10b981",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_northern_pine.png",
	},
	"flag_volcano_ember": {
		"title": "Volcano Ember",
		"pattern": "custom",
		"pole_color": "#f97316",
		"accent_color": "#ef4444",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_volcano_ember.png",
	},
	"flag_esport_gg": {
		"title": "GG Victory",
		"pattern": "custom",
		"pole_color": "#38bdf8",
		"accent_color": "#f43f5e",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_esport_gg.png",
	},
	"flag_esport_headset": {
		"title": "Pro Headset",
		"pattern": "custom",
		"pole_color": "#22d3ee",
		"accent_color": "#38bdf8",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_esport_headset.png",
	},
	"flag_esport_gamepad": {
		"title": "Arena Gamepad",
		"pattern": "custom",
		"pole_color": "#c084fc",
		"accent_color": "#a855f7",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_esport_gamepad.png",
	},
	"flag_esport_mvp": {
		"title": "MVP Crown",
		"pattern": "custom",
		"pole_color": "#facc15",
		"accent_color": "#f59e0b",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_esport_mvp.png",
	},
	"flag_esport_clutch": {
		"title": "Clutch Bolt",
		"pattern": "custom",
		"pole_color": "#facc15",
		"accent_color": "#ef4444",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_esport_clutch.png",
	},
	"flag_esport_ace": {
		"title": "Ace Shield",
		"pattern": "custom",
		"pole_color": "#34d399",
		"accent_color": "#10b981",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_esport_ace.png",
	},
	"flag_panther_shadow": {
		"title": "Shadow Panther",
		"pattern": "custom",
		"pole_color": "#c084fc",
		"accent_color": "#a855f7",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_panther_shadow.png",
	},
	"flag_falcon_crest": {
		"title": "Sky Falcon",
		"pattern": "custom",
		"pole_color": "#38bdf8",
		"accent_color": "#0ea5e9",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_falcon_crest.png",
	},
	"flag_rhino_charge": {
		"title": "Iron Rhino",
		"pattern": "custom",
		"pole_color": "#fb923c",
		"accent_color": "#94a3b8",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_rhino_charge.png",
	},
	"flag_octopus_neon": {
		"title": "Neon Kraken",
		"pattern": "custom",
		"pole_color": "#ec4899",
		"accent_color": "#22d3ee",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_octopus_neon.png",
	},
	"flag_stag_royal": {
		"title": "Golden Stag",
		"pattern": "custom",
		"pole_color": "#facc15",
		"accent_color": "#10b981",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_stag_royal.png",
	},
	"flag_cobra_strike": {
		"title": "Venom Cobra",
		"pattern": "custom",
		"pole_color": "#a3e635",
		"accent_color": "#22c55e",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_cobra_strike.png",
	},
	"flag_coffee_espresso": {
		"title": "Espresso Crema",
		"pattern": "custom",
		"pole_color": "#f59e0b",
		"accent_color": "#b45309",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_coffee_espresso.png",
	},
	"flag_coffee_latte": {
		"title": "Latte Art",
		"pattern": "custom",
		"pole_color": "#fde68a",
		"accent_color": "#d97706",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_coffee_latte.png",
	},
	"flag_coffee_roast": {
		"title": "Roast Bean",
		"pattern": "custom",
		"pole_color": "#f59e0b",
		"accent_color": "#92400e",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_coffee_roast.png",
	},
	"flag_coffee_mocha": {
		"title": "Mocha Swirl",
		"pattern": "custom",
		"pole_color": "#fbbf24",
		"accent_color": "#92400e",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_coffee_mocha.png",
	},
	"flag_coffee_coldbrew": {
		"title": "Cold Brew Ice",
		"pattern": "custom",
		"pole_color": "#f59e0b",
		"accent_color": "#78350f",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_coffee_coldbrew.png",
	},
	"flag_coffee_barista": {
		"title": "Barista Gold",
		"pattern": "custom",
		"pole_color": "#f59e0b",
		"accent_color": "#fbbf24",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_coffee_barista.png",
	},
	"flag_metal_guitar": {
		"title": "Shred Guitar",
		"pattern": "custom",
		"pole_color": "#ef4444",
		"accent_color": "#e2e8f0",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_metal_guitar.png",
	},
	"flag_metal_amp": {
		"title": "Heavy Amp",
		"pattern": "custom",
		"pole_color": "#f43f5e",
		"accent_color": "#a1a1aa",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_metal_amp.png",
	},
	"flag_metal_vinyl": {
		"title": "Thrash Vinyl",
		"pattern": "custom",
		"pole_color": "#a855f7",
		"accent_color": "#f43f5e",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_metal_vinyl.png",
	},
	"flag_metal_horn": {
		"title": "Rock Salute",
		"pattern": "custom",
		"pole_color": "#f97316",
		"accent_color": "#facc15",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_metal_horn.png",
	},
	"flag_metal_lightning": {
		"title": "Power Chord",
		"pattern": "custom",
		"pole_color": "#38bdf8",
		"accent_color": "#e2e8f0",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_metal_lightning.png",
	},
	"flag_metal_spikes": {
		"title": "Chrome Riff",
		"pattern": "custom",
		"pole_color": "#e2e8f0",
		"accent_color": "#f43f5e",
		"emission_energy": 0.22,
		"tint_with_team": false,
		"texture_path": "res://assets/ludo/flags/flag_metal_spikes.png",
	},

}

const BUILTIN_DICE: Dictionary = {
	"quantum_core": {
		"title": "Inti Kuantum",
		"texture": "res://assets/ludo/dice/atlas_quantum_core.png",
		"atlas": true,
		"base_color": "#081122",
		"pip_color": "#00f5ff",
		"metallic": 0.68,
		"roughness": 0.18,
		"emission_energy": 0.14,
		"pip_emission": 1.85,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_quantum_core.jpg",
		"unlock_type": "free",
		"cost_vp": 0,
		"min_rp": 0,
	},
	"mecha_titanium": {
		"title": "Titanium Mecha",
		"texture": "res://assets/ludo/dice/atlas_mecha_titanium.png",
		"atlas": true,
		"base_color": "#1b2434",
		"pip_color": "#ffb319",
		"metallic": 0.78,
		"roughness": 0.22,
		"emission_energy": 0.12,
		"pip_emission": 1.75,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_mecha_titanium.jpg",
		"unlock_type": "free",
		"cost_vp": 0,
		"min_rp": 0,
	},
	"plasma_vortex": {
		"title": "Vorteks Plasma",
		"texture": "res://assets/ludo/dice/atlas_plasma_vortex.png",
		"atlas": true,
		"base_color": "#16092e",
		"pip_color": "#ff4dff",
		"metallic": 0.62,
		"roughness": 0.18,
		"emission_energy": 0.16,
		"pip_emission": 1.90,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_plasma_vortex.jpg",
		"unlock_type": "free",
		"cost_vp": 0,
		"min_rp": 0,
	},
	"matrix_cipher": {
		"title": "Sandi Matriks",
		"texture": "res://assets/ludo/dice/atlas_matrix_cipher.png",
		"atlas": true,
		"base_color": "#07140e",
		"pip_color": "#2bff7a",
		"metallic": 0.56,
		"roughness": 0.20,
		"emission_energy": 0.14,
		"pip_emission": 1.85,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_matrix_cipher.jpg",
		"unlock_type": "free",
		"cost_vp": 0,
		"min_rp": 0,
	},
	"holo_prism": {
		"title": "Prisma Hologram",
		"texture": "res://assets/ludo/dice/atlas_holo_prism.png",
		"atlas": true,
		"base_color": "#dceeff",
		"pip_color": "#0a38b8",
		"metallic": 0.52,
		"roughness": 0.14,
		"emission_energy": 0.16,
		"pip_emission": 0.45,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_holo_prism.jpg",
		"unlock_type": "vp",
		"cost_vp": 300,
		"min_rp": 0,
	},
	"cyber_samurai": {
		"title": "Ronin Siber",
		"texture": "res://assets/ludo/dice/atlas_cyber_samurai.png",
		"atlas": true,
		"base_color": "#120a10",
		"pip_color": "#ff2448",
		"metallic": 0.66,
		"roughness": 0.20,
		"emission_energy": 0.14,
		"pip_emission": 1.95,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_cyber_samurai.jpg",
		"unlock_type": "vp",
		"cost_vp": 550,
		"min_rp": 0,
	},
	"ion_thruster": {
		"title": "Pendorong Ion",
		"texture": "res://assets/ludo/dice/atlas_ion_thruster.png",
		"atlas": true,
		"base_color": "#0c1d38",
		"pip_color": "#6be8ff",
		"metallic": 0.72,
		"roughness": 0.18,
		"emission_energy": 0.15,
		"pip_emission": 1.85,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_ion_thruster.jpg",
		"unlock_type": "vp",
		"cost_vp": 850,
		"min_rp": 0,
	},
	"solar_fusion": {
		"title": "Reaktor Surya",
		"texture": "res://assets/ludo/dice/atlas_solar_fusion.png",
		"atlas": true,
		"base_color": "#1f1005",
		"pip_color": "#ffd428",
		"metallic": 0.74,
		"roughness": 0.18,
		"emission_energy": 0.16,
		"pip_emission": 1.90,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_solar_fusion.jpg",
		"unlock_type": "rank",
		"cost_vp": 0,
		"min_rp": 50,
	},
	"cryo_zero": {
		"title": "Krio Absolut",
		"texture": "res://assets/ludo/dice/atlas_cryo_zero.png",
		"atlas": true,
		"base_color": "#0a2236",
		"pip_color": "#5effde",
		"metallic": 0.64,
		"roughness": 0.14,
		"emission_energy": 0.18,
		"pip_emission": 1.85,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_cryo_zero.jpg",
		"unlock_type": "rank",
		"cost_vp": 0,
		"min_rp": 150,
	},
	"omega_singularity": {
		"title": "Omega Singularitas",
		"texture": "res://assets/ludo/dice/atlas_omega_singularity.png",
		"atlas": true,
		"base_color": "#090714",
		"pip_color": "#ffd84d",
		"metallic": 0.80,
		"roughness": 0.16,
		"emission_energy": 0.18,
		"pip_emission": 2.00,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_omega_singularity.jpg",
		"unlock_type": "rank",
		"cost_vp": 0,
		"min_rp": 350,
	},
	"emas_garuda": {
		"title": "Emas Garuda",
		"texture": "res://assets/ludo/dice/atlas_emas_garuda.png",
		"atlas": true,
		"metallic": 0.55,
		"roughness": 0.35,
		"emission_energy": 0.03,
		"pip_emission": 0.0,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_emas_garuda.png",
		"unlock_type": "free",
		"cost_vp": 0,
		"min_rp": 0,
	},
	"perak_bulan": {
		"title": "Perak Bulan",
		"texture": "res://assets/ludo/dice/atlas_perak_bulan.png",
		"atlas": true,
		"metallic": 0.5,
		"roughness": 0.3,
		"emission_energy": 0.03,
		"pip_emission": 0.0,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_perak_bulan.png",
		"unlock_type": "free",
		"cost_vp": 0,
		"min_rp": 0,
	},
	"hijau_pandan": {
		"title": "Hijau Pandan",
		"texture": "res://assets/ludo/dice/atlas_hijau_pandan.png",
		"atlas": true,
		"metallic": 0.15,
		"roughness": 0.3,
		"emission_energy": 0.03,
		"pip_emission": 0.0,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_hijau_pandan.png",
		"unlock_type": "free",
		"cost_vp": 0,
		"min_rp": 0,
	},
	"hitam_mutiara": {
		"title": "Hitam Mutiara",
		"texture": "res://assets/ludo/dice/atlas_hitam_mutiara.png",
		"atlas": true,
		"metallic": 0.3,
		"roughness": 0.25,
		"emission_energy": 0.03,
		"pip_emission": 0.0,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_hitam_mutiara.png",
		"unlock_type": "free",
		"cost_vp": 0,
		"min_rp": 0,
	},
	"jingga_permen": {
		"title": "Jingga Permen",
		"texture": "res://assets/ludo/dice/atlas_jingga_permen.png",
		"atlas": true,
		"metallic": 0.05,
		"roughness": 0.4,
		"emission_energy": 0.03,
		"pip_emission": 0.0,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_jingga_permen.png",
		"unlock_type": "free",
		"cost_vp": 0,
		"min_rp": 0,
	},
	"nebula_ungu": {
		"title": "Nebula Ungu",
		"texture": "res://assets/ludo/dice/atlas_nebula_ungu.png",
		"atlas": true,
		"metallic": 0.2,
		"roughness": 0.3,
		"emission_energy": 0.03,
		"pip_emission": 0.0,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_nebula_ungu.png",
		"unlock_type": "free",
		"cost_vp": 0,
		"min_rp": 0,
	},
	"classic": {
		"title": "Klasik Gading",
		"base_color": "#f2f6ff",
		"pip_color": "#142648",
		"metallic": 0.08,
		"roughness": 0.30,
		"emission_energy": 0.05,
		"pip_emission": 0.0,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_classic_ivory.jpg",
		"unlock_type": "free",
		"cost_vp": 0,
		"min_rp": 0,
	},
	"cyber_neon": {
		"title": "Cyber Neon",
		"base_color": "#0e172a",
		"pip_color": "#20ecff",
		"metallic": 0.58,
		"roughness": 0.22,
		"emission_energy": 0.20,
		"pip_emission": 1.85,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_cyber_neon.jpg",
		"unlock_type": "vp",
		"cost_vp": 200,
		"min_rp": 0,
	},
	"solar_star": {
		"title": "Bintang Surya",
		"base_color": "#241406",
		"pip_color": "#ffc41e",
		"metallic": 0.58,
		"roughness": 0.22,
		"emission_energy": 0.22,
		"pip_emission": 1.80,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_solar_star.jpg",
		"unlock_type": "vp",
		"cost_vp": 350,
		"min_rp": 0,
	},
	"amethyst_king": {
		"title": "Ungu Ametis",
		"base_color": "#2c1152",
		"pip_color": "#e048ff",
		"metallic": 0.50,
		"roughness": 0.22,
		"emission_energy": 0.24,
		"pip_emission": 1.75,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_amethyst_king.jpg",
		"unlock_type": "rank",
		"cost_vp": 0,
		"min_rp": 75,
	},
	"toxic_volt": {
		"title": "Volt Hijau",
		"base_color": "#121a14",
		"pip_color": "#42ff38",
		"metallic": 0.52,
		"roughness": 0.24,
		"emission_energy": 0.18,
		"pip_emission": 1.85,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_toxic_volt.jpg",
		"unlock_type": "vp",
		"cost_vp": 450,
		"min_rp": 0,
	},
	"royal_gold": {
		"title": "Emas Kerajaan",
		"base_color": "#ffcc29",
		"pip_color": "#1c1204",
		"metallic": 0.90,
		"roughness": 0.15,
		"emission_energy": 0.24,
		"pip_emission": 0.10,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_royal_gold.jpg",
		"unlock_type": "vp",
		"cost_vp": 500,
		"min_rp": 0,
	},
	"dragon_crimson": {
		"title": "Naga Merah",
		"base_color": "#1e0d12",
		"pip_color": "#ff2a38",
		"metallic": 0.60,
		"roughness": 0.22,
		"emission_energy": 0.22,
		"pip_emission": 1.90,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_dragon_crimson.jpg",
		"unlock_type": "rank",
		"cost_vp": 0,
		"min_rp": 200,
	},
	"crystal_ice": {
		"title": "Kristal Es",
		"base_color": "#9ce8ff",
		"pip_color": "#1068c8",
		"metallic": 0.32,
		"roughness": 0.10,
		"emission_energy": 0.35,
		"pip_emission": 1.35,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_crystal_ice.jpg",
		"unlock_type": "vp",
		"cost_vp": 800,
		"min_rp": 0,
	},
	"sapphire_bolt": {
		"title": "Safir Cyber",
		"base_color": "#e6f0ff",
		"pip_color": "#1d78ff",
		"metallic": 0.44,
		"roughness": 0.18,
		"emission_energy": 0.18,
		"pip_emission": 1.30,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_sapphire_bolt.jpg",
		"unlock_type": "rank",
		"cost_vp": 0,
		"min_rp": 400,
	},
	"ruby_emperor": {
		"title": "Kaisar Rubi",
		"base_color": "#faf5f5",
		"pip_color": "#e6192e",
		"metallic": 0.48,
		"roughness": 0.18,
		"emission_energy": 0.18,
		"pip_emission": 1.35,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_ruby_emperor.jpg",
		"unlock_type": "vp",
		"cost_vp": 1000,
		"min_rp": 0,
	},
	"cosmic_void": {
		"title": "Galaksi Void",
		"base_color": "#1a0d36",
		"pip_color": "#b85cff",
		"metallic": 0.65,
		"roughness": 0.18,
		"emission_energy": 0.28,
		"pip_emission": 1.85,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_cosmic_void.jpg",
		"unlock_type": "rank",
		"cost_vp": 0,
		"min_rp": 550,
	},
	"arctic_nova": {
		"title": "Nova Arktik",
		"base_color": "#162842",
		"pip_color": "#00f0ff",
		"metallic": 0.82,
		"roughness": 0.14,
		"emission_energy": 0.30,
		"pip_emission": 2.00,
		"show_pips": true,
		"thumb": "res://assets/ludo/dice/dice_arctic_nova.jpg",
		"unlock_type": "rank",
		"cost_vp": 0,
		"min_rp": 1000,
	},
}

const DICE_LEGACY_ALIASES: Dictionary = {
	"gold_24k": "royal_gold",
	"copper_neon": "solar_star",
	"cyber_carbon": "cyber_neon",
}

static func _get_singleton(node_name: String) -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("/root/" + node_name)
	return null

static func list_board_ids() -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for bid in BUILTIN_ORDER:
		var s: String = String(bid)
		seen[s] = true
		out.append(s)

	# Pindai JSON tambahan di folder bawaan bila ada
	var da_b := DirAccess.open(BUILTIN_DIR)
	if da_b != null:
		var extra_b: Array = []
		for fn in da_b.get_files():
			var f: String = String(fn)
			if f.ends_with(".json"):
				var mid: String = f.trim_suffix(".json")
				if mid != "" and not seen.has(mid):
					seen[mid] = true
					extra_b.append(mid)
		extra_b.sort()
		for eid in extra_b:
			out.append(eid)

	# Pindai papan DLC dari user://dlc/ludo/*.json
	var da_d := DirAccess.open(DLC_DIR)
	if da_d != null:
		var dlc_ids: Array = []
		for fn in da_d.get_files():
			var f: String = String(fn)
			if f.ends_with(".json"):
				var mid: String = f.trim_suffix(".json")
				if mid != "" and not seen.has(mid):
					seen[mid] = true
					dlc_ids.append(mid)
		dlc_ids.sort()
		for did in dlc_ids:
			out.append(did)

	# Sertakan juga paket DLC kind="ludo" yang terdaftar di manifest DlcManager (meski belum terunduh/terkunci)
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_packages"):
		var pkgs: Array = dlc.call("get_packages") as Array
		for p_var in pkgs:
			if p_var is Dictionary:
				var pkg: Dictionary = p_var as Dictionary
				if String(pkg.get("kind", "")).strip_edges().to_lower() == "ludo":
					var pid: String = String(pkg.get("id", "")).strip_edges().to_lower()
					if pid != "" and not seen.has(pid):
						seen[pid] = true
						out.append(pid)
	return out

static func _read_json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var raw: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}

static func is_dlc_board(board_id: String) -> bool:
	var bid: String = board_id.strip_edges().to_lower()
	return not BUILTIN_ORDER.has(bid) and not FileAccess.file_exists("%s/%s.json" % [BUILTIN_DIR, bid])

const DEFAULT_MAP_RANK_BONUS: Dictionary = {
	"sky_island": 6,
	"kutub_kristal": 5,
	"copper_lab": 4,
	"neon_nexus": 3,
	"rumah_adat": 3,
	"sawah_padi": 3,
	"sawah_aurora": 4,
	"monas_jakarta": 4,
	"istana_langit": 5,
	"gurun_malam": 3,
	"kastil_penyihir": 5,
	"hutan_naga": 5,
	"bromo_lava": 5,
	"taman_sakura": 4,
	"hutan_jamur": 4,
	"raja_ampat": 3,
	"pasar_apung": 2,
	"candy_lollipop": 1,
	"candi_nusantara": 1,
	"royal_gold": 1,
	"samudra_karang": 1,
}

static func get_board_rank_bonus(board_id: String) -> int:
	var bid: String = board_id.strip_edges().to_lower()
	if bid == "":
		return 0
	var m: Dictionary = _get_live_meta("board_" + bid, bid)
	if m.has("rank_bonus_rp"):
		return clampi(int(m["rank_bonus_rp"]), 0, 20)
	var d: Dictionary = _read_exact_board_json(bid)
	var rules: Dictionary = d.get("rules", {}) as Dictionary
	if rules.has("rank_bonus_rp"):
		return clampi(int(rules["rank_bonus_rp"]), 0, 20)
	return int(DEFAULT_MAP_RANK_BONUS.get(bid, 1))

static func _get_live_meta(primary_id: String, fallback_id: String = "") -> Dictionary:
	var dlc: Node = _get_singleton("DlcManager")
	if dlc == null or not dlc.has_method("get_item_meta"):
		return {}
	var m: Dictionary = dlc.call("get_item_meta", primary_id) as Dictionary
	if m.is_empty() and fallback_id != "":
		m = dlc.call("get_item_meta", fallback_id) as Dictionary
	return m

static func _apply_board_meta(data: Dictionary, bid: String) -> Dictionary:
	var m: Dictionary = _get_live_meta("board_" + bid, bid)
	if m.is_empty():
		return data
	if String(m.get("name", "")).strip_edges() != "":
		data["title"] = String(m["name"]).strip_edges()
	if String(m.get("desc", "")).strip_edges() != "":
		data["subtitle"] = String(m["desc"]).strip_edges()
	if m.has("board_scale") and float(m["board_scale"]) > 0.1:
		data["board_scale"] = clampf(float(m["board_scale"]), 0.5, 2.0)
	if m.has("ambient_energy"):
		data["ambient_energy"] = clampf(float(m["ambient_energy"]), 0.05, 3.0)
	if m.has("sun_energy"):
		data["sun_energy"] = clampf(float(m["sun_energy"]), 0.05, 4.0)
	return data

static func _apply_dice_meta(d: Dictionary, did: String) -> Dictionary:
	var m: Dictionary = _get_live_meta("dice_" + did, did)
	if m.is_empty():
		return d
	if String(m.get("name", "")).strip_edges() != "":
		d["title"] = String(m["name"]).strip_edges()
	if m.has("scale") and float(m["scale"]) > 0.1:
		d["scale"] = clampf(float(m["scale"]), 0.4, 2.5)
	if String(m.get("primary_color", "")).strip_edges() != "":
		d["base_color"] = String(m["primary_color"]).strip_edges()
	if String(m.get("dot_color", "")).strip_edges() != "":
		d["pip_color"] = String(m["dot_color"]).strip_edges()
	if m.has("metallic"):
		d["metallic"] = clampf(float(m["metallic"]), 0.0, 1.0)
	if m.has("roughness"):
		d["roughness"] = clampf(float(m["roughness"]), 0.0, 1.0)
	if m.has("emission_energy"):
		d["emission_energy"] = clampf(float(m["emission_energy"]), 0.0, 3.0)
	return d

static func _apply_flag_meta(d: Dictionary, fid: String) -> Dictionary:
	var m: Dictionary = _get_live_meta("flag_" + fid, fid)
	if m.is_empty():
		return d
	if String(m.get("name", "")).strip_edges() != "":
		d["title"] = String(m["name"]).strip_edges()
	if m.has("scale") and float(m["scale"]) > 0.1:
		d["scale"] = clampf(float(m["scale"]), 0.4, 2.5)
	if m.has("pole_height") and float(m["pole_height"]) > 0.2:
		d["pole_height"] = clampf(float(m["pole_height"]), 0.5, 4.0)
	if m.has("flag_width") and float(m["flag_width"]) > 0.2:
		d["flag_width"] = clampf(float(m["flag_width"]), 0.5, 3.0)
	if String(m.get("tint_color", "")).strip_edges() != "":
		d["accent_color"] = String(m["tint_color"]).strip_edges()
	return d

static func load_board(board_id: String) -> Dictionary:
	var bid: String = board_id.strip_edges().to_lower()
	if bid == "":
		bid = DEFAULT_BOARD_ID
	# Prioritas 1: DLC override di user://dlc/ludo/<id>.json
	var dlc_path: String = "%s/%s.json" % [DLC_DIR, bid]
	var data: Dictionary = _read_json_file(dlc_path)
	if data.is_empty():
		# Prioritas 2: Built-in di res://modes/ludo/boards/<id>.json
		var built_path: String = "%s/%s.json" % [BUILTIN_DIR, bid]
		data = _read_json_file(built_path)
	if data.is_empty() and bid != DEFAULT_BOARD_ID:
		data = _read_json_file("%s/%s.json" % [BUILTIN_DIR, DEFAULT_BOARD_ID])
	if data.is_empty():
		return _fallback_def(bid)
	data["id"] = String(data.get("id", bid))
	return _apply_board_meta(data, bid)

static func _read_exact_board_json(board_id: String) -> Dictionary:
	var bid: String = board_id.strip_edges().to_lower()
	if bid == "":
		return {}
	var data: Dictionary = _read_json_file("%s/%s.json" % [DLC_DIR, bid])
	if data.is_empty():
		data = _read_json_file("%s/%s.json" % [BUILTIN_DIR, bid])
	return data

static func get_board_title(board_id: String) -> String:
	var d: Dictionary = _read_exact_board_json(board_id)
	var ttl: String = String(d.get("title", "")).strip_edges()
	if ttl != "":
		return ttl
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_package"):
		var pkg: Dictionary = dlc.call("get_package", board_id) as Dictionary
		var pt: String = String(pkg.get("title", "")).strip_edges()
		if pt != "":
			return pt
	return board_id.replace("_", " ").capitalize()

static func get_board_subtitle(board_id: String) -> String:
	var d: Dictionary = _read_exact_board_json(board_id)
	var sub: String = String(d.get("subtitle", "")).strip_edges()
	if sub != "":
		return sub
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_package"):
		var pkg: Dictionary = dlc.call("get_package", board_id) as Dictionary
		var desc: String = String(pkg.get("description", "")).strip_edges()
		if desc != "":
			return desc
	return "Arena papan Ludo 3D modular"

static func get_thumb_texture(board_id: String) -> Texture2D:
	var bid: String = board_id.strip_edges().to_lower()
	var custom_poster: String = "res://assets/ludo/poster_%s.jpg" % bid
	if ResourceLoader.exists(custom_poster):
		return load(custom_poster) as Texture2D
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_thumb_texture"):
		var tex: Texture2D = dlc.call("get_thumb_texture", bid) as Texture2D
		if tex != null:
			return tex
	var bg_fallback: String = "res://assets/ludo/bg_%s.jpg" % bid
	if ResourceLoader.exists(bg_fallback):
		return load(bg_fallback) as Texture2D
	if ResourceLoader.exists("res://assets/modes/poster_ludo.jpg"):
		return load("res://assets/modes/poster_ludo.jpg") as Texture2D
	return null

static func get_lock_info(board_id: String) -> Dictionary:
	var bid: String = board_id.strip_edges().to_lower()
	if not is_dlc_board(bid):
		if PlayerProfile.is_board_unlocked(bid):
			return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "min_level": 1, "cost_vp": 0, "can_buy": false, "buy_id": ""}
		var rc: Node = _get_singleton("RankingClient")
		if rc != null and rc.has_method("is_cosmetic_owned") and (bool(rc.call("is_cosmetic_owned", "board_" + bid)) or bool(rc.call("is_cosmetic_owned", "dlc_board_" + bid))):
			return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "min_level": 1, "cost_vp": 0, "can_buy": false, "buy_id": ""}
		# Cek override kunci/buka dari Admin Panel (server DLC: `board_<id>` atau `<id>`)
		var dlc_ov: Node = _get_singleton("DlcManager")
		if dlc_ov != null and dlc_ov.has_method("get_package") and dlc_ov.has_method("get_lock_info"):
			for cand_id in ["board_" + bid, bid]:
				var ov_pkg: Dictionary = dlc_ov.call("get_package", cand_id) as Dictionary
				if not ov_pkg.is_empty():
					var ov_info: Dictionary = (dlc_ov.call("get_lock_info", cand_id) as Dictionary).duplicate()
					ov_info["buy_id"] = "dlc_" + cand_id
					return ov_info
		if not BUILTIN_UNLOCK_RULES.has(bid):
			return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "min_level": 1, "cost_vp": 0, "can_buy": false, "buy_id": ""}
		var rule: Dictionary = BUILTIN_UNLOCK_RULES[bid] as Dictionary
		var req_lv: int = int(rule.get("min_level", 1))
		var cost_vp: int = int(rule.get("cost_vp", 0))
		var cur_lv: int = PlayerProfile.level()
		if cur_lv >= req_lv:
			return {"unlocked": true, "unlock_type": "hybrid", "badge": "", "hint": "", "min_level": req_lv, "cost_vp": 0, "can_buy": false, "buy_id": ""}
		return {
			"unlocked": false,
			"unlock_type": "hybrid",
			"badge": "🔒 Lv.%d · %d VP" % [req_lv, cost_vp],
			"hint": Loc.f("ludo.lock_hint_hybrid", [req_lv, cur_lv, cost_vp], "Gratis di Lv.%d (sekarang Lv.%d) atau buka cepat %d VP!"),
			"min_level": req_lv,
			"cost_vp": cost_vp,
			"can_buy": cost_vp > 0,
			"buy_id": "board_" + bid,
		}
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_lock_info"):
		var info: Dictionary = (dlc.call("get_lock_info", bid) as Dictionary).duplicate()
		info["buy_id"] = "dlc_" + bid
		return info
	return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}

static func _fallback_def(bid: String) -> Dictionary:
	return {
		"id": bid,
		"title": "Cyber Sky Island",
		"subtitle": "Panggung langit futuristik 3D Ludo",
		"version": 1,
		"environment": {
			"sky_top": "#1c6ee8",
			"sky_horizon": "#7ad0ff",
			"ground_bottom": "#19386b",
			"ambient_color": "#b8dcff",
			"ambient_energy": 0.34,
			"sun_color": "#fff8e8",
			"sun_energy": 0.62,
			"fog_color": "#6ec2ff",
			"fog_density": 0.0022,
			"lut_preset": "cinematic_day",
		},
		"board": {
			"frame_color": "#1a2848",
			"trim_color": "#28dcff",
			"tile_color": "#eef4ff",
			"tile_alt_color": "#d5e4fa",
			"star_color": "#ffd84d",
			"center_color": "#1b3466",
			"crown_color": "#ffc824",
			"tile_height": 0.24,
			"glow_intensity": 1.2,
			"tile_style": "futuristic",
			"yard_elevation": 0.42,
			"center_style": "blackhole",
			"lounge_enabled": true,
			"team_colors": ["#e62e3d", "#2478ff", "#24c25e", "#f7be1c"],
		},
		"rules": {
			"bonus_on_six": true,
			"bonus_on_capture": true,
			"safe_stars": [0, 8, 13, 21, 26, 34, 39, 47],
		},
		"props": [],
	}


# ---------------------------------------------------------------- KATALOG SKIN DADU 3D (BAWAAN + DLC TEXTURE)
static func list_dice_ids() -> Array:
	var out: Array = []
	var seen: Dictionary = {}

	# 1. Prioritaskan Dadu DLC terbaru dari server (termasuk buatan Dadu Editor Studio) agar langsung tampil di halaman 1
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_packages"):
		var pkgs: Array = dlc.call("get_packages") as Array
		for p_var in pkgs:
			if p_var is Dictionary:
				var pkg: Dictionary = p_var as Dictionary
				if int(pkg.get("active", 1)) != 1:
					continue
				if String(pkg.get("kind", "")).strip_edges().to_lower() == "dice":
					var pid: String = String(pkg.get("id", "")).strip_edges().to_lower()
					if pid != "" and not BUILTIN_DICE.has(pid) and not seen.has(pid):
						seen[pid] = true
						out.append(pid)

	# 2. Dadu DLC yang sudah terunduh lokal di user://dlc/dice/ (offline fallback)
	var da := DirAccess.open(DLC_DICE_DIR)
	if da != null:
		var extra: Array = []
		for fn in da.get_files():
			var f: String = String(fn)
			var base: String = f.get_basename().strip_edges().to_lower()
			var ext: String = f.get_extension().to_lower()
			if base != "" and ext in ["img", "png", "jpg", "jpeg", "webp", "json"] and not BUILTIN_DICE.has(base) and not seen.has(base):
				seen[base] = true
				extra.append(base)
		extra.sort()
		for eid in extra:
			out.append(eid)

	# 3. Dadu Core bawaan
	for did in BUILTIN_DICE_ORDER:
		var s: String = String(did)
		if not seen.has(s):
			seen[s] = true
			out.append(s)

	return out

static func is_dlc_dice(dice_id: String) -> bool:
	var did: String = dice_id.strip_edges().to_lower()
	return not BUILTIN_DICE.has(did)

static func get_dice_title(dice_id: String) -> String:
	var did: String = dice_id.strip_edges().to_lower()
	if BUILTIN_DICE.has(did):
		return String((BUILTIN_DICE[did] as Dictionary).get("title", did.capitalize()))
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_package"):
		var pkg: Dictionary = dlc.call("get_package", did) as Dictionary
		var pt: String = String(pkg.get("title", "")).strip_edges()
		if pt != "":
			return pt
	var jd: Dictionary = _read_json_file("%s/%s.json" % [DLC_DICE_DIR, did])
	if jd.is_empty():
		jd = _read_json_file("%s/%s.img" % [DLC_DICE_DIR, did])
	var jt: String = String(jd.get("title", "")).strip_edges()
	if jt != "":
		return jt
	return did.replace("_", " ").capitalize()

static func get_dice_thumb_texture(dice_id: String) -> Texture2D:
	var did: String = dice_id.strip_edges().to_lower()
	if DICE_LEGACY_ALIASES.has(did):
		did = String(DICE_LEGACY_ALIASES[did])
	if BUILTIN_DICE.has(did):
		var tp: String = String((BUILTIN_DICE[did] as Dictionary).get("thumb", ""))
		if tp != "" and ResourceLoader.exists(tp):
			return load(tp) as Texture2D
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null:
		if dlc.has_method("get_thumb_texture"):
			var dt: Texture2D = dlc.call("get_thumb_texture", did) as Texture2D
			if dt != null:
				return dt
		if dlc.has_method("get_thumb_path"):
			var dtp: String = String(dlc.call("get_thumb_path", did))
			if dtp != "" and FileAccess.file_exists(dtp):
				return load_image_texture_from_file(dtp)
	for ext in ["img", "png", "jpg", "jpeg", "webp"]:
		var fp: String = "%s/%s.%s" % [DLC_DICE_DIR, did, ext]
		var ftex: Texture2D = load_image_texture_from_file(fp)
		if ftex != null:
			return ftex
	return null

static func get_dice_lock_info(dice_id: String) -> Dictionary:
	var did: String = dice_id.strip_edges().to_lower()
	if DICE_LEGACY_ALIASES.has(did):
		did = String(DICE_LEGACY_ALIASES[did])
	if not is_dlc_dice(did):
		# Cek override kunci/buka dari Admin Panel (server DLC: `dice_<id>` atau `<id>`)
		var dlc_ov: Node = _get_singleton("DlcManager")
		if dlc_ov != null and dlc_ov.has_method("get_package") and dlc_ov.has_method("get_lock_info"):
			for cand_id in ["dice_" + did, did]:
				var ov_pkg: Dictionary = dlc_ov.call("get_package", cand_id) as Dictionary
				if not ov_pkg.is_empty():
					var ov_info: Dictionary = (dlc_ov.call("get_lock_info", cand_id) as Dictionary).duplicate()
					ov_info["buy_id"] = "dlc_" + cand_id
					return ov_info
		# Default semua skin dadu bawaan FREE/terbuka (bisa dikunci kapan saja lewat Admin Panel)
		return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "min_rp": 0, "can_buy": false, "buy_id": ""}
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_lock_info"):
		var info: Dictionary = (dlc.call("get_lock_info", did) as Dictionary).duplicate()
		info["buy_id"] = "dlc_" + did
		return info
	return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "min_rp": 0, "can_buy": false, "buy_id": ""}

static func load_image_texture_from_file(path: String) -> Texture2D:
	if path == "" or not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var buf: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	if buf.size() < 8:
		return null
	var img := Image.new()
	var err: int = ERR_FILE_UNRECOGNIZED
	if buf[0] == 0x89 and buf[1] == 0x50 and buf[2] == 0x4E and buf[3] == 0x47:
		err = img.load_png_from_buffer(buf)
	elif buf[0] == 0xFF and buf[1] == 0xD8:
		err = img.load_jpg_from_buffer(buf)
	elif buf.size() >= 12 and buf[0] == 0x52 and buf[1] == 0x49 and buf[2] == 0x46 and buf[3] == 0x46 and buf[8] == 0x57 and buf[9] == 0x45 and buf[10] == 0x42 and buf[11] == 0x50:
		err = img.load_webp_from_buffer(buf)
	if err != OK:
		return null
	return ImageTexture.create_from_image(img)

static func _resolve_dice_texture(tex_val: Variant) -> Texture2D:
	if tex_val is Texture2D:
		return tex_val as Texture2D
	if tex_val is String:
		var tp: String = String(tex_val).strip_edges()
		if tp == "":
			return null
		if tp.begins_with("res://"):
			if ResourceLoader.exists(tp):
				return load(tp) as Texture2D
			return null
		var tex: Texture2D = load_image_texture_from_file(tp)
		if tex != null:
			return tex
		if not tp.begins_with("user://") and not tp.begins_with("/"):
			return load_image_texture_from_file("%s/%s" % [DLC_DICE_DIR, tp])
		return null
	return null

static func load_dice_def(dice_id: String) -> Dictionary:
	var did: String = dice_id.strip_edges().to_lower()
	if did == "":
		did = DEFAULT_DICE_ID
	if DICE_LEGACY_ALIASES.has(did):
		did = String(DICE_LEGACY_ALIASES[did])
	if BUILTIN_DICE.has(did):
		var cp: Dictionary = (BUILTIN_DICE[did] as Dictionary).duplicate(true)
		cp["id"] = did
		if cp.has("texture") and cp["texture"] is String:
			var core_tex: Texture2D = _resolve_dice_texture(cp["texture"])
			if core_tex != null:
				cp["texture"] = core_tex
			else:
				cp.erase("texture")
		return _apply_dice_meta(cp, did)

	# Cek file JSON config di user://dlc/dice/<id>.json (atau fallback <id>.img dari URL proxy)
	var jd: Dictionary = _read_json_file("%s/%s.json" % [DLC_DICE_DIR, did])
	if jd.is_empty():
		jd = _read_json_file("%s/%s.img" % [DLC_DICE_DIR, did])
	if not jd.is_empty():
		jd["id"] = did
		if jd.has("texture"):
			var resolved_tex: Texture2D = _resolve_dice_texture(jd["texture"])
			if resolved_tex != null:
				jd["texture"] = resolved_tex
			else:
				jd.erase("texture")
		if not jd.has("texture"):
			for ext in ["img", "png", "jpg", "jpeg", "webp"]:
				var tp: String = "%s/%s.%s" % [DLC_DICE_DIR, did, ext]
				var tex: Texture2D = load_image_texture_from_file(tp)
				if tex != null:
					jd["texture"] = tex
					break
		return jd

	# Cek file gambar tekstur langsung (hasil unduhan DlcManager kind="dice" ke .img/.png/.jpg/.webp)
	for ext in ["img", "png", "jpg", "jpeg", "webp"]:
		var ip: String = "%s/%s.%s" % [DLC_DICE_DIR, did, ext]
		var tex: Texture2D = load_image_texture_from_file(ip)
		if tex != null:
			var tsz: Vector2 = tex.get_size()
			var is_atlas_tex: bool = tsz.y > 1.0 and (tsz.x / tsz.y) >= 1.32
			return _apply_dice_meta({
				"id": did,
				"title": get_dice_title(did),
				"atlas": is_atlas_tex,
				"base_color": "#ffffff",
				"pip_color": "#111b36",
				"metallic": 0.18,
				"roughness": 0.24,
				"emission_energy": 0.08,
				"pip_emission": 0.30,
				"show_pips": true,
				"texture": tex,
			}, did)

	var fb: Dictionary = (BUILTIN_DICE[DEFAULT_DICE_ID] as Dictionary).duplicate(true)
	fb["id"] = DEFAULT_DICE_ID
	return fb


# ---------------------------------------------------------------- KATALOG BENDERA MARKAS 3D (BAWAAN + DLC + BATTLE PASS)
static func list_flag_ids() -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for fid in BUILTIN_FLAG_ORDER:
		var s: String = String(fid)
		seen[s] = true
		out.append(s)

	var da := DirAccess.open(DLC_FLAG_DIR)
	if da != null:
		var extra: Array = []
		for fn in da.get_files():
			var f: String = String(fn)
			var base: String = f.get_basename().strip_edges().to_lower()
			var ext: String = f.get_extension().to_lower()
			if base != "" and ext in ["img", "png", "jpg", "jpeg", "webp", "json"] and not seen.has(base):
				seen[base] = true
				extra.append(base)
		extra.sort()
		for eid in extra:
			out.append(eid)

	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_packages"):
		var pkgs: Array = dlc.call("get_packages") as Array
		for p_var in pkgs:
			if p_var is Dictionary:
				var pkg: Dictionary = p_var as Dictionary
				if String(pkg.get("kind", "")).strip_edges().to_lower() == "flag":
					var pid: String = String(pkg.get("id", "")).strip_edges().to_lower()
					if pid != "" and not seen.has(pid):
						seen[pid] = true
						out.append(pid)
	return out

static func is_dlc_flag(flag_id: String) -> bool:
	var fid: String = flag_id.strip_edges().to_lower()
	return not BUILTIN_FLAGS.has(fid)

static func get_flag_title(flag_id: String) -> String:
	var fid: String = flag_id.strip_edges().to_lower()
	if BUILTIN_FLAGS.has(fid):
		return String((BUILTIN_FLAGS[fid] as Dictionary).get("title", fid.capitalize()))
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_package"):
		var pkg: Dictionary = dlc.call("get_package", fid) as Dictionary
		var pt: String = String(pkg.get("title", "")).strip_edges()
		if pt != "":
			return pt
	var jd: Dictionary = _read_json_file("%s/%s.json" % [DLC_FLAG_DIR, fid])
	if jd.is_empty():
		jd = _read_json_file("%s/%s.img" % [DLC_FLAG_DIR, fid])
	var jt: String = String(jd.get("title", "")).strip_edges()
	if jt != "":
		return jt
	return fid.replace("_", " ").capitalize()

static func get_flag_lock_info(flag_id: String) -> Dictionary:
	var fid: String = flag_id.strip_edges().to_lower()
	if not is_dlc_flag(fid):
		# Cek override kunci/buka dari Admin Panel (server DLC: `flag_<id>` atau `<id>`)
		var dlc_ov: Node = _get_singleton("DlcManager")
		if dlc_ov != null and dlc_ov.has_method("get_package") and dlc_ov.has_method("get_lock_info"):
			for cand_id in ["flag_" + fid, fid]:
				var ov_pkg: Dictionary = dlc_ov.call("get_package", cand_id) as Dictionary
				if not ov_pkg.is_empty():
					var ov_info: Dictionary = (dlc_ov.call("get_lock_info", cand_id) as Dictionary).duplicate()
					ov_info["buy_id"] = "dlc_" + cand_id
					return ov_info
		return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_lock_info"):
		var info: Dictionary = (dlc.call("get_lock_info", fid) as Dictionary).duplicate()
		info["buy_id"] = "dlc_" + fid
		return info
	return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}

static func _resolve_flag_texture(tex_val: Variant) -> Texture2D:
	if tex_val is Texture2D:
		return tex_val as Texture2D
	if tex_val is String:
		var tp: String = String(tex_val).strip_edges()
		if tp == "":
			return null
		if tp.begins_with("res://"):
			if ResourceLoader.exists(tp):
				return load(tp) as Texture2D
			return null
		var tex: Texture2D = load_image_texture_from_file(tp)
		if tex != null:
			return tex
		if not tp.begins_with("user://") and not tp.begins_with("/"):
			return load_image_texture_from_file("%s/%s" % [DLC_FLAG_DIR, tp])
		return null
	return null

static func load_flag_def(flag_id: String) -> Dictionary:
	var fid: String = flag_id.strip_edges().to_lower()
	if fid == "":
		fid = DEFAULT_FLAG_ID
	if BUILTIN_FLAGS.has(fid):
		var cp: Dictionary = (BUILTIN_FLAGS[fid] as Dictionary).duplicate(true)
		cp["id"] = fid
		var tpath: String = String(cp.get("texture_path", "")).strip_edges()
		if tpath != "" and ResourceLoader.exists(tpath):
			var tex_b: Texture2D = load(tpath) as Texture2D
			if tex_b != null:
				cp["texture"] = tex_b
		return _apply_flag_meta(cp, fid)

	var jd: Dictionary = _read_json_file("%s/%s.json" % [DLC_FLAG_DIR, fid])
	if jd.is_empty():
		jd = _read_json_file("%s/%s.img" % [DLC_FLAG_DIR, fid])
	if not jd.is_empty():
		jd["id"] = fid
		if jd.has("texture"):
			var resolved_tex: Texture2D = _resolve_flag_texture(jd["texture"])
			if resolved_tex != null:
				jd["texture"] = resolved_tex
			else:
				jd.erase("texture")
		if not jd.has("texture"):
			for ext in ["img", "png", "jpg", "jpeg", "webp"]:
				var tp: String = "%s/%s.%s" % [DLC_FLAG_DIR, fid, ext]
				var tex: Texture2D = load_image_texture_from_file(tp)
				if tex != null:
					jd["texture"] = tex
					break
		return jd

	for ext in ["img", "png", "jpg", "jpeg", "webp"]:
		var ip: String = "%s/%s.%s" % [DLC_FLAG_DIR, fid, ext]
		var tex: Texture2D = load_image_texture_from_file(ip)
		if tex != null:
			return {
				"id": fid,
				"title": get_flag_title(fid),
				"pattern": "custom",
				"pole_color": "#ffd236",
				"accent_color": "#ffffff",
				"emission_energy": 0.16,
				"tint_with_team": false,
				"texture": tex,
			}

	var fb: Dictionary = (BUILTIN_FLAGS[DEFAULT_FLAG_ID] as Dictionary).duplicate(true)
	fb["id"] = DEFAULT_FLAG_ID
	return fb


# ---------------------------------------------------------------- LOADER BACKGROUND PEMANDANGAN (LOKAL + DLC)
static func get_backdrop_cache_path(board_id: String) -> String:
	var bid: String = board_id.strip_edges().to_lower()
	if bid == "":
		bid = DEFAULT_BOARD_ID
	return "%s/%s_bg.img" % [DLC_DIR, bid]

static func resolve_backdrop_texture(board_id: String, board_def: Dictionary) -> Texture2D:
	var bid: String = board_id.strip_edges().to_lower()
	# 1. Prioritas DLC cache lokal di user://dlc/ludo/<id>_bg.{img,jpg,jpeg,png,webp}
	for ext in ["img", "jpg", "jpeg", "png", "webp"]:
		var cp: String = "%s/%s_bg.%s" % [DLC_DIR, bid, ext]
		var t_dlc: Texture2D = load_image_texture_from_file(cp)
		if t_dlc != null:
			return t_dlc

	# 2. Path tekstur dari JSON (res://... atau user://...)
	var bd: Dictionary = board_def.get("backdrop", {}) as Dictionary
	var tpath: String = String(bd.get("texture", "")).strip_edges()
	if tpath == "":
		tpath = String(board_def.get("backdrop_texture", "")).strip_edges()
	if tpath != "":
		if tpath.begins_with("res://"):
			if ResourceLoader.exists(tpath):
				return load(tpath) as Texture2D
		else:
			var t_usr: Texture2D = load_image_texture_from_file(tpath)
			if t_usr != null:
				return t_usr
	return null
