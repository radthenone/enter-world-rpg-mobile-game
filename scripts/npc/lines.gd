class_name NpcLines
extends RefCounted
## Imiona i kwestie mieszkańców.

const TITLES := {
	"mieszczanin": "Mieszczanin", "rzemieslnik": "Rzemieślnik", "chlop": "Chłop", "kupiec": "Kupiec", "wedrowiec": "Wędrowiec",
	"mnich": "Mnich", "mieszczka": "Mieszczka", "panna": "Panna", "gospodyni": "Gospodyni", "staruszka": "Staruszka",
	"straznik": "Strażnik", "karczmarz": "Karczmarz", "mistrz": "Mistrz gildii", "gosc_1": "Gość", "gosc_2": "Gość", "gosc_3": "Gość",
	"kaplan": "Kapłan", "rycerz": "Rycerz",
}
## Kto chodzi po ulicach. Powtórzenia oznaczają, że spotyka się go częściej.
const STREET: Array[String] = ["mieszczanin", "mieszczka", "rzemieslnik", "gospodyni", "panna", "kupiec", "mieszczanin", "chlop",
	"staruszka", "wedrowiec", "mnich", "straznik"]

## Kto bywa na dziedzińcu zamku.
const COURT: Array[String] = ["straznik", "panna", "mieszczanin", "mnich", "straznik", "mieszczka", "kupiec"]

const COMMON: Array[String] = [
	"Pokój z tobą, wędrowcze.", "Po zmroku lepiej trzymać się latarni.", "Drogi są dziś pełne wozów i jeźdźców.",
	"W karczmie dają gorący gulasz. Po nim nogi same niosą.", "Zmęczony? Karczmarz wynajmie ci pokój na noc.",
	"Gildia zawsze szuka kogoś, kto szybko chodzi.", "Dorożkarz przy bramie zawiezie cię, dokąd zechcesz.",
]
## Kto wieczorem idzie już spać.
const HOMEWARD: Array[String] = [
	"Późno już, wracam do domu.", "Dobranoc, wędrowcze. Jutro też jest dzień.", "Gaszę świecę i do łóżka.",
	"Po nocy chodzi tylko straż i ci, co mają coś na sumieniu.", "W karczmie jeszcze nie śpią. Tam szukaj ludzi.",
]
const OWN := {
	"kupiec": ["Karety kosztują, ale towar musi jechać.", "Najlepszy zarobek? Listy gildii."],
	"chlop": ["Siano samo się nie zwiezie.", "Wóz mi skrzypi od samego rana."],
	"rzemieslnik": ["Dobre buty robi się tydzień, a zdziera w dzień.", "Kowal znowu podniósł ceny."],
	"mnich": ["Niech światło prowadzi twoje kroki.", "Milczenie też jest odpowiedzią."],
	"straznik": ["Bez awantur w mieście.", "Brama jest pod dobrą strażą.", "Do zamku tylko za opłatą albo z przepustką.", "Uważaj na karety. Nie zawsze hamują."],
	"staruszka": ["Za moich czasów te mury były wyższe.", "Kolana mówią, że będzie padać."],
	"panna": ["Widziałeś rycerza na siwym koniu?", "Na rynku najładniej jest wieczorem."],
	"gospodyni": ["Chleb jeszcze ciepły, prosto z pieca.", "Nie depcz mi po czystym progu!"],
	"wedrowiec": ["Widziałem już wszystkie bramy tej krainy.", "Trzymaj się drogi, a dojdziesz wszędzie."],
	"gosc_1": ["Za twoje zdrowie!", "Interes poszedł, więc dziś ja stawiam. Sobie."],
	"gosc_2": ["Jeszcze jeden kufel i wracam do domu.", "Pieczeń tu lepsza niż u teściowej."],
	"gosc_3": ["Siadaj, posłuchaj, co się na trakcie dzieje.", "Pokoje na górze ciche. Poza mną."],
}


static func pick(look: String) -> String:
	var own: Array = OWN.get(look, [])
	if not own.is_empty() and randf() < 0.55:
		return own.pick_random()
	return COMMON.pick_random()
