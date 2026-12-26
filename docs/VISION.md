# VISION — Rozporczak (MVP: „Stardew pod mikroskopem”)

Hak: **utrzymanie**. Farma zależy od wody, którą sam poprowadziłeś. Rytm dnia to „wróć przed suszą”, a progres widać w świecie.
Pętle, ryzyka nudy, exploity i obowiązujące wytyczne W1–W11 opisuje [`LOOPS.md`](LOOPS.md).

> Wizja z początku projektu. Część szczegółów zmieniła się w trakcie: linienie i młode wróciły, sen jest dopiero wieczorem, a jedzenie liczymy w kęsach. Lista zmian: [`SPEC.md` §0.4](SPEC.md#04-co-gra-robi-inaczej).

## Zasada spinająca
**Glony odrastają tylko tam, gdzie jest wilgotno.** Farma to hydraulika: przekopujesz kanał, woda zalewa półkę, a następnego dnia rosną glony. Woda jest jedynym prawdziwym limitem farmy (W1).

## Świat
- **Skończona kępka** (~12×6 ekranów, cała w pamięci). Z bazy wszędzie dojdziesz w 60–90 s.
- **Gradient pionowy**: Korona (jasna, sucha, wietrzna) → Gęstwina → Podłoże (ciemne, wilgotne). Granice są poszarpane, bez pasów.
- **Materiały z szumu**, głębiej więcej twardych:

  | materiał | kopanie | woda | wygląd |
  |---|---|---|---|
  | miękki torf/mech | od startu | wsiąka | ciepły, miękki |
  | filc ryzoidów | Sztylety II | stoi | ciemny, włóknisty |
  | ziarno kwarcu | nigdy (szkielet świata) | stoi | jasny, piaskowy |

- **Bramy postępu to stemple**: autorskie komory w zamkniętej skorupie, nie szum (W7).

## Fizyka (czytelne reguły, część rzeczy niemożliwa)
- Niesporczak nie skacze, wspina się do 62°.
- **Pędzel przenosi masę.** Kopanie daje masę (udźwig 24 jednostki, kilka rodzajów materiału), lepienie ją oddaje (tama, rampa, łatka). Nic nie znika (W2). Kopanie kosztuje brzuch (W3).
- Woda płynie w dół i wyrównuje poziom. Otwarta paruje w suszy. Na torfie wsiąka, na filcu i kwarcu stoi.
- Wilgoć sięga 2 komórki od wody (W5).

## Glony
- Kępka ma losową masę (dzika: 6–14 µg). Przytrzymujesz przycisk i skubiesz kęsami, a kępka widocznie maleje.
- Ostatnie ~20% to **zalążek**: zjeść (kępka ginie), zostawić (odrośnie) albo przenieść i posadzić (W4).
- Dzika kępka odrasta wolno (3 dni). Posadzona w wilgoci odrasta w 1 dzień, a pielęgnowana rośnie do większego capu.

## Ekonomia
Jedna waluta: µg glonów. Brzuch ma 12 µg, spiżarnia 40 µg.
Wydatki:
- kopanie;
- noc: 3 µg gracz, 2 µg każdy obudzony domownik;
- karmienie beczułki 2.

Więcej domowników oznacza wyższe utrzymanie, więc farma musi rosnąć (szczegóły w [`LOOPS.md`](LOOPS.md)).

## Dzień (~5 min)
Ranek z pogodą dnia (deszcz / rosa / wiatr) → dzień → wysychanie (złote światło, kałuże opadają) → **susza = sen**.
- W schronie: przeskok, wzrost, zapis. Sen można zacząć w każdej chwili.
- Poza schronem: beczułka na miejscu, brzuch przepada, budzisz się później.

## Mapa
Mgła wojny, przesuwanie myszką i znaczniki (dom, schron, uprawy, misy). Mapa pokazuje stan upraw, poziom wody, pogodę dnia i to, czy zdążysz do schronu. Naturalne nisze można zająć jako schron.

## Progres: 3 uśpione beczułki („Dom Kultury”)
1. Blisko: doprowadź wodę do suchej komory → **Sztylety II** (filc).
2. Za filcem: posadź świecącą grzybnię i nakarm ją (20 µg) → **nasiona torfowca** (uszczelniają, trzymają wilgoć).
3. Głęboko: odetkaj Źródło → **szybka podróż**, a potem finał roku: **Wielka Susza** (3 dni bez deszczu).

Obudzona beczułka zostaje domownikiem z kosztem utrzymania. Kryptobioza nie niszczy bazy. Wielka Susza testuje wilgoć, nie zapas jedzenia. Wynik roku (co przetrwało) przechodzi na kolejny rok.

## Wycięte z MVP (wraca później)
- wrogowie (nicienie, Milnesium);
- miejscówki-lochy (truchło chrząszcza, Wylinka Pradawnego);
- drzewko rozwoju, linienie i jajka z wylinek, maluchy-pracownicy;
- okrzemki i cysty;
- ulepszenia +X%;
- budowanie własnych schronów;
- kapilarne podciąganie wody;
- porwanie przez wiatr.
