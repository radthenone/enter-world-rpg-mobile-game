class_name IndoorLines
extends RefCounted
## Kto mieszka i pracuje we wnętrzach oraz co mówi. Klucz to rola nadana postaci w RoomDecor.

## Kto nie śpi w nocy: karczma, straże, modlitwy i okienka gildii.
const NIGHT_SHIFT: Array[String] = ["karczmarz", "mistrz", "szambelan", "krol", "krolowa", "sluzaca_karczmy", "podrozny", "bard", "szeptacz",
	"okienko_1", "okienko_2", "okienko_3", "straz", "straz_zamku", "gwardia", "zolnierz", "straznik_wiary", "mnich_katedry", "klucznik", "wiezien"]
## Kto ma w swoim pokoju łóżko albo pryczę i nocą w nich leży. Służba nie kładzie się w cudzych.
const IN_BED: Array[String] = ["domownik", "rzemieslnik_dom", "gosc_pokoju", "zolnierz", "wiezien"]
const WOKEN: Array[String] = ["Hę? Co? Nie śpię, nie śpię…", "Aaa… Która to godzina? No, mów, skoro już stoję.", "Oby to było ważne. Śnił mi się pieczony gęsior.",
	"Ciszej, ludzie śpią! Czego potrzebujesz?", "Mmm… jeszcze chwilkę. Ach, to ty."]

## Rola: [podpis, kwestie...].
const ROLES := {
	# gospodarze z własnymi oknami rozmowy
	"karczmarz": ["Karczmarz", "Siadaj, siadaj!"],
	"mistrz": ["Mistrz gildii", "Kartki wiszą na tablicy."],
	# ulica
	"straz_bramy": ["Strażnik bramy", "Bez awantur w mieście.", "Brama jest pod dobrą strażą.", "Do zamku tylko za opłatą albo z przepustką.", "Uważaj na karety. Nie zawsze hamują.", "Jak zobaczysz coś z zębami, wołaj."],
	"kupiec_bron": ["Handlarz bronią", "Wróć, gdy stępisz to, co masz."],
	"kupiec_zbroja": ["Handlarz zbrojami", "Dobra zbroja nie szeleści."],
	"kupiec_stroje": ["Krawcowa", "Szew podwójny, słowo daję."],
	"kupiec_bizuteria": ["Jubiler", "Złoto nie pyta, skąd jest."],
	"kupiec_ziola": ["Zielarka", "Nie wąchaj tego. Za późno."],
	"kupiec_jadlo": ["Przekupka", "Jabłka, cebula, chleb!"],
	"kupiec_starocie": ["Handlarz starociami", "Wszystko ma swoją historię, a ja ją zmyślam."],
	# karczma
	"sluzaca_karczmy": ["Dziewka karczemna", "Uważaj, gorące! Kto zamawiał gulasz?", "Przy szynkwasie szybciej się doczekasz.", "Na górze ciepło i czysto. Klucze ma gospodarz.", "Tamci w kącie od rana grają w kości."],
	"podrozny": ["Podróżny", "Trzy dni w siodle. Tyłek mam jak z drewna.", "Na trakcie coraz więcej wilków. Nie chodź sam po lesie.", "Dobre piwo, uczciwa cena. Rzadkość.", "Szukam kogoś, kto zna drogę przez bagna."],
	"bard": ["Bard", "Zagrałbym, ale lutnia rozstrojona, a słuchacze jeszcze bardziej.", "O tobie też kiedyś ułożę pieśń. Tylko zrób coś, co się rymuje.", "Za kufel opowiem, za dwa zaśpiewam, za trzy przestanę."],
	"szeptacz": ["Nieznajomy", "Ciszej. Ściany mają uszy, a karczmarz jeszcze większe.", "Nie widziałeś mnie tutaj. Ja ciebie też nie.", "W lochach leży więcej złota niż w królewskim skarbcu."],
	"kucharka": ["Kucharka", "Ręce precz od garnka! Jeszcze pół godziny.", "Sól się kończy, a goście nie.", "Sekret gulaszu? Cierpliwość i dużo cebuli.", "Jak chcesz pomóc, to obieraj."],
	"sluzaca_kuchni": ["Pomocnica kuchenna", "Król znowu chce pieczeń. Trzeci dzień z rzędu.", "Od świtu szoruję te kotły.", "Zanieś komuś innemu te brudne buty, proszę."],
	"gosc_pokoju": ["Gość", "Hej, to mój pokój! No dobrze, drzwi były otwarte.", "Materac twardy, ale dach nie cieknie.", "Rano ruszam dalej. O ile wstanę.", "Ktoś za ścianą chrapie jak niedźwiedź."],
	# domy
	"domownik": ["Domownik", "O, gość! Wytrzyj buty i siadaj.", "Skromnie tu, ale swoje.", "Masz może wieści z sąsiedniego miasta?", "Dach przecieka tylko wtedy, gdy pada.", "Nie mamy wiele, ale chlebem się podzielimy."],
	"rzemieslnik_dom": ["Rzemieślnik", "Nie dotykaj, świeżo klejone.", "Dobre krzesło ma cztery równe nogi. Reszta to ozdoby.", "Zamówień mam do wiosny."],
	# kuźnia
	"kowal": ["Kowal", "Mów głośniej, trzydzieści lat przy młocie!", "Żelazo trzeba kuć, póki gorące. Ludzi też.", "Dobry miecz poznasz po dźwięku. Słuchaj.", "Ostrzę wszystko oprócz języków."],
	"czeladnik": ["Czeladnik", "Majster mówi, że za rok wykuję własny miecz.", "Miechy, węgiel, miechy, węgiel. I tak cały dzień.", "Uważaj na iskry!"],
	"platnerz": ["Płatnerz", "Ta zbroja była na trzech wojnach. Wróciła z każdej.", "Tarczę dobiera się do ręki, nie do koloru.", "Przymierzyć można, pobrudzić nie."],
	# ratusz
	"burmistrz": ["Burmistrz", "Witaj w ratuszu. Miasto stoi otworem, kasa miejska nie.", "Podatki niskie, mury wysokie. Tak rządzę.", "Gildia robi dobrą robotę. Zgłoś się tam, jeśli szukasz zajęcia.", "Rada obraduje od rana. Na razie ustalono, że trwa obrada."],
	"rajca": ["Rajca", "Proponuję głosować nad tym, czy głosować.", "Most trzeba naprawić. Mówię to od siedmiu lat.", "Kupcy skarżą się na bandytów na trakcie."],
	"petent": ["Petent", "Przyszedłem w sprawie płotu. Wczoraj.", "Mówili, że to tylko jeden podpis."],
	"petentka": ["Petentka", "Sąsiad przesunął miedzę o trzy kroki. Mam świadków!", "Kolejka była dłuższa. Reszta się poddała."],
	"woźny": ["Woźny", "Sala obrad prosto. Kancelaria dalej. Buty wycierać.", "Na piętrze gabinet burmistrza. Pukać dwa razy."],
	"pisarz": ["Pisarz", "Imię, nazwisko, sprawa. W trzech kopiach.", "Atrament zamarza, a petenci nie.", "Tę księgę zaczął jeszcze mój dziadek."],
	# straż
	"straz": ["Strażnik", "Odpoczywam między wartami. Nie przeszkadzaj.", "Kości? Jakie kości? Nikt tu nie gra.", "Dowódca kazał polerować hełmy. Znowu.", "W nocy słychać wycie od strony cmentarza."],
	"straz_zamku": ["Strażnik zamkowy", "Chodź, dokąd wolno. Zamknięte drzwi są zamknięte z powodu.", "Sala tronowa jest na północ od ogrodu.", "Nie biegaj po krużgankach.", "Broń trzymaj w pochwie, gdy stajesz przed królem."],
	"zolnierz": ["Żołnierz", "Służba nie drużba, ale karmią.", "Z tych murów widać dym za przełęczą.", "Kiedy ostatnio spałem? A jaki mamy dzień?"],
	"dowodca": ["Dowódca warowni", "Warownia stoi od dwustu lat i przy mnie nie padnie.", "Potrzebuję ludzi, którzy wracają z patroli.", "Zejdziesz do lochu, nie karm więźniów."],
	"porucznik": ["Porucznik", "Na mapie wszystko wygląda prosto.", "Tu stoją nasi, a tam nie wiemy kto. To jest problem."],
	"klucznik": ["Klucznik", "Siedemnaście kluczy i ani jednego zapasowego.", "Nie podchodź do krat. Gryzą.", "Ta pusta cela czeka na kogoś ciekawskiego."],
	"wiezien": ["Więzień", "Jestem niewinny! No, prawie.", "Masz może klucz? Albo chociaż chleb?", "Szczur ma na imię Baltazar. Przywitaj się.", "To była tylko jedna kura."],
	# katedra
	"kaplan": ["Kapłan", "Wejdź w pokoju. Światło nie pyta, skąd idziesz.", "Złóż broń w sercu, nie na progu.", "W krypcie śpią założyciele. Mów tam ciszej.", "Kto wraca z lochów, często zaczyna się modlić."],
	"mnich_katedry": ["Mnich", "Czterdzieści świec i każda gaśnie o innej porze.", "Cisza też jest modlitwą.", "Dzwon bije sam, gdy na bagnach wstaje mgła."],
	"modlaca": ["Modląca się", "Za syna, co służy w straży.", "Cicho, proszę.", "Zapal świecę za tych, co nie wrócili."],
	"straznik_wiary": ["Strażnik wiary", "Pilnuję spokoju tego miejsca.", "Umarli powinni leżeć. Na cmentarzu coraz częściej wstają."],
	"kapelan": ["Kapelan", "Krótka modlitwa przed długą drogą nie zaszkodzi.", "Ta kaplica pamięta pierwszych władców.", "Poległym należy się pamięć, żywym odwaga."],
	"grabarz": ["Opiekun krypty", "Tych tutaj znam lepiej niż żywych.", "Nie opieraj się o płytę. Bywa, że ktoś odpuka.", "Pilnuję, żeby nikt nie wchodził. I żeby nikt nie wychodził."],
	# gildia
	"okienko_1": ["Urzędniczka gildii", "Następny! Zgłoszenia zleceń przyjmuję tutaj.", "Najpierw kartka z tablicy, potem okienko.", "Proszę nie opierać miecza o ladę."],
	"okienko_2": ["Urzędnik gildii", "Wypłaty? Tak, po okazaniu dowodu wykonania.", "Uszy goblinów liczymy parami.", "Pieczęć, podpis, złoto. W tej kolejności."],
	"okienko_3": ["Urzędniczka gildii", "Rangi i awanse to u mnie.", "Zanim weźmiesz trudne zlecenie, spójrz na pieczęć.", "Regulamin wisi obok tablicy. Nikt go nie czyta."],
	"sekretarz": ["Sekretarz", "Mistrz jest na sali. Zawsze jest na sali.", "Listy od trzech miast i wszystkie pilne."],
	"lowca": ["Łowca zleceń", "Biorę tylko te, z których się wraca.", "Na cmentarz idź z kimś. Kości nie lubią samotnych.", "Ta kartka wisi tu od miesiąca. Ciekawe dlaczego.", "Mapa, jedzenie, zapasowe buty. Reszta to szczęście."],
	"weteran": ["Weteran", "Kiedyś i ja zaczynałem od szczurów.", "Blizny goją się szybciej niż duma.", "Najgroźniejszy potwór? Pewność siebie."],
	"nowicjuszka": ["Nowicjuszka", "Dziś moje pierwsze zlecenie! Chyba. Jeśli się odważę.", "Czy goblin naprawdę jest taki mały?", "Mistrz mówi, że mam potencjał. I dziurę w bucie."],
	"trener": ["Trener", "Łokieć niżej, tarcza wyżej!", "Manekin nie oddaje. Ciesz się, póki możesz.", "Sto pchnięć dziennie i pogadamy."],
	"uczen": ["Uczeń", "Osiemdziesiąt siedem, osiemdziesiąt osiem...", "Ten manekin krzywo na mnie patrzy."],
	"bibliotekarz": ["Bibliotekarz", "Książek nie zaginamy. Rogów smoków też nie.", "Szukasz czegoś o lochach? Trzecia półka, dział strasznych pomyłek.", "Ciszej. Kroniki śpią.", "Najstarsza mapa pokazuje miasto, którego już nie ma."],
	# zamek
	"szambelan": ["Szambelan"],
	"gwardia": ["Gwardzista", "Trzy kroki od tronu. Nie bliżej.", "Patrzę na ręce, nie na twarze.", "Król słucha, gwardia pamięta."],
	"dama": ["Dama dworu", "Ten płaszcz widział więcej błota niż balów, prawda?", "Królowa lubi opowieści o odległych miastach.", "Na dworze szepty niosą się szybciej niż konie."],
	"dama_ogrod": ["Dama dworu", "Tu najlepiej słychać fontannę, a najgorzej plotki.", "Róże kwitną nawet wtedy, gdy wojna za murami."],
	"dworka": ["Dworka", "Widziałeś, kto siedział wczoraj obok posła?", "Ćwiczymy taniec na jesienny bal.", "Podobno na wieży straszy. Dlatego jest zamknięta."],
	"dworzanin": ["Dworzanin", "Ukłon głębszy o dwa palce i będzie po dworsku.", "Na zamku każdy czegoś chce. Najczęściej ciszy.", "Uczta dziś wieczorem. Zaproszeni ci, co zawsze."],
	"poeta": ["Nadworny poeta", "Szukam rymu do słowa „rycerz”. Od wtorku.", "Fontanna szemrze lepiej niż moje wiersze."],
	"ogrodnik": ["Ogrodnik", "Nie depcz trawy. Ta trawa jest starsza od ciebie.", "Różom trzeba ciszy i końskiego nawozu.", "Królowa sama sadziła to drzewo."],
	"posel": ["Poseł", "Czekam na posłuchanie trzeci dzień. Krzesło już mnie poznaje.", "Moje miasto prosi o straż na trakcie."],
	"pisarz_zamku": ["Pisarz zamkowy", "Rozkaz, pieczęć, goniec. I tak do północy.", "Szambelan zna każdy klucz w tym zamku."],
	"sluzaca_zamku": ["Służąca", "Trzydzieści komnat do zamiecenia i jedna miotła.", "Goście śpią w komnacie obok holu. Klucz ma szambelan.", "Tylko nie wchodź w butach na dywan!"],
	"sluzaca_krola": ["Pokojówka króla", "Król sypia mało. Świece palą się do rana.", "Nie powinno cię tu być. Ale ja nic nie widziałam."],
	"sluzaca_jadalni": ["Służąca", "Srebro policzone. Uprzedzam.", "Zaraz podajemy. Proszę nie siadać na miejscu gospodarza."],
	"krol": ["Król", "Podejdź. Dobrych ludzi zawsze tu wysłucham.", "Drogi mojego królestwa mają być bezpieczne. Potrzebuję do tego odważnych.", "Korona jest cięższa, niż wygląda.", "Skarbiec zamknięty, ale zasługi pamiętam."],
	"krolowa": ["Królowa", "Witaj na zamku. Obejrzyj ogród, zanim słońce zajdzie.", "Mąż myśli o wojskach, a ja o ludziach, którzy w nich służą.", "Opowiedz mi kiedyś, co widziałeś w lochach."],
}


static func title(role: String) -> String:
	return ROLES[role][0]


static func pick(role: String) -> String:
	var lines: Array = (ROLES[role] as Array).slice(1)
	return lines.pick_random()
