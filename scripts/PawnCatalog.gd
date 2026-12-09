extends RefCounted
# PawnCatalog.gd — Katalog Karakter Pion 3D (.glb) Hybrid: Core Bawaan + Global DLC (kind="pawn").
# Memuat res://assets/pawns/*.glb & user://dlc/pawns/*.glb secara dinamis via GLTFDocument + cache.

const DEFAULT_PAWN_ID: String = "classic_buddy"

const CORE_PAWNS: Array = [
	{
		"id": "classic_buddy",
		"name": "Buddy Klasik",
		"desc": "Pion 3D klasik bawaan dengan gaya ikonik 3D Ludo.",
		"rarity": "COMMON",
		"source": "core",
		"glb_path": "res://assets/models/buddy.glb",
		"thumb_path": "res://assets/avatars/av_04.png",
		"scale": 0.45,
		"rot_y": PI,
		"is_buddy": true,
	},
	{
		"id": "raja_dadu",
		"name": "Raja Dadu",
		"desc": "Pion kerajaan bermahkota emas dengan dadu neon biru.",
		"rarity": "RARE",
		"source": "core",
		"glb_path": "res://assets/pawns/raja_dadu.glb",
		"thumb_path": "res://assets/avatars/av_01.png",
		"scale": 0.90,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "ksatria_merah",
		"name": "Ksatria Cyber",
		"desc": "Pion ksatria berhelm futuristik dengan visor neon cyan.",
		"rarity": "RARE",
		"source": "core",
		"glb_path": "res://assets/pawns/ksatria_merah.glb",
		"thumb_path": "res://assets/avatars/av_02.png",
		"scale": 0.88,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "ninja_hijau",
		"name": "Ninja Bintang",
		"desc": "Pion shinobi lincah berikat kepala & lencana bintang emas.",
		"rarity": "RARE",
		"source": "core",
		"glb_path": "res://assets/pawns/ninja_hijau.glb",
		"thumb_path": "res://assets/avatars/av_03.png",
		"scale": 0.92,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "penyihir_dadu",
		"name": "Penyihir Dadu",
		"desc": "Pion penyihir bertopi neon dengan dadu melayang.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/penyihir_dadu.glb",
		"thumb_path": "res://assets/avatars/av_06.png",
		"scale": 0.80,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "pion_mecha",
		"name": "Pion Mecha",
		"desc": "Pion robot futuristik berlapis putih mutiara & antena LED.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/pion_mecha.glb",
		"thumb_path": "res://assets/avatars/av_10.png",
		"scale": 0.98,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "kapten_biru",
		"name": "Kapten Biru",
		"desc": "Pion kapten berkacamata aviator neon & lencana petir.",
		"rarity": "RARE",
		"source": "core",
		"glb_path": "res://assets/pawns/kapten_biru.glb",
		"thumb_path": "res://assets/avatars/av_38.png",
		"scale": 0.94,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "bintang_kuning",
		"name": "Bintang Surya",
		"desc": "Pion keren berkacamata neon & headphone bintang emas.",
		"rarity": "RARE",
		"source": "core",
		"glb_path": "res://assets/pawns/bintang_kuning.glb",
		"thumb_path": "res://assets/avatars/av_05.png",
		"scale": 0.95,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "samurai_api",
		"name": "Samurai Api",
		"desc": "Pion samurai berhelm kabuto tanduk emas & crest dadu.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/samurai_api.glb",
		"thumb_path": "res://assets/avatars/av_12.png",
		"scale": 0.92,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "astronot_ludo",
		"name": "Astronot Ludo",
		"desc": "Pion penjelajah angkasa berhelm antariksa & dadu mengorbit.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/astronot_ludo.glb",
		"thumb_path": "res://assets/avatars/av_18.png",
		"scale": 0.86,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "kitsune_cyber",
		"name": "Kitsune Cyber",
		"desc": "Pion rubah futuristik bertelinga neon magenta berkilau.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/kitsune_cyber.glb",
		"thumb_path": "res://assets/avatars/av_27.png",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "panda_cyber",
		"name": "Panda Cyber",
		"desc": "Pion panda imut bertelinga bulat & headset esports cyan.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/panda_cyber.glb",
		"thumb_path": "res://assets/avatars/av_40.png",
		"scale": 0.98,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "naga_kosmik",
		"name": "Naga Kosmik",
		"desc": "Pion ksatria naga bertanduk emas & zirah kosmik.",
		"rarity": "LEGEND",
		"source": "core",
		"glb_path": "res://assets/pawns/naga_kosmik.glb",
		"thumb_path": "res://assets/avatars/av_43.png",
		"scale": 0.86,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "malaikat_langit",
		"name": "Malaikat Langit",
		"desc": "Pion penjaga langit ber-halo emas & sayap mutiara.",
		"rarity": "LEGEND",
		"source": "core",
		"glb_path": "res://assets/pawns/malaikat_langit.glb",
		"thumb_path": "res://assets/avatars/av_48.png",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "karakter",
		"name": "Penjaga Candi",
		"desc": "Pion chibi bermahkota candi emas, selempang, dan lentera dadu.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/karakter.glb",
		"thumb_path": "res://assets/avatars/av_07.png",
		"scale": 1.12,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "ondel_mini",
		"name": "Ondel Mini",
		"desc": "Pion kepala besar bertopi bunga, gaya ondel-ondel.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/ondel_mini.glb",
		"thumb_path": "res://assets/avatars/av_16.png",
		"scale": 1.15,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "garuda_emas",
		"name": "Garuda Emas",
		"desc": "Ksatria Garuda Nusantara bermahkota emas dengan sayap berlapis dan inti dada bercahaya.",
		"rarity": "LEGEND",
		"source": "core",
		"glb_path": "res://assets/pawns/garuda_emas.glb",
		"thumb_path": "res://assets/avatars/av_11.png",
		"scale": 0.93,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "gatotkaca_cyber",
		"name": "Gatotkaca Cyber",
		"desc": "Gatotkaca futuristik berhelm sayap emas, bintang dada neon, jubah armor, dan bilah energi.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/gatotkaca_cyber.glb",
		"thumb_path": "res://assets/avatars/av_08.png",
		"scale": 1.02,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "barong_neon",
		"name": "Barong Neon",
		"desc": "Penjaga Barong Bali bertanduk emas, surai berlapis, dan permata dahi bercahaya.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/barong_neon.glb",
		"thumb_path": "res://assets/avatars/av_13.png",
		"scale": 1.07,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "ratu_mahkota",
		"name": "Ratu Mahkota",
		"desc": "Ratu kerajaan 3D Ludo bergaun elegan, mahkota tiga puncak, dan tongkat kristal bercahaya.",
		"rarity": "RARE",
		"source": "core",
		"glb_path": "res://assets/pawns/ratu_mahkota.glb",
		"thumb_path": "res://assets/avatars/av_14.png",
		"scale": 1.07,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "buddy_barong",
		"name": "Buddy Barong",
		"desc": "Buddy chibi bertopeng Barong Bali gemoy dengan surai berlapis, taring mungil, dan tanduk emas.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/buddy_barong.glb",
		"thumb_path": "res://assets/avatars/av_15.png",
		"scale": 1.02,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "buddy_celengan",
		"name": "Buddy Celengan",
		"desc": "Buddy celengan gemoy berkuping lucu dengan moncong pink dan koin emas menyembul di kepala.",
		"rarity": "RARE",
		"source": "core",
		"glb_path": "res://assets/pawns/buddy_celengan.glb",
		"thumb_path": "res://assets/avatars/av_46.png",
		"scale": 1.02,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "buddy_salju",
		"name": "Buddy Salju",
		"desc": "Buddy manusia salju imut dengan syal warna tim, hidung wortel, tangan ranting, dan topi sulap.",
		"rarity": "RARE",
		"source": "core",
		"glb_path": "res://assets/pawns/buddy_salju.glb",
		"thumb_path": "res://assets/avatars/av_17.png",
		"scale": 0.86,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "arjuna_panah",
		"name": "Arjuna Panah",
		"desc": "Pemanah legendaris Nusantara bergelung emas dengan busur energi bercahaya.",
		"rarity": "LEGEND",
		"source": "core",
		"glb_path": "res://assets/pawns/arjuna_panah.glb",
		"thumb_path": "res://assets/avatars/av_32.png",
		"scale": 1.07,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "bima_gada",
		"name": "Bima Gada",
		"desc": "Ksatria gagah bermahkota sabit emas dengan gada raksasa pemecah arena.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/bima_gada.glb",
		"thumb_path": "res://assets/avatars/av_36.png",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "patih_gajah",
		"name": "Patih Gajah",
		"desc": "Panglima Nusantara bermahkota Majapahit, perisai bundar, dan keris emas.",
		"rarity": "LEGEND",
		"source": "core",
		"glb_path": "res://assets/pawns/patih_gajah.glb",
		"thumb_path": "res://assets/avatars/av_41.png",
		"scale": 1.04,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "rangda_api",
		"name": "Rangda Api",
		"desc": "Sosok mistis bermahkota nyala lava dengan bola api melayang di tangan.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/rangda_api.glb",
		"thumb_path": "res://assets/avatars/av_26.png",
		"scale": 1.04,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "reog_singa",
		"name": "Reog Singa",
		"desc": "Penjaga Reog Nusantara bermahkota kipas merak emas megah bercahaya.",
		"rarity": "LEGEND",
		"source": "core",
		"glb_path": "res://assets/pawns/reog_singa.glb",
		"thumb_path": "res://assets/avatars/av_19.png",
		"scale": 1.00,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "cyber_dj",
		"name": "Cyber DJ",
		"desc": "Musisi futuristik ber-headphone neon ganda dan visor cyan bercahaya.",
		"rarity": "RARE",
		"source": "core",
		"glb_path": "res://assets/pawns/cyber_dj.glb",
		"thumb_path": "res://assets/avatars/av_20.png",
		"scale": 1.06,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "valkyrie_neon",
		"name": "Valkyrie Neon",
		"desc": "Ksatria langit bersayap kristal cyan dengan tombak cahaya panjang.",
		"rarity": "LEGEND",
		"source": "core",
		"glb_path": "res://assets/pawns/valkyrie_neon.glb",
		"thumb_path": "res://assets/avatars/av_22.png",
		"scale": 0.90,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "time_mage",
		"name": "Penjaga Waktu",
		"desc": "Penyihir ruang-waktu berhalo jam emas dan tongkat jam pasir bercahaya.",
		"rarity": "LEGEND",
		"source": "core",
		"glb_path": "res://assets/pawns/time_mage.glb",
		"thumb_path": "res://assets/avatars/av_24.png",
		"scale": 1.07,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "frost_king",
		"name": "Raja Es",
		"desc": "Penguasa salju bermahkota kristal es lima puncak dan tongkat beku.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/frost_king.glb",
		"thumb_path": "res://assets/avatars/av_25.png",
		"scale": 1.07,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "pirate_gold",
		"name": "Kapten Bajak",
		"desc": "Kapten bajak laut bertopi tricorn emas dan pedang lengkung tajam.",
		"rarity": "RARE",
		"source": "core",
		"glb_path": "res://assets/pawns/pirate_gold.glb",
		"thumb_path": "res://assets/avatars/av_09.png",
		"scale": 1.07,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "kucing_hoki",
		"name": "Kucing Hoki",
		"desc": "Kucing keberuntungan berlonceng emas pembawa koin hoki bercahaya.",
		"rarity": "RARE",
		"source": "core",
		"glb_path": "res://assets/pawns/kucing_hoki.glb",
		"thumb_path": "res://assets/avatars/av_28.png",
		"scale": 0.98,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "komodo_ksatria",
		"name": "Komodo Ksatria",
		"desc": "Ksatria komodo Nusantara bersisik punggung neon dengan tombak emas.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/komodo_ksatria.glb",
		"thumb_path": "res://assets/avatars/av_29.png",
		"scale": 1.03,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "naga_barongsai",
		"name": "Singa Barongsai",
		"desc": "Barongsai meriah berbulu mutiara, tanduk emas, dan permata dahi neon.",
		"rarity": "LEGEND",
		"source": "core",
		"glb_path": "res://assets/pawns/naga_barongsai.glb",
		"thumb_path": "res://assets/avatars/av_30.png",
		"scale": 1.07,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_pangeran",
		"name": "Pangeran Mahkota",
		"desc": "Chibi pangeran ikonik bermahkota emas permata cyan dengan jubah biru-emas.",
		"rarity": "LEGEND",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_pangeran.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_pangeran.jpg",
		"scale": 1.00,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_robot",
		"name": "Robot Mecha Biru",
		"desc": "Chibi robot putih-biru bervisor gelap dengan mata LED cyan dan antena kembar.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_robot.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_robot.jpg",
		"scale": 1.00,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_astronot",
		"name": "Astronot Langit",
		"desc": "Chibi penjelajah bintang berhelm kaca bulat putih-biru dengan poni pirang.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_astronot.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_astronot.jpg",
		"scale": 1.00,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_penguin",
		"name": "Ksatria Penguin",
		"desc": "Chibi penguin biru-kuning berhelm jambul dan pelindung bahu emas.",
		"rarity": "RARE",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_penguin.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_penguin.jpg",
		"scale": 1.00,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_ondel",
		"name": "Ondel Ceria",
		"desc": "Chibi Betawi ceria berhias kembang kelapa warna-warni dan headphone merah.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_ondel.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_ondel.jpg",
		"scale": 1.00,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_shogun",
		"name": "Shogun Cyber",
		"desc": "Chibi samurai berhelm tanduk V emas besar dengan visor gelap bermata cyan.",
		"rarity": "LEGEND",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_shogun.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_shogun.jpg",
		"scale": 1.00,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_kucing_disko",
		"name": "Kucing Disko",
		"desc": "Chibi kucing poligonal putih metalik bertelinga neon pink dan kalung magenta.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_kucing_disko.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_kucing_disko.jpg",
		"scale": 1.00,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_ninja_beat",
		"name": "Ninja Beat",
		"desc": "Chibi ninja biru ber-headphone futuristik dengan ikat pita oranye di atas kepala.",
		"rarity": "RARE",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_ninja_beat.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_ninja_beat.jpg",
		"scale": 1.00,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_samurai_muda",
		"name": "Samurai Kabuto",
		"desc": "Chibi prajurit berhelm kabuto biru-emas bertanduk bulan sabit dan gulungan kuning.",
		"rarity": "RARE",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_samurai_muda.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_samurai_muda.jpg",
		"scale": 1.00,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_panda_beat",
		"name": "Panda Beat",
		"desc": "Chibi panda putih-hitam menggemaskan berpipi merona dengan headphone biru cyan.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_panda_beat.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_panda_beat.jpg",
		"scale": 1.00,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_malaikat",
		"name": "Malaikat Surga",
		"desc": "Chibi malaikat berjubah putih-emas dengan cincin halo emas melayang dan sayap bulu.",
		"rarity": "LEGEND",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_malaikat.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_malaikat.jpg",
		"scale": 1.00,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "black_peach_americano",
		"name": "Black Peach",
		"desc": "Pion gelas es kopi Black Peach Americano chibi berlapis espresso, sirup peach, buah peach segar, dan sedotan hitam miring.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/black_peach_americano.glb",
		"thumb_path": "res://assets/pawns/thumbs/black_peach_americano.jpg",
		"scale": 1.32,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "ksatria_cahaya",
		"name": "Ksatria Cahaya",
		"desc": "Ksatria chibi paladin berhelm putih-biru jambul emas, visor mata cyan menyala, zirah emas, dan pedang cahaya energi.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/ksatria_cahaya.glb",
		"thumb_path": "res://assets/pawns/thumbs/ksatria_cahaya.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "redick",
		"name": "redDIck",
		"desc": "Pion 3D Crimson Dice Warrior redDIck berzirah futuristik dominan warna tim.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/redick.glb",
		"thumb_path": "res://assets/pawns/thumbs/redick.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "dark_gloss",
		"name": "DarkGloss",
		"desc": "Pion 3D DarkGloss obsidian cyber mengilap dengan aksen warna tim.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/dark_gloss.glb",
		"thumb_path": "res://assets/pawns/thumbs/dark_gloss.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "rahwana",
		"name": "Rahwana",
		"desc": "Pion chibi Prabu Rahwana Raja Alengka bermahkota agung Dasamuka, jubah kebesaran, dan gada Candrasa.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/rahwana.glb",
		"thumb_path": "res://assets/pawns/thumbs/rahwana.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "shinta_ratu_alengka",
		"name": "Dewi Shinta",
		"desc": "Pion chibi Dewi Shinta Ratu Alengka bermahkota makuta, alas padmasana teratai, dan selendang melayang.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/shinta_ratu_alengka.glb",
		"thumb_path": "res://assets/pawns/thumbs/shinta_ratu_alengka.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "ratu_permata",
		"name": "Ratu Permata",
		"desc": "Ratu kristal 3D bertiara berlian cyan berkilau.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/ratu_permata.glb",
		"thumb_path": "res://assets/pawns/thumbs/ratu_permata.jpg",
		"scale": 0.94,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "bajak_dadu",
		"name": "Bajak Dadu",
		"desc": "Kapten bajak laut 3D bertopi tricorn dan visor neon.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/bajak_dadu.glb",
		"thumb_path": "res://assets/pawns/thumbs/bajak_dadu.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "naga_mungil",
		"name": "Naga Mungil",
		"desc": "Naga chibi gemoy bersayap mungil dengan ekor melingkar dan api kecil di ujung ekor.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/naga_mungil.glb",
		"thumb_path": "res://assets/pawns/thumbs/naga_mungil.jpg",
		"scale": 1.02,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_cleopatra",
		"name": "Cleopatra",
		"desc": "Ratu Mesir kuno chibi bermahkota kobra emas, rambut bob hitam manik emas, dan gaun dominan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_cleopatra.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_cleopatra.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_medusa",
		"name": "Medusa",
		"desc": "Gorgon chibi berambut ular zamrud melingkar, tiara Yunani emas, mata neon menyala, dan zirah dominan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_medusa.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_medusa.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_athena",
		"name": "Athena",
		"desc": "Dewi kebijaksanaan chibi berhelm perang emas jambul warna tim, perisai emas, dan tombak bercahaya.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_athena.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_athena.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_aurora",
		"name": "Putri Aurora",
		"desc": "Penjaga bintang orisinal 3D Ludo berambut rose-gold, jepit bintang kristal, dan gaun aurora dominan warna tim.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_aurora.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_aurora.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_freya",
		"name": "Freya",
		"desc": "Ksatria Nordik chibi berkepang emas, helm sayap perak, kerah bulu salju, dan zirah dominan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_freya.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_freya.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_artemis",
		"name": "Artemis",
		"desc": "Pemanah rembulan chibi berambut perak, tiara bulan sabit, busur cahaya neon, dan gaun dominan warna tim.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_artemis.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_artemis.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_srikandi",
		"name": "Srikandi Panah",
		"desc": "Pemanah Nusantara chibi berkonde emas, busur cahaya neon, dan gaun dominan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_srikandi.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_srikandi.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_dewi_sri",
		"name": "Dewi Sri",
		"desc": "Dewi kesuburan sawah chibi bermahkota bulir padi emas dan gaun dominan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_dewi_sri.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_dewi_sri.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_putri_kencana",
		"name": "Putri Kencana",
		"desc": "Putri keraton chibi berhias melati putih, kipas lipat emas, dan gaun dominan warna tim.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_putri_kencana.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_putri_kencana.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_nyai_samudra",
		"name": "Ratu Samudra",
		"desc": "Penguasa lautan chibi bermahkota karang mutiara emas, selendang ombak, dan gaun dominan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_nyai_samudra.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_nyai_samudra.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_pendekar_mawar",
		"name": "Putri Mawar",
		"desc": "Penjaga taman mawar chibi berhias mawar merah mekar, tongkat mawar emas, dan gaun dominan warna tim.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_pendekar_mawar.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_pendekar_mawar.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_penari_merak",
		"name": "Penari Merak",
		"desc": "Penari anggun chibi bermahkota bulu merak berkilau, sayap selendang, dan gaun dominan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_penari_merak.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_penari_merak.jpg",
		"scale": 0.90,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_idola_bintang",
		"name": "Idola Bintang",
		"desc": "Bintang pop chibi berambut twin-tail jepit bintang emas, mikrofon panggung, dan gaun dominan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_idola_bintang.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_idola_bintang.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_cyber_witch",
		"name": "Penyihir Cyber",
		"desc": "Penyihir futuristik chibi bertopi runcing cyber berpermata, drone mungil, dan mantel dominan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_cyber_witch.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_cyber_witch.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_gamer_girl",
		"name": "Pro Gamer Girl",
		"desc": "Gamer esports chibi ber-headset telinga kucing, ponytail sporty, dan jaket hoodie dominan warna tim.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_gamer_girl.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_gamer_girl.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_astronot_luna",
		"name": "Luna Astronot",
		"desc": "Penjelajah antariksa chibi berhelm putih list emas, lencana bulan sabit, jetpack mini, dan baju astronot warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_astronot_luna.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_astronot_luna.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_dj_aurora",
		"name": "DJ Aurora",
		"desc": "DJ musik chibi ber-headphone studio besar, kacamata visor futuristik, dan jaket bomber dominan warna tim.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_dj_aurora.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_dj_aurora.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_mecha_nova",
		"name": "Mecha Nova",
		"desc": "Pilot mecha chibi berambut twin-bun perak, sirip antena aerodinamis, dan zirah mecha dominan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_mecha_nova.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_mecha_nova.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_putri_sakura",
		"name": "Putri Sakura",
		"desc": "Putri bunga sakura chibi berambut twin-loop jepit sakura emas, pita obi emas, dan kimono dominan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_putri_sakura.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_putri_sakura.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_ratu_es",
		"name": "Ratu Es",
		"desc": "Putri salju chibi berambut bob mint, topi baret bintang perak, kerah bulu salju, dan mantel dominan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_ratu_es.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_ratu_es.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_peri_hutan",
		"name": "Peri Hutan",
		"desc": "Peri hutan chibi bermahkota rangkaian daun bunga, sayap kupu-kupu glossy, dan gaun kelopak dominan warna tim.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_peri_hutan.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_peri_hutan.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_barista_kopi",
		"name": "Barista Kopi",
		"desc": "Barista kafe chibi bertopi & celemek warna tim dengan pin biji kopi emas, memegang gelas es kopi ber-dome lid.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_barista_kopi.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_barista_kopi.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_bajak_putri",
		"name": "Kapten Ruby",
		"desc": "Kapten petualang laut chibi bertopi tricorn berbulu putih, kompas emas, dan mantel kapten dominan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_bajak_putri.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_bajak_putri.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_penyihir_bulan",
		"name": "Penyihir Bulan",
		"desc": "Penyihir rembulan chibi berbando bulan sabit emas, rambut bergelombang malam, dan jubah bintang dominan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_penyihir_bulan.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_penyihir_bulan.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_goth_velvet",
		"name": "Lady Velvet",
		"desc": "Putri gothic Victoria chibi bertopi top-hat mini bermawar merah, rambut hitam bergelombang, dan gaun beludru warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_goth_velvet.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_goth_velvet.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_goth_raven",
		"name": "Ratu Gagak",
		"desc": "Ratu bulu malam chibi bermahkota perak berbulu gagak, kerah jubah tinggi, dan gaun gothic dominan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_goth_raven.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_goth_raven.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_goth_rose",
		"name": "Mawar Kelam",
		"desc": "Gadis gothic mawar chibi berkepang ikal kembar, bando renda bermawar mekar, dan gaun korset dominan warna tim.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_goth_rose.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_goth_rose.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_goth_doll",
		"name": "Boneka Porselen",
		"desc": "Boneka porselen gothic chibi berambut ikal perak, topi bonnet renda besar berpita, dan gaun berlapis warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_goth_doll.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_goth_doll.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_goth_violin",
		"name": "Biola Malam",
		"desc": "Pemain biola gothic chibi bersirkam perak, jas berekor renda, memegang biola mini dan busur perak.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_goth_violin.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_goth_violin.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_goth_lantern",
		"name": "Lentera Senja",
		"desc": "Penjaga lentera gothic chibi bertudung jubah sulam emas dan memegang lentera kuningan antik.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_goth_lantern.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_goth_lantern.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_goth_butterfly",
		"name": "Kupu Malam",
		"desc": "Peri kupu-kupu malam chibi berkonde kembar jepit perak, sayap kupu-kupu beludru, dan gaun renda warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_goth_butterfly.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_goth_butterfly.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_goth_clockwork",
		"name": "Jam Antik",
		"desc": "Gadis gothic steampunk chibi bertopi roda gigi kuningan, jam saku antik di dada, dan jaket renda warna tim.",
		"rarity": "EPIC",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_goth_clockwork.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_goth_clockwork.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_goth_parasol",
		"name": "Payung Renda",
		"desc": "Bangsawan gothic chibi berponi lurus, bando renda perak, membawa payung renda gothic dominan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_goth_parasol.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_goth_parasol.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
	{
		"id": "chibi_goth_amethyst",
		"name": "Putri Kecubung",
		"desc": "Putri kristal gothic chibi bermahkota filigree perak bertatahkan permata kecubung dan gaun kerajaan warna tim.",
		"rarity": "LEGENDARY",
		"source": "core",
		"glb_path": "res://assets/pawns/chibi_goth_amethyst.glb",
		"thumb_path": "res://assets/pawns/thumbs/chibi_goth_amethyst.jpg",
		"scale": 0.96,
		"rot_y": 0.0,
		"is_buddy": false,
	},
]

static var _packed_cache: Dictionary = {}   # path -> PackedScene
static var _thumb_cache: Dictionary = {}    # path -> Texture2D

static func _get_dlc_manager() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("DlcManager")
	return null

static func all_pawns() -> Array:
	# Khusus The Cup Tip universe: hanya menggunakan karakter Buddy The Cup Tip (beda warna per tim)
	var out: Array = []
	if not CORE_PAWNS.is_empty():
		var d: Dictionary = (CORE_PAWNS[0] as Dictionary).duplicate(true)
		d["installed"] = true
		d["unlock_type"] = "free"
		d["unlock_cost"] = 0
		d["unlock_hint"] = ""
		d["locked"] = false
		d["lock_badge"] = ""
		d["can_buy"] = false
		d["offset_y"] = 0.0
		d["scale_override"] = false
		out.append(d)
	return out

static func _all_pawns_legacy_unused() -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	var dlc: Node = _get_dlc_manager()
	for c in CORE_PAWNS:
		var d: Dictionary = (c as Dictionary).duplicate(true)
		var gp_check: String = String(d.get("glb_path", ""))
		if gp_check != "" and not FileAccess.file_exists(gp_check) and not ResourceLoader.exists(gp_check):
			continue
		var cid: String = String(d["id"])
		d["installed"] = true
		d["unlock_type"] = "free"
		d["unlock_cost"] = 0
		d["unlock_hint"] = ""
		d["offset_y"] = 0.0
		d["scale_override"] = false
		if dlc != null and dlc.has_method("get_item_meta"):
			var meta: Dictionary = dlc.call("get_item_meta", "pawn_" + cid) as Dictionary
			if bool(meta.get("hidden", false)):
				continue
			if meta.has("scale") and float(meta["scale"]) > 0.05:
				d["scale"] = clampf(float(meta["scale"]), 0.1, 4.0)
				d["scale_override"] = true
			if meta.has("rot_y_deg"):
				d["rot_y"] = deg_to_rad(float(meta["rot_y_deg"]))
			if meta.has("offset_y"):
				d["offset_y"] = clampf(float(meta["offset_y"]), -2.0, 2.0)
			if String(meta.get("name", "")).strip_edges() != "":
				d["name"] = String(meta["name"]).strip_edges()
			if String(meta.get("rarity", "")).strip_edges() != "":
				d["rarity"] = String(meta["rarity"]).strip_edges().to_upper()
		if dlc != null and dlc.has_method("get_lock_info"):
			var core_pkg: Dictionary = dlc.call("get_package", "pawn_" + cid) as Dictionary
			if not core_pkg.is_empty():
				var li: Dictionary = dlc.call("get_lock_info", "pawn_" + cid) as Dictionary
				d["unlock_type"] = String(core_pkg.get("unlock_type", "free")).strip_edges().to_lower()
				d["unlock_cost"] = maxi(0, int(core_pkg.get("cost_vp", 0)))
				d["unlock_hint"] = String(li.get("hint", ""))
				d["locked"] = not bool(li.get("unlocked", true))
				d["lock_badge"] = String(li.get("badge", ""))
				d["can_buy"] = bool(li.get("can_buy", false))
		out.append(d)
		seen[cid] = true

	if dlc != null:
		var catalog: Array = dlc.get_packages() if dlc.has_method("get_packages") else []
		for item in catalog:
			if not (item is Dictionary):
				continue
			var pk: Dictionary = item as Dictionary
			if String(pk.get("kind", "")).strip_edges().to_lower() != "pawn":
				continue
			var pid: String = String(pk.get("id", "")).strip_edges()
			if pid == "" or seen.has(pid):
				continue
			var inst_path: String = dlc.get_installed_path(pid) if dlc.has_method("get_installed_path") else ""
			var is_inst: bool = (inst_path != "" and FileAccess.file_exists(inst_path))
			var th_path: String = dlc.get_thumb_path(pid) if dlc.has_method("get_thumb_path") else ""
			var utype: String = String(pk.get("unlock_type", "free")).strip_edges().to_lower()
			var ucost: int = maxi(int(pk.get("cost_vp", 0)), int(pk.get("unlock_cost", 0)))
			var lock_info: Dictionary = dlc.get_lock_info(pid) if dlc.has_method("get_lock_info") else {}
			var rar: String = "LEGEND" if utype == "rank" else ("EPIC" if ucost > 0 else "RARE")
			var dmeta: Dictionary = dlc.call("get_item_meta", pid) as Dictionary if dlc.has_method("get_item_meta") else {}
			if bool(dmeta.get("hidden", false)):
				continue
			var has_sc: bool = dmeta.has("scale") and float(dmeta["scale"]) > 0.05
			var d_scale: float = clampf(float(dmeta["scale"]), 0.1, 4.0) if has_sc else 0.96
			var d_roty: float = deg_to_rad(float(dmeta.get("rot_y_deg", 0.0)))
			var d_offy: float = clampf(float(dmeta.get("offset_y", 0.0)), -2.0, 2.0)
			var d_name: String = String(dmeta.get("name", "")).strip_edges()
			if d_name == "":
				d_name = String(pk.get("title", pk.get("name", pid)))
			var d_rar: String = String(dmeta.get("rarity", "")).strip_edges().to_upper()
			if d_rar == "":
				d_rar = rar
			out.append({
				"id": pid,
				"name": d_name,
				"desc": String(pk.get("description", "Skin Pion 3D Global DLC.")),
				"rarity": d_rar,
				"source": "dlc",
				"glb_path": inst_path,
				"thumb_path": th_path,
				"scale": d_scale,
				"scale_override": has_sc,
				"rot_y": d_roty,
				"offset_y": d_offy,
				"is_buddy": false,
				"installed": is_inst,
				"unlock_type": utype,
				"unlock_cost": ucost,
				"unlock_hint": String(lock_info.get("hint", pk.get("unlock_hint", ""))),
				"locked": not bool(lock_info.get("unlocked", true)),
				"lock_badge": String(lock_info.get("badge", "")),
				"can_buy": bool(lock_info.get("can_buy", false)),
				"dlc_pkg": pk,
			})
			seen[pid] = true
	return out

static func get_pawn(pawn_id: String) -> Dictionary:
	return find_pawn(pawn_id)

static func find_pawn(pawn_id: String) -> Dictionary:
	var target: String = pawn_id.strip_edges()
	for p in all_pawns():
		if String((p as Dictionary).get("id", "")) == target:
			return p as Dictionary
	return CORE_PAWNS[0]

static func load_thumb(info: Dictionary) -> Texture2D:
	var tp: String = String(info.get("thumb_path", "")).strip_edges()
	if tp == "":
		return null
	if _thumb_cache.has(tp):
		return _thumb_cache[tp]
	if tp.begins_with("res://") and ResourceLoader.exists(tp):
		var t := load(tp) as Texture2D
		if t != null:
			_thumb_cache[tp] = t
			return t
	if FileAccess.file_exists(tp):
		var buf: PackedByteArray = FileAccess.get_file_as_bytes(tp)
		if buf.size() >= 12:
			var img := Image.new()
			var ok_err: int = ERR_INVALID_DATA
			if buf[0] == 0x89 and buf[1] == 0x50 and buf[2] == 0x4E and buf[3] == 0x47:
				ok_err = img.load_png_from_buffer(buf)
			elif buf[0] == 0xFF and buf[1] == 0xD8:
				ok_err = img.load_jpg_from_buffer(buf)
			elif buf[0] == 0x52 and buf[1] == 0x49 and buf[2] == 0x46 and buf[3] == 0x46:
				ok_err = img.load_webp_from_buffer(buf)
			else:
				ok_err = img.load(tp)
			if ok_err == OK:
				var it := ImageTexture.create_from_image(img)
				_thumb_cache[tp] = it
				return it
	return null

static func _load_glb_scene_node(glb_path: String) -> Node3D:
	if glb_path == "":
		return null
	if glb_path.begins_with("res://"):
		if not _packed_cache.has(glb_path):
			if ResourceLoader.exists(glb_path):
				var ps := load(glb_path) as PackedScene
				if ps != null:
					_packed_cache[glb_path] = ps
		if _packed_cache.has(glb_path):
			var inst: Node = (_packed_cache[glb_path] as PackedScene).instantiate()
			if inst is Node3D:
				return inst as Node3D
		return null

	# Runtime Global DLC .glb via GLTFDocument (cached as PackedScene)
	if not _packed_cache.has(glb_path):
		if not FileAccess.file_exists(glb_path):
			return null
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var glb_bytes: PackedByteArray = FileAccess.get_file_as_bytes(glb_path)
		var err: int = ERR_FILE_CANT_READ
		if glb_bytes.size() >= 12 and glb_bytes[0] == 0x67 and glb_bytes[1] == 0x6C and glb_bytes[2] == 0x54 and glb_bytes[3] == 0x46:
			err = doc.append_from_buffer(glb_bytes, "", state)
		if err != OK:
			push_error("PawnCatalog: gagal parse GLB %s (err=%d)" % [glb_path, err])
			return null
		var scene_root: Node = doc.generate_scene(state)
		if scene_root == null:
			return null
		var packed := PackedScene.new()
		_set_owner_recursive(scene_root, scene_root)
		if packed.pack(scene_root) == OK:
			_packed_cache[glb_path] = packed
			scene_root.queue_free()
		elif scene_root is Node3D:
			return scene_root as Node3D
		else:
			scene_root.queue_free()
			return null

	if _packed_cache.has(glb_path):
		var inst2: Node = (_packed_cache[glb_path] as PackedScene).instantiate()
		if inst2 is Node3D:
			return inst2 as Node3D
	return null

static func _set_owner_recursive(node: Node, owner_node: Node) -> void:
	for ch in node.get_children():
		ch.owner = owner_node
		_set_owner_recursive(ch, owner_node)

static func apply_team_color_to_pawn(root_node: Node, team_col: Color) -> bool:
	var pawn_tcol: Color = team_col.lightened(0.26) if team_col.get_luminance() < 0.30 else team_col.lightened(0.08)
	var pawn_pcol: Color = pawn_tcol.darkened(0.18)
	# Slot glow/neon/es dibuat matte seperti material Peach Americano (metallic ~0.04, roughness ~0.28, tanpa clearcoat & emission)
	# supaya area besar tidak tampak memancar/pucat.
	var pawn_gcol: Color = pawn_tcol.lightened(0.20)
	var pawn_soft: Color = pawn_tcol.lerp(Color(0.95, 0.98, 1.0), 0.30)
	var found_team_slot: bool = false
	var stack: Array = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh == null:
				continue
			for si in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(si)
				if mat == null:
					continue
				var mname: String = mat.resource_name.strip_edges().to_lower()
				if mname == "teamprimary" or mname == "team_primary":
					var nm := (mat.duplicate() as StandardMaterial3D) if mat is StandardMaterial3D else StandardMaterial3D.new()
					nm.albedo_color = pawn_tcol
					nm.emission_enabled = false
					nm.emission_energy_multiplier = 0.0
					nm.metallic = clampf(nm.metallic, 0.04, 0.22)
					nm.roughness = clampf(nm.roughness, 0.36, 0.56)
					mi.set_surface_override_material(si, nm)
					found_team_slot = true
				elif mname in ["teamaccent", "team_accent", "deepred", "deep_red", "rosemask", "rose_mask", "emerald", "lavaorange", "lava_orange"]:
					var nm2 := (mat.duplicate() as StandardMaterial3D) if mat is StandardMaterial3D else StandardMaterial3D.new()
					nm2.albedo_color = pawn_pcol
					nm2.emission_enabled = false
					nm2.emission_energy_multiplier = 0.0
					nm2.metallic = clampf(nm2.metallic, 0.08, 0.28)
					nm2.roughness = clampf(nm2.roughness, 0.32, 0.50)
					mi.set_surface_override_material(si, nm2)
					found_team_slot = true
				elif mname in ["teamglow", "team_glow", "neoncyan", "neon_cyan", "neonmagenta", "neon_magenta"]:
					var nm3 := (mat.duplicate() as StandardMaterial3D) if mat is StandardMaterial3D else StandardMaterial3D.new()
					nm3.albedo_color = pawn_gcol
					nm3.emission_enabled = false
					nm3.emission_energy_multiplier = 0.0
					nm3.metallic = 0.04
					nm3.roughness = 0.28
					nm3.clearcoat_enabled = false
					mi.set_surface_override_material(si, nm3)
					found_team_slot = true
				elif mname in ["iceblue", "ice_blue", "crystal"]:
					var nm4 := (mat.duplicate() as StandardMaterial3D) if mat is StandardMaterial3D else StandardMaterial3D.new()
					nm4.albedo_color = pawn_soft
					nm4.emission_enabled = false
					nm4.emission_energy_multiplier = 0.0
					nm4.metallic = 0.04
					nm4.roughness = 0.28
					nm4.clearcoat_enabled = false
					mi.set_surface_override_material(si, nm4)
					found_team_slot = true

	# Fallback cerdas untuk GLB tanpa nama material (mis. 11 chibi_*.glb atau ekspor Blender kustom):
	# warnai permukaan kostum kromatik sesuai warna tim, sambil menjaga mata/kulit/emas/putih alami.
	if not found_team_slot:
		var meshes: Array = []
		var q2: Array = [root_node]
		while not q2.is_empty():
			var cur2: Node = q2.pop_back() as Node
			for ch2 in cur2.get_children():
				q2.append(ch2)
			if cur2 is MeshInstance3D and (cur2 as MeshInstance3D).mesh != null:
				meshes.append(cur2)
		for mi2_v in meshes:
			var mi2 := mi2_v as MeshInstance3D
			for si2 in range(mi2.mesh.get_surface_count()):
				var mat2: Material = mi2.get_active_material(si2)
				if not (mat2 is StandardMaterial3D):
					continue
				var sm := mat2 as StandardMaterial3D
				var c: Color = sm.albedo_color
				var h: float = c.h
				var s: float = c.s
				var v: float = c.v
				# Lewati mata gelap, putih mutiara/mata, kulit wajah, dan emas metalik
				if v < 0.20:
					continue
				if s < 0.14 and v > 0.72:
					continue
				if h >= 0.02 and h <= 0.11 and s >= 0.14 and s <= 0.56 and v > 0.60:
					continue
				if sm.metallic > 0.50 and h >= 0.07 and h <= 0.17 and s > 0.35:
					continue
				if s >= 0.18:
					var nmf := sm.duplicate() as StandardMaterial3D
					if sm.emission_enabled and sm.emission_energy_multiplier > 0.25:
						nmf.albedo_color = pawn_gcol
						nmf.emission_enabled = false
						nmf.emission_energy_multiplier = 0.0
						nmf.metallic = 0.22
						nmf.roughness = 0.22
						nmf.clearcoat_enabled = true
						nmf.clearcoat = 0.60
						nmf.clearcoat_roughness = 0.18
					elif v < 0.48:
						nmf.albedo_color = pawn_pcol
					else:
						nmf.albedo_color = pawn_tcol
					mi2.set_surface_override_material(si2, nmf)
					found_team_slot = true
		# Jika model benar-benar monokrom (tanpa warna kromatik), warnai bagian abu-abu sedang
		if not found_team_slot:
			for mi3_v in meshes:
				var mi3 := mi3_v as MeshInstance3D
				for si3 in range(mi3.mesh.get_surface_count()):
					var mat3: Material = mi3.get_active_material(si3)
					if not (mat3 is StandardMaterial3D):
						continue
					var sm3 := mat3 as StandardMaterial3D
					if sm3.albedo_color.v >= 0.26 and sm3.albedo_color.v <= 0.72:
						var nmg := sm3.duplicate() as StandardMaterial3D
						nmg.albedo_color = pawn_tcol
						mi3.set_surface_override_material(si3, nmg)
						found_team_slot = true
	_tint_large_white_surfaces(root_node, pawn_tcol)
	return found_team_slot

# Bagian putih/krem yang luas (badan PearlWhite, kostum chibi tanpa nama) diberi rona warna tim
# supaya warna tim dominan. Mata & detail kecil (< 8% vertex) tetap putih.
static func _tint_large_white_surfaces(root_node: Node, tcol: Color) -> void:
	var items: Array = []
	var total: int = 0
	var st: Array = [root_node]
	while not st.is_empty():
		var cur: Node = st.pop_back() as Node
		for ch in cur.get_children():
			st.append(ch)
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			var mi := cur as MeshInstance3D
			for si in range(mi.mesh.get_surface_count()):
				var n: int = mi.mesh.surface_get_array_len(si)
				total += n
				items.append([mi, si, n])
	if total <= 0:
		return
	for it in items:
		var mi2: MeshInstance3D = it[0]
		var si2: int = it[1]
		if mi2.get_surface_override_material(si2) != null:
			continue
		var m: Material = mi2.get_active_material(si2)
		if not (m is StandardMaterial3D):
			continue
		var sm := m as StandardMaterial3D
		var nm: String = sm.resource_name.strip_edges().to_lower()
		if nm.begins_with("eye") or nm.contains("eyewhite"):
			continue
		var c: Color = sm.albedo_color
		if not (c.s < 0.20 and c.v > 0.70):
			continue
		if nm != "pearlwhite" and nm != "pearl_white" and float(it[2]) / float(total) < 0.08:
			continue
		var nmat := sm.duplicate() as StandardMaterial3D
		nmat.albedo_color = c.lerp(tcol, 0.55)
		nmat.emission_enabled = false
		mi2.set_surface_override_material(si2, nmat)

# Pion DLC ukurannya beragam (dibuat generator berbeda), jadi diskalakan otomatis agar seukuran pion core:
# tinggi tampil ~1.40 (median core 1.38, maks 1.44) dan jejak maks 0.95 (tile 1.05, collider tap 1.0).
const FIT_TARGET_H: float = 1.40
const FIT_MAX_FOOTPRINT: float = 0.95

static func _mesh_bounds(root: Node3D) -> AABB:
	var box := AABB()
	var has: bool = false
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var entry: Array = stack.pop_back()
		var n: Node = entry[0] as Node
		var xf: Transform3D = entry[1] as Transform3D
		for ch in n.get_children():
			if ch is Node3D:
				stack.append([ch, xf * (ch as Node3D).transform])
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var b: AABB = xf * (n as MeshInstance3D).mesh.get_aabb()
			box = b if not has else box.merge(b)
			has = true
	return box if has else AABB(Vector3.ZERO, Vector3.ONE)

static func _fit_scale(root: Node3D, fallback: float) -> float:
	var b: AABB = _mesh_bounds(root)
	var h: float = b.size.y
	var fp: float = maxf(b.size.x, b.size.z)
	if h < 0.05 or fp < 0.05:
		return fallback
	return clampf(minf(FIT_TARGET_H / h, FIT_MAX_FOOTPRINT / fp), 0.5, 1.3)

static func instantiate_pawn(pawn_id: String, team_col: Color) -> Dictionary:
	var info: Dictionary = find_pawn(pawn_id)
	var glb_path: String = String(info.get("glb_path", ""))
	var is_buddy: bool = bool(info.get("is_buddy", false))
	var node: Node3D = _load_glb_scene_node(glb_path)
	if node == null:
		info = CORE_PAWNS[0]
		is_buddy = true
		node = _load_glb_scene_node(String(info["glb_path"]))
	if node != null:
		var sc: float = float(info.get("scale", 0.96))
		var has_override: bool = bool(info.get("scale_override", false))
		if String(info.get("source", "core")) == "dlc" and not has_override:
			sc = _fit_scale(node, sc)
		node.scale = Vector3(sc, sc, sc)
		node.rotation.y = float(info.get("rot_y", 0.0))
		var off_y: float = float(info.get("offset_y", 0.0))
		if absf(off_y) > 0.001:
			node.position.y += off_y
		if not is_buddy:
			apply_team_color_to_pawn(node, team_col)
		var em_scale: float = clampf(float(info.get("emission_scale", 1.0)), 0.0, 2.0)
		normalize_pawn_materials(node, em_scale)
	return {"node": node, "is_buddy": is_buddy, "info": info}

# Normalisasi material semua pion (.glb Core & DLC) agar tidak silau/flat saat pertandingan:
# - Matikan emission pada warna netral/putih (ef=[0.5,0.5,0.5] pada karakter chibi DLC)
# - Batasi pendaran aksen neon/TeamGlow maks 0.25 agar shading 3D & warna tim tetap jelas
# - Pastikan shading per-pixel & roughness minimal 0.35
static func normalize_pawn_materials(root_node: Node, _emission_scale: float = 0.0) -> void:
	if root_node == null:
		return
	var stack: Array = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if not (cur is MeshInstance3D):
			continue
		var mi := cur as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(si)
			if not (mat is StandardMaterial3D):
				continue
			var sm := mat as StandardMaterial3D
			var is_gloss_accent: bool = sm.clearcoat_enabled or sm.metallic >= 0.45
			var min_rough: float = 0.20 if is_gloss_accent else 0.36
			var need_fix: bool = (
				sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
				or sm.emission_enabled
				or sm.roughness < min_rough
			)
			if not need_fix:
				continue
			var nm := sm.duplicate() as StandardMaterial3D
			if nm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				nm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			if nm.emission_enabled:
				# Matikan semua emission glow agar pion tampil estetik memakai shading PBR normal
				nm.emission_enabled = false
				nm.emission_energy_multiplier = 0.0
			if nm.roughness < min_rough:
				nm.roughness = min_rough
			mi.set_surface_override_material(si, nm)

static func pick_ai_pawn_id(_seed_idx: int, _exclude_id: String = "") -> String:
	return DEFAULT_PAWN_ID
