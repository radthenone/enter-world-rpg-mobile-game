class_name FloorPlans
extends RefCounted
## Plany budynków: piętra, pomieszczenia, przejścia i schody. Rysuje je interior.gd, a umeblowanie dobiera RoomDecor.
##
## Pokój: [x, y, szerokość, głębokość, przeznaczenie, nazwa, {wall, floor, tint}] w kafelkach. Przejście: [x, y, strona, rodzaj, klucz],
## gdzie strona "n" to krawędź nad kafelkiem (x, y), a "w" krawędź po jego lewej. Rodzaje: "otwarte" (bez ściany), "luk",
## "drzwi", "ozdobne", "krata" i "okienko" (lada w ścianie). Niepusty klucz oznacza drzwi zamknięte (zob. KEYS).
## Schody: [x, y, "gora" albo "dol", na które piętro]. W górę zajmują 1 x 2,4 kafelka i wchodzi się od południa,
## w dół 1 x 3, wchodzi się od północy; oba stoją przy zachodniej ścianie. exit: kafelek nad wyjściem z budynku.

## Co mówią zamknięte drzwi, gdy brakuje klucza.
const KEYS := {
	"pokoj": "Zamknięte. Klucz do tego pokoju dostaniesz od karczmarza, gdy opłacisz nocleg.",
	"zajety": "Zamknięte na klucz. Ktoś chrapie po drugiej stronie.",
	"piwnica": "Zamknięte. Klucz do piwnicy nosi przy pasie karczmarz.",
	"prywatne": "Zamknięte na klucz. To prywatny pokój gospodarzy.",
	"archiwum": "Zamknięte. Klucz do archiwum dostają członkowie gildii od drugiej rangi.",
	"kantor": "Zamknięte. Za okienka wchodzą tylko urzędnicy gildii.",
	"skarbiec": "Zamknięte na trzy zamki. Klucz do skarbca ma tylko władca.",
	"goscinna": "Zamknięte. Klucz do komnaty gościnnej ma szambelan. Stoi w holu.",
	"wieza": "Zamknięte. Na wieżę wchodzi tylko warta.",
	"cela": "Krata ani drgnie. Klucz ma strażnik lochu.",
	"zakrystia": "Zamknięte. Klucz do zakrystii ma kapłan.",
	"magazyn": "Zamknięte na klucz. Tu leżą zapasy.",
}

const PLANS := {
	# ---------- karczmy ----------
	"karczma_1": {"exit": [5, 7], "levels": [
		{"rooms": {
			"sala": [0, 0, 10, 8, "karczma", "Sala główna"], "kuchnia": [10, 0, 5, 4, "kuchnia", "Kuchnia"],
			"spizarnia": [10, 4, 5, 4, "spizarnia", "Spiżarnia"]},
			"doors": [[10, 2, "w", "luk"], [13, 4, "n", "drzwi"], [10, 6, "w", "drzwi", "piwnica"]],
			"stairs": [[0, 0, "gora", 1]]},
		{"rooms": {
			"hol": [0, 1, 3, 7, "podest", "Piętro"], "korytarz": [3, 4, 11, 2, "korytarz", "Korytarz"],
			"p1": [3, 0, 5, 4, "pokoj_gracza", "Twój pokój"], "p2": [8, 0, 6, 4, "sypialnia", "Pokój gościnny"],
			"p3": [3, 6, 5, 4, "sypialnia", "Pokój podróżnych"], "p4": [8, 6, 6, 4, "sypialnia", "Pokój kupca"]},
			"doors": [[3, 4, "w", "otwarte"], [3, 5, "w", "otwarte"], [6, 4, "n", "drzwi", "pokoj"], [11, 4, "n", "drzwi", "zajety"],
				[5, 6, "n", "drzwi"], [11, 6, "n", "drzwi", "zajety"]],
			"stairs": [[0, 1, "dol", 0]]}]},
	"karczma_2": {"exit": [6, 7], "levels": [
		{"rooms": {
			"kuchnia": [0, 0, 5, 3, "kuchnia", "Kuchnia"], "alkowa": [5, 0, 4, 3, "alkowa", "Alkowa"],
			"piwniczka": [9, 0, 4, 3, "piwnica", "Składzik win"], "sala": [0, 3, 13, 5, "karczma", "Długa sala"]},
			"doors": [[3, 3, "n", "luk"], [6, 3, "n", "otwarte"], [7, 3, "n", "otwarte"], [11, 3, "n", "drzwi", "piwnica"]],
			"stairs": [[0, 3, "gora", 1]]},
		{"rooms": {
			"p1": [3, 0, 4, 4, "pokoj_gracza", "Twój pokój"], "p2": [7, 0, 5, 4, "sypialnia", "Pokój od podwórza"],
			"hol": [0, 1, 3, 7, "podest", "Piętro"], "korytarz": [3, 4, 9, 2, "korytarz", "Korytarz"],
			"salonik": [3, 6, 9, 4, "salon", "Salonik gości"]},
			"doors": [[3, 4, "w", "otwarte"], [3, 5, "w", "otwarte"], [5, 4, "n", "drzwi", "pokoj"], [9, 4, "n", "drzwi", "zajety"],
				[6, 6, "n", "luk"], [10, 6, "n", "luk"]],
			"stairs": [[0, 1, "dol", 0]]}]},
	"karczma_3": {"exit": [3, 6], "levels": [
		{"rooms": {
			"sala": [0, 0, 8, 7, "karczma", "Izba biesiadna"], "izba": [8, 0, 4, 4, "sypialnia", "Izba gospodarzy"],
			"kuchnia": [8, 4, 4, 4, "kuchnia", "Kuchnia"]},
			"doors": [[8, 2, "w", "drzwi", "prywatne"], [8, 5, "w", "luk"]],
			"stairs": [[0, 0, "gora", 1]]},
		{"rooms": {
			"hol": [0, 0, 3, 7, "podest", "Poddasze"], "p1": [3, 0, 5, 3, "pokoj_gracza", "Twój pokój"],
			"p2": [3, 3, 5, 4, "sypialnia", "Izba na poddaszu"]},
			"doors": [[3, 1, "w", "drzwi", "pokoj"], [3, 5, "w", "drzwi"]],
			"stairs": [[0, 0, "dol", 0]]}]},
	"karczma_4": {"exit": [7, 10], "levels": [
		{"rooms": {
			"sala": [0, 0, 9, 6, "karczma", "Sala przy szynkwasie"], "kuchnia": [9, 0, 5, 5, "kuchnia", "Kuchnia"],
			"taras": [4, 6, 8, 5, "biesiada", "Sala biesiadna"], "spizarnia": [0, 6, 4, 4, "spizarnia", "Spiżarnia"]},
			"doors": [[9, 3, "w", "luk"], [5, 6, "n", "otwarte"], [6, 6, "n", "otwarte"], [7, 6, "n", "otwarte"], [2, 6, "n", "drzwi"]],
			"stairs": [[0, 0, "gora", 1]]},
		{"rooms": {
			"hol": [0, 0, 3, 6, "podest", "Piętro"], "p1": [3, 0, 5, 4, "pokoj_gracza", "Twój pokój"], "p2": [8, 0, 4, 4, "sypialnia", "Pokój z widokiem"],
			"korytarz": [3, 4, 9, 2, "korytarz", "Korytarz"], "p3": [0, 6, 5, 4, "sypialnia", "Pokój marynarzy"], "p4": [5, 6, 5, 4, "sypialnia", "Pokój bosmana"]},
			"doors": [[3, 4, "w", "otwarte"], [3, 5, "w", "otwarte"], [5, 4, "n", "drzwi", "pokoj"], [10, 4, "n", "drzwi", "zajety"],
				[2, 6, "n", "drzwi"], [7, 6, "n", "drzwi", "zajety"]],
			"stairs": [[0, 0, "dol", 0]]}]},
	# ---------- domy ----------
	"dom_1": {"exit": [2, 4], "levels": [{"rooms": {
		"izba": [0, 0, 5, 5, "izba", "Izba"], "alkierz": [5, 0, 4, 4, "sypialnia", "Alkierz"]},
		"doors": [[5, 2, "w", "drzwi"]]}]},
	"dom_2": {"exit": [3, 7], "levels": [{"rooms": {
		"kuchnia": [0, 0, 5, 3, "kuchnia", "Kuchnia"], "izba": [0, 3, 6, 5, "izba", "Izba"], "komora": [6, 4, 3, 3, "spizarnia", "Komora"],
		"sypialnia": [5, 0, 4, 3, "sypialnia", "Sypialnia"]},
		"doors": [[2, 3, "n", "luk"], [6, 5, "w", "drzwi"], [5, 1, "w", "drzwi", "prywatne"]]}]},
	"dom_3": {"exit": [3, 5], "levels": [
		{"rooms": {"izba": [0, 0, 7, 6, "izba", "Izba"], "kuchnia": [7, 1, 4, 4, "kuchnia", "Kuchnia"]},
			"doors": [[7, 3, "w", "luk"]], "stairs": [[0, 0, "gora", 1]]},
		{"rooms": {"podest": [0, 0, 3, 5, "podest", "Poddasze"], "sypialnia": [3, 0, 5, 5, "sypialnia", "Sypialnia"]},
			"doors": [[3, 3, "w", "drzwi"]], "stairs": [[0, 0, "dol", 0]]}]},
	"dom_4": {"exit": [2, 4], "levels": [{"rooms": {
		"warsztat": [0, 0, 5, 5, "warsztat", "Pracownia"], "izba": [5, 0, 5, 4, "kuchnia", "Kuchnia"], "alkierz": [5, 4, 5, 4, "sypialnia", "Sypialnia"]},
		"doors": [[5, 2, "w", "luk"], [7, 4, "n", "drzwi"]]}]},
	"dom_5": {"exit": [1, 6], "levels": [{"rooms": {
		"sien": [0, 3, 3, 4, "hol", "Sień"], "gabinet": [0, 0, 4, 3, "gabinet", "Gabinet"], "salon": [4, 0, 5, 4, "salon", "Salon"],
		"jadalnia": [3, 4, 6, 4, "jadalnia", "Jadalnia"]},
		"doors": [[1, 3, "n", "ozdobne", "prywatne"], [3, 5, "w", "luk"], [6, 4, "n", "luk"]]}]},
	"dom_6": {"exit": [3, 5], "levels": [{"rooms": {"izba": [0, 0, 6, 6, "chata", "Chata"]}, "doors": []}]},
	# ---------- kuźnie ----------
	"kuznia_1": {"exit": [3, 6], "levels": [{"rooms": {
		"kuznia": [0, 0, 8, 7, "kuznia", "Kuźnia"], "sklep": [8, 0, 5, 4, "zbrojownia", "Skład broni"], "magazyn": [8, 4, 5, 3, "magazyn", "Magazyn"]},
		"doors": [[8, 2, "w", "luk"], [8, 5, "w", "drzwi", "magazyn"]]}]},
	"kuznia_2": {"exit": [4, 8], "levels": [
		{"rooms": {
			"sklad": [0, 0, 4, 3, "magazyn", "Skład węgla"], "izba": [4, 0, 5, 3, "kuchnia", "Izba kowala"], "kuznia": [0, 3, 9, 6, "kuznia", "Kuźnia"]},
			"doors": [[2, 3, "n", "luk"], [6, 3, "n", "drzwi"]], "stairs": [[0, 3, "gora", 1]]},
		{"rooms": {"podest": [0, 0, 3, 5, "podest", "Poddasze"], "sypialnia": [3, 0, 5, 5, "sypialnia", "Sypialnia czeladników"]},
			"doors": [[3, 3, "w", "drzwi"]], "stairs": [[0, 0, "dol", 0]]}]},
	# ---------- ratusze ----------
	"ratusz_1": {"exit": [7, 14], "levels": [
		{"rooms": {
			"sala": [2, 0, 10, 10, "ratusz", "Sala obrad"], "hol": [4, 10, 7, 5, "hol", "Hol"],
			"kancelaria": [12, 1, 5, 4, "gabinet", "Kancelaria"], "archiwum": [12, 5, 5, 5, "biblioteka", "Księgi miejskie"], "straz": [11, 10, 5, 4, "straznica", "Izba straży"]},
			"doors": [[7, 10, "n", "luk"], [8, 10, "n", "luk"], [12, 3, "w", "drzwi"], [14, 5, "n", "drzwi"], [11, 12, "w", "drzwi"]],
			"stairs": [[4, 10, "gora", 1]]},
		{"rooms": {
			"podest": [0, 0, 3, 7, "podest", "Piętro"], "salon": [3, 0, 7, 4, "salon", "Salon rajców"], "gabinet": [3, 4, 6, 4, "gabinet", "Gabinet burmistrza"],
			"kasa": [9, 4, 4, 4, "skarbiec", "Kasa miejska"]},
			"doors": [[3, 2, "w", "luk"], [3, 5, "w", "ozdobne"], [9, 6, "w", "krata", "skarbiec"]], "stairs": [[0, 0, "dol", 0]]}]},
	"ratusz_2": {"exit": [3, 12], "levels": [
		{"rooms": {
			"biuro": [0, 0, 5, 4, "gabinet", "Biuro pisarza"], "sala": [5, 0, 10, 9, "ratusz", "Wielka sala"], "hol": [0, 4, 5, 9, "hol", "Hol"],
			"jadalnia": [5, 9, 7, 5, "jadalnia", "Sala bankietowa"], "straz": [12, 9, 4, 4, "magazyn", "Skład"]},
			"doors": [[3, 4, "n", "drzwi"], [5, 6, "w", "luk"], [5, 7, "w", "luk"], [5, 11, "w", "luk"], [12, 11, "w", "drzwi", "magazyn"]],
			"stairs": [[0, 4, "gora", 1]]},
		{"rooms": {
			"podest": [0, 0, 3, 6, "podest", "Piętro"], "ksiegi": [3, 0, 6, 5, "biblioteka", "Czytelnia"], "gabinet": [9, 0, 5, 5, "gabinet", "Gabinet burmistrza"]},
			"doors": [[3, 3, "w", "luk"], [9, 3, "w", "ozdobne"]], "stairs": [[0, 0, "dol", 0]]}]},
	# ---------- katedra ----------
	"katedra_1": {"exit": [8, 13], "levels": [
		{"rooms": {
			"kaplica": [0, 2, 4, 6, "kaplica", "Kaplica Wędrowców"], "nawa": [4, 0, 10, 14, "nawa", "Nawa główna"],
			"kaplica_2": [14, 2, 5, 5, "kaplica", "Kaplica Poległych"], "zakrystia": [14, 8, 5, 4, "biblioteka", "Zakrystia"], "zejscie": [0, 8, 4, 5, "podest", "Zejście do krypty"]},
			"doors": [[4, 5, "w", "luk"], [4, 6, "w", "luk"], [14, 4, "w", "luk"], [14, 10, "w", "ozdobne", "zakrystia"], [4, 11, "w", "drzwi"]],
			"stairs": [[0, 8, "dol", 1]]},
		{"rooms": {
			"krypta": [0, 0, 8, 7, "krypta", "Krypta"], "grob": [8, 1, 5, 5, "grobowiec", "Grobowiec założyciela"]},
			"doors": [[8, 3, "w", "krata"]], "stairs": [[0, 0, "gora", 0]]}]},
	# ---------- gildie: kantor za okienkami i ściana na wielką tablicę ----------
	"gildia_1": {"exit": [6, 11], "board": [8.9, 4, "n"], "levels": [
		{"rooms": {
			"kantor": [1, 0, 6, 4, "kantor", "Kantor"], "mistrz": [7, 0, 6, 4, "mistrz", "Gabinet mistrza"], "sala": [0, 4, 12, 8, "gildia", "Sala gildii"],
			"trening": [12, 4, 6, 5, "trening", "Sala ćwiczeń"], "zbrojownia": [12, 9, 6, 4, "zbrojownia", "Zbrojownia"]},
			"doors": [[2, 4, "n", "okienko"], [4, 4, "n", "okienko"], [6, 4, "n", "okienko"], [7, 2, "w", "drzwi", "kantor"], [11, 4, "n", "ozdobne"],
				[12, 6, "w", "luk"], [12, 7, "w", "luk"], [15, 9, "n", "drzwi"]],
			"stairs": [[0, 4, "gora", 1]]},
		{"rooms": {
			"podest": [0, 0, 3, 7, "podest", "Piętro"], "salon": [3, 0, 7, 4, "salon", "Świetlica"], "korytarz": [3, 4, 9, 2, "korytarz", "Korytarz"],
			"kwatery": [3, 6, 6, 4, "koszary", "Kwatery gildii"], "archiwum": [9, 6, 5, 4, "biblioteka", "Archiwum"]},
			"doors": [[3, 4, "w", "otwarte"], [3, 5, "w", "otwarte"], [6, 4, "n", "luk"], [5, 6, "n", "drzwi"], [10, 6, "n", "ozdobne", "archiwum"]],
			"stairs": [[0, 0, "dol", 0]]}]},
	"gildia_2": {"exit": [9, 11], "board": [4, 6.2, "w"], "levels": [
		{"rooms": {
			"kantor": [6, 0, 7, 3, "kantor", "Kantor"], "mistrz": [0, 0, 6, 3, "mistrz", "Gabinet mistrza"], "sala": [4, 3, 11, 9, "gildia", "Sala gildii"],
			"trening": [15, 3, 5, 6, "trening", "Sala ćwiczeń"], "zbrojownia": [0, 8, 4, 5, "zbrojownia", "Zbrojownia"], "schody": [0, 3, 4, 5, "podest", "Klatka schodowa"]},
			"doors": [[7, 3, "n", "okienko"], [9, 3, "n", "okienko"], [11, 3, "n", "okienko"], [6, 1, "w", "drzwi", "kantor"], [5, 3, "n", "ozdobne"],
				[15, 5, "w", "luk"], [15, 6, "w", "luk"], [4, 10, "w", "luk"], [2, 8, "n", "luk"]],
			"stairs": [[0, 3, "gora", 1]]},
		{"rooms": {
			"podest": [0, 0, 3, 6, "podest", "Piętro"], "archiwum": [3, 0, 5, 4, "biblioteka", "Archiwum"], "kwatery": [3, 4, 7, 4, "koszary", "Kwatery gildii"]},
			"doors": [[3, 2, "w", "ozdobne", "archiwum"], [3, 5, "w", "drzwi"]], "stairs": [[0, 0, "dol", 0]]}]},
	# ---------- zamki ----------
	"zamek_1": {"exit": [13, 22], "arcade": "ogrod", "levels": [
		{"rooms": {
			"zbrojownia": [0, 0, 8, 7, "zbrojownia", "Zbrojownia"], "tronowa": [8, 0, 10, 7, "tron", "Sala tronowa"], "skarbiec": [18, 0, 8, 7, "skarbiec", "Skarbiec"],
			"polnoc": [6, 7, 14, 2, "galeria", "Krużganek północny"], "zachod": [6, 9, 2, 7, "galeria", "Krużganek zachodni"], "ogrod": [8, 9, 10, 7, "ogrod", "Ogród zamkowy"],
			"wschod": [18, 9, 2, 7, "galeria", "Krużganek wschodni"], "poludnie": [6, 16, 14, 2, "galeria", "Krużganek południowy"],
			"jadalnia": [0, 7, 6, 6, "jadalnia", "Jadalnia"], "kuchnia": [0, 13, 6, 5, "kuchnia", "Kuchnia zamkowa"],
			"biblioteka": [20, 7, 6, 6, "biblioteka", "Biblioteka"], "kaplica": [20, 13, 6, 5, "kaplica", "Kaplica zamkowa"],
			"straznica": [3, 18, 7, 5, "straznica", "Izba straży"], "hol": [10, 18, 7, 5, "hol_zamku", "Hol"], "goscinna": [17, 18, 7, 5, "komnata", "Komnata gościnna"]},
			"doors": [[13, 18, "n", "luk"], [14, 18, "n", "luk"], [10, 21, "w", "drzwi"], [17, 20, "w", "ozdobne", "goscinna"],
				[6, 16, "n", "otwarte"], [7, 16, "n", "otwarte"], [18, 16, "n", "otwarte"], [19, 16, "n", "otwarte"], [6, 9, "n", "otwarte"], [7, 9, "n", "otwarte"],
				[18, 9, "n", "otwarte"], [19, 9, "n", "otwarte"], [12, 7, "n", "luk"], [13, 7, "n", "luk"], [8, 4, "w", "drzwi"], [18, 4, "w", "krata", "skarbiec"],
				[6, 10, "w", "luk"], [6, 14, "w", "drzwi"], [3, 13, "n", "drzwi"], [20, 10, "w", "ozdobne"], [20, 15, "w", "luk"]],
			"stairs": [[10, 18, "gora", 1]]},
		{"rooms": {
			"krol": [4, 0, 8, 7, "komnata_krola", "Komnata króla"], "krolowa": [12, 0, 6, 7, "komnata", "Komnata królowej"], "wieza": [18, 2, 5, 5, "straznica", "Wejście na wieżę"],
			"podest": [0, 4, 4, 6, "podest", "Piętro zamku"], "korytarz": [4, 7, 17, 2, "galeria", "Korytarz komnat"],
			"goscie": [4, 9, 6, 5, "komnata", "Komnata dworska"], "gabinet": [10, 9, 5, 5, "gabinet", "Gabinet szambelana"], "damy": [15, 9, 6, 5, "salon", "Salon dam dworu"]},
			"doors": [[4, 7, "w", "luk"], [4, 8, "w", "luk"], [8, 7, "n", "ozdobne"], [15, 7, "n", "ozdobne"], [12, 3, "w", "drzwi"], [19, 7, "n", "drzwi", "wieza"],
				[7, 9, "n", "ozdobne", "zajety"], [12, 9, "n", "ozdobne"], [18, 9, "n", "luk"]],
			"stairs": [[0, 4, "dol", 0]]}]},
	"zamek_2": {"exit": [10, 21], "arcade": "ogrod", "levels": [
		{"rooms": {
			"skarbiec": [0, 0, 6, 4, "skarbiec", "Skarbiec"], "tronowa": [6, 0, 9, 9, "tron", "Sala tronowa"], "kaplica": [15, 3, 7, 6, "kaplica", "Kaplica zamkowa"],
			"biblioteka": [0, 4, 6, 5, "biblioteka", "Biblioteka"], "polnoc": [4, 9, 13, 2, "galeria", "Krużganek północny"],
			"jadalnia": [0, 9, 4, 6, "jadalnia", "Jadalnia"], "kuchnia": [0, 15, 4, 5, "kuchnia", "Kuchnia zamkowa"],
			"zachod": [4, 11, 2, 10, "galeria", "Krużganek zachodni"], "ogrod": [6, 11, 9, 6, "ogrod", "Różany dziedziniec"], "wschod": [15, 11, 2, 8, "galeria", "Krużganek wschodni"],
			"hol": [6, 17, 9, 5, "hol_zamku", "Hol"], "straznica": [17, 9, 5, 5, "straznica", "Izba straży"], "zbrojownia": [17, 14, 5, 5, "zbrojownia", "Zbrojownia"]},
			"doors": [[4, 11, "n", "otwarte"], [5, 11, "n", "otwarte"], [15, 11, "n", "otwarte"], [16, 11, "n", "otwarte"], [10, 9, "n", "luk"], [11, 9, "n", "luk"],
				[6, 20, "w", "luk"], [15, 18, "w", "luk"], [5, 9, "n", "ozdobne"], [16, 9, "n", "luk"], [2, 4, "n", "krata", "skarbiec"], [4, 10, "w", "luk"], [4, 16, "w", "drzwi"],
				[2, 15, "n", "drzwi"], [17, 12, "w", "drzwi"], [17, 16, "w", "drzwi"]],
			"stairs": [[6, 17, "gora", 1]]},
		{"rooms": {
			"podest": [0, 3, 4, 7, "podest", "Piętro zamku"], "krol": [4, 0, 7, 7, "komnata_krola", "Komnata władcy"], "gabinet": [11, 0, 5, 5, "gabinet", "Gabinet szambelana"],
			"korytarz": [4, 7, 7, 2, "galeria", "Korytarz komnat"], "salon": [11, 5, 6, 5, "salon", "Salon dworski"], "damy": [4, 9, 7, 5, "komnata", "Komnata dam dworu"],
			"wieza": [11, 10, 5, 4, "straznica", "Wejście na wieżę"]},
			"doors": [[4, 7, "w", "luk"], [4, 8, "w", "luk"], [7, 7, "n", "ozdobne"], [11, 7, "w", "luk"], [13, 5, "n", "ozdobne"], [7, 9, "n", "ozdobne"], [13, 10, "n", "drzwi", "wieza"]],
			"stairs": [[0, 3, "dol", 0]]}]},
	"warownia_1": {"exit": [5, 11], "levels": [
		{"rooms": {
			"magazyn": [0, 0, 5, 4, "magazyn", "Magazyn"], "narady": [5, 0, 6, 4, "gabinet", "Izba narad"], "sala": [0, 4, 11, 8, "warownia", "Sala dowódcy"],
			"koszary": [11, 1, 6, 6, "koszary", "Koszary"], "zbrojownia": [11, 7, 6, 5, "zbrojownia", "Zbrojownia"]},
			"doors": [[3, 4, "n", "drzwi", "magazyn"], [8, 4, "n", "luk"], [11, 5, "w", "luk"], [11, 9, "w", "drzwi"]],
			"stairs": [[0, 4, "dol", 1]]},
		{"rooms": {
			"korytarz": [0, 0, 12, 4, "loch", "Loch warowni"], "cela_1": [2, 4, 3, 3, "cela", "Pusta cela"], "cela_2": [5, 4, 3, 3, "cela", "Cela przemytnika"], "cela_3": [8, 4, 3, 3, "cela", "Cela"]},
			"doors": [[3, 4, "n", "krata"], [6, 4, "n", "krata", "cela"], [9, 4, "n", "krata", "cela"]], "stairs": [[0, 0, "gora", 0]]}]},
}

## Wystrój: [ściana, podłoga, odcień ścian]. Budynki tego samego rodzaju biorą kolejne pozycje, więc różnią się też wyglądem.
const LOOKS := {
	"karczma": [["karczma", "deski", Color.WHITE], ["krata", "jasna", Color(1.0, 0.95, 0.86)], ["mur", "deski", Color(0.95, 1.02, 0.9)],
		["boazeria", "parkiet", Color(0.96, 0.84, 0.76)], ["kamien", "kamien", Color(0.9, 0.93, 1.0)], ["tynk", "cegla", Color(1.05, 0.95, 0.8)]],
	"dom": [["tynk", "deski", Color.WHITE], ["mur", "jasna", Color(0.96, 1.0, 0.92)], ["krata", "deski", Color(1.0, 0.94, 0.85)], ["boazeria", "jasna", Color(0.82, 0.95, 1.0)],
		["karczma", "cegla", Color.WHITE], ["boazeria", "parkiet", Color(0.92, 1.0, 0.84)], ["kamien", "deski", Color(1.0, 0.97, 0.92)]],
	"kuznia": [["kamien", "kamien", Color.WHITE], ["mur", "cegla", Color(0.95, 0.9, 0.86)]],
	"ratusz": [["boazeria", "szachy", Color(0.95, 0.9, 0.8)], ["mur", "parkiet", Color(1.0, 0.98, 0.94)], ["zamek", "plyty", Color(1.05, 1.0, 0.92)]],
	"katedra": [["zamek", "szachy", Color(1.0, 1.0, 1.04)], ["zamek", "plyty", Color(1.06, 1.0, 0.9)]],
	"gildia": [["krata", "deski", Color.WHITE], ["boazeria", "parkiet", Color(0.86, 1.0, 0.92)], ["krata", "jasna", Color(0.95, 0.98, 1.0)]],
	"zamek": [["zamek", "plyty", Color.WHITE], ["zamek", "szachy", Color(1.02, 1.0, 0.92)], ["zamek", "plyty", Color(0.9, 0.97, 1.08)], ["zamek", "szachy", Color(0.97, 0.97, 0.93)]],
	"warownia": [["kamien", "kamien", Color(0.9, 0.93, 1.0)]],
}
## Barwy sztandarów i dywanów: kolejne miasta mają różne.
const CLOTHS: Array[Color] = [Color(0.62, 0.13, 0.17), Color(0.16, 0.27, 0.56), Color(0.15, 0.42, 0.26), Color(0.42, 0.18, 0.5), Color(0.68, 0.42, 0.1), Color(0.12, 0.42, 0.46)]


## Plan dla budynku: {id, look, cloth, seed, exit, levels...}. Ten sam budynek ma zawsze ten sam plan.
static func pick(room: String, place: String, door := Vector2.ZERO) -> Dictionary:
	var kind := room
	if room == "warownia" and place.begins_with("Zamek"):
		kind = "zamek"
	var choices := PLANS.keys().filter(func(id: String) -> bool: return id.get_slice("_", 0) == kind)
	# domy mieszkańców mają wspólną nazwę, więc rozróżnia je miejsce drzwi
	var number := _number(kind, place) if kind != "dom" else absi(hash([place, Vector2i(door)])) % 997
	var looks: Array = LOOKS[kind]
	var id: String = choices[number % choices.size()]
	var plan: Dictionary = (PLANS[id] as Dictionary).duplicate()
	plan["id"] = id
	plan["kind"] = kind
	plan["look"] = looks[(number / choices.size() + number) % looks.size()]
	plan["cloth"] = CLOTHS[number % CLOTHS.size()]
	plan["seed"] = hash([place, number])
	return plan


static func has(room: String) -> bool:
	return LOOKS.has(room)


## Numer budynku wśród podobnych: po kolei z mapy, dzięki czemu sąsiednie miasta mają inne wnętrza.
static func _number(kind: String, place: String) -> int:
	var number := 0
	for item: Array in WorldMap.BUILDINGS:
		var same: bool = item[3] == kind or kind == "zamek" and item[3] == "warownia" and String(item[4]).begins_with("Zamek")
		if same:
			number += 1
			if item[4] == place:
				return number
	return 0


## Wspólny odcień muru dla ogrodu i krużganków.
static func arcade(plan: Dictionary, level: Dictionary) -> Array:
	var doors: Array = (level["doors"] as Array).duplicate()
	var inner: Array = level["rooms"].get(plan.get("arcade", ""), [])
	if inner.is_empty():
		return doors
	var area := Rect2i(inner[0], inner[1], inner[2], inner[3])
	for x in range(area.position.x + 1, area.end.x - 1, 2):
		doors.append([x, area.position.y, "n", "luk"])
		doors.append([x, area.end.y, "n", "luk"])
	for y in range(area.position.y + 1, area.end.y - 1, 2):
		doors.append([area.position.x, y, "w", "luk"])
		doors.append([area.end.x, y, "w", "luk"])
	return doors
