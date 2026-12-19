# Bike Sharing Demand Prediction (MATLAB)

Predikcia hodinového dopytu po zdieľaných bicykloch na základe dennej doby, dňa v týždni, sezóny a poveternostných podmienok s použitím stromových regresných modelov (**Random Forest / Bagged Trees** a **Gradient Boosting / LSBoost**) a **chronologického rozdelenia dát (80 % / 20 %)**.

> **Poznámka k odovzdaniu:** Pred zverejnením repozitára doplňte svoje meno do súboru `LICENSE` (prípadne do spodnej časti tohto súboru) a presnú verziu MATLABu získanú príkazom `ver`.

---

## Štruktúra repozitára

```text
bike-sharing-demand-prediction-matlab/
├── README.md                                  # Opis projektu, výsledky a návod na spustenie
├── LICENSE                                    # Licencia MIT (vzťahuje sa na kód projektu)
├── .gitignore                                 # Ignorované súbory (MATLAB, Windows, macOS)
├── src/
│   └── bike_sharing_prediction.m              # Kompletný MATLAB skript (sekcie 1 – 12)
├── data/
│   ├── README.md                              # Slovník atribútov a kvalita dát
│   ├── hour.csv                               # Hlavný hodinový dataset (17 379 × 17)
│   └── day.csv                                # Doplnkový denný dataset (731 × 16)
├── results/
│   ├── fig01_vyhodnotenie_predikcie.png       # Figure 1: 7-dňový priebeh a korelačný graf
│   ├── fig02_dolezitost_rf_pdp_hr.png         # Figure 2: Dôležitosť (RF) a PDP pre hr
│   ├── fig03_rozsirena_analyza_atributov.png  # Figure 3: Dôležitosť (GB), PDP atemp/weathersit, hr × workingday
│   ├── fig04_chronologicke_rozdelenie.png     # Figure 4: Chronologický split 80 % / 20 %
│   ├── fig05_heatmapa_dopytu.png              # Figure 5: Heatmapa priemerného dopytu (hr × weekday)
│   ├── fig06_pdp_sezona.png                   # Figure 6: Parciálna závislosť pre season
│   ├── fig07_analyza_rezidui.png              # Figure 7: Boxplot rezíduí GB podľa hodiny dňa
│   ├── fig08_konvergencia_rmse.png            # Figure 8: Konvergencia RMSE vs. počet stromov
│   ├── console01_metriky_a_demo1.png          # Konzola: rozsah splitu, metriky a Demonštrácia 1
│   └── console02_demo2_scenare.png            # Konzola: Demonštrácia 2 (vlastné scenáre)
└── docs/
    └── README.md                              # Miesto na vloženie PDF dokumentácie a prezentácie
```

---

## Požiadavky a spustenie

* **Softvér:** MATLAB *(doplňte svoju verziu cez príkaz `ver`)*
* **Toolbox:** **Statistics and Machine Learning Toolbox** (`fitrensemble`, `templateTree`, `predictorImportance`, `plotPartialDependence`, `loss`, `boxplot`, `groupsummary`, `heatmap`)

### Postup spustenia
1. Naklonujte repozitár alebo rozbaľte ZIP archív.
2. Otvorte MATLAB a spustite skript `src/bike_sharing_prediction.m`.
3. Skript automaticky načíta `../data/hour.csv` vzhľadom na umiestnenie skriptu (prípadne hľadá `hour.csv` v aktuálnom priečinku alebo otvorí dialóg `uigetfile`).

---

## Dataset a príprava dát

Použitý je verejný dataset **Bike Sharing Dataset** (obdobie `2011-01-01` až `2012-12-31`, celkový súčet výpožičiek: `3,292,679` v oboch súboroch). Podrobný slovník premenných je v [`data/README.md`](data/README.md).

| Parameter | `day.csv` | `hour.csv` *(použitý na modelovanie)* |
| :--- | :---: | :---: |
| Rozmer (`riadky × stĺpce`) | `731 × 16` | `17,379 × 17` |
| Chýbajúce (`NaN`) / duplicitné riadky | `0 / 0` | `0 / 0` |
| Priemer `cnt` (± smer. odch.) | `4,504.35 ± 1,937.21` | `189.46 ± 181.39` |
| Medián `cnt` | `4,548` | `142` |
| Korelácia `temp` vs. `atemp` | `0.9917` | `0.9877` |

### Predspracovanie a prevencia úniku dát (*Data Leakage*)
* Odstránené stĺpce: `instant`, `dteday` (ID/dátum — `dteday` sa ukladá bokom len na kontrolu rozsahov), `casual` a `registered` (ich súčet sa presne rovná cieľovej premennej `cnt`).
* Konverzia kategoriálnych premenných na typ `categorical`: `season`, `yr`, `mnth`, `hr`, `holiday`, `weekday`, `workingday`, `weathersit`.
* **Overené kódovanie `season` v dátach:** `1` = zima (`21. 12. – 20. 3.`), `2` = jar (`21. 3. – 20. 6.`), `3` = leto (`21. 6. – 22. 9.`), `4` = jeseň (`23. 9. – 20. 12.`).
* **Kvalita dát (`hour.csv`):** chýba `165` hodín oproti `17 544`, `22` hodín má `hum = 0` (všetky dňa `2011-03-10`), `2180` záznamov (`12.54 %`) má `windspeed = 0`, kategória `weathersit = 4` sa vyskytuje iba `3`-krát (všetky v trénovacej množine).

### Chronologické rozdelenie (bez náhodného premiešania)
* **Trénovacia množina (`1:13903`, 80,00 %):** `2011-01-01` – `2012-08-07` (priemer `174.64`, max `957`)
* **Testovacia množina (`13904:17379`, 20,00 %, `3476` hodín):** `2012-08-07` – `2012-12-31` (priemer `248.75`, max `977`)
* Testovacia množina neobsahuje jar (`season = 2`) a má `6` záznamov nad trénovacím maximom (`957`).

---

## Dosiahnuté výsledky

Výsledky pochádzajú zo skutočného behu v MATLABe (`results/console01_metriky_a_demo1.png`):

| Model / experiment | Počet prediktorov | MAE [bicyklov/h] | RMSE [bicyklov/h] |
| :--- | :---: | :---: | :---: |
| **Random Forest** (`Bag`, 100 stromov, `MinLeafSize = 5`)* | 12 | `67.66` | `100.21` |
| **Gradient Boosting** (`LSBoost`, 150 stromov, `MaxNumSplits = 15`, `LearnRate = 0.1`) | 12 | `52.72` | `78.34` |
| **Gradient Boosting bez `yr`** *(medziročný trend odstránený)* | 11 | `89.85` | `126.45` |
| **Gradient Boosting bez `atemp`** *(odstránená kolinearita)* | 11 | **`51.27`** | **`76.42`** |

*\*Pozn.: V základnom nastavení `templateTree` bez parametra `NumVariablesToSample` ide o klasické **Bagged Decision Trees**. Pre striktný Random Forest je v skripte uvedený komentár na doplnenie `'NumVariablesToSample', floor(numel(predictors)/3)`.*

### Demonštrácia na nepoznaných vzorkách (`XTest`)

| Dátum | `hr` | `weekday` | `season` | `weathersit` | `temp` | Skutočný `cnt` | Pred. RF | Pred. GB | Chyba GB (`y - ŷ`) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `2012-08-07` | 12 | 2 | 3 | 2 | 0.80 | 283 | 277.1 | 281.8 | 1.2 |
| `2012-08-09` | 13 | 4 | 3 | 1 | 0.86 | 281 | 271.0 | 274.3 | 6.7 |
| `2012-08-15` | 19 | 3 | 3 | 1 | 0.70 | 649 | 543.3 | 542.3 | 106.7 |
| `2012-08-28` | 7 | 2 | 3 | 2 | 0.66 | 269 | 399.1 | 387.3 | -118.3 |
| `2012-09-18` | 3 | 2 | 3 | 2 | 0.62 | 6 | 23.3 | 3.8 | 2.2 |
| `2012-10-08` | 23 | 1 | 4 | 2 | 0.40 | 69 | 78.1 | 63.5 | 5.5 |
| `2012-10-31` | 7 | 3 | 4 | 2 | 0.30 | 337 | 207.7 | 273.4 | 63.6 |
| `2012-11-21` | 4 | 3 | 4 | 1 | 0.28 | 10 | 13.4 | 9.8 | 0.2 |

### Demonštrácia na vlastných scenároch

| Scenár | `hr` | `weekday` | `season` | `weathersit` | `temp` | Pred. RF | Pred. GB |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Ranná pracovná špička (jar, jasno) | 8 | 1 | 2 | 1 | 0.65 | 613.5 | 666.3 |
| Víkendové popoludnie (jar, jasno) | 14 | 6 | 2 | 1 | 0.72 | 536.3 | 550.0 |
| Daždivá jesenná noc (jeseň, dážď/sneh) | 22 | 3 | 4 | 3 | 0.25 | 69.7 | 44.5 |

---

## Prehľad grafov (`results/`)

> **Poznámka k archivovaným snímkam:** Súbory v `results/` pochádzajú zo zachyteného spustenia pred opravou popiskov v skripte — preto má `fig01` v spodnom korelačnom grafe ešte `Random Forest` (opravený skript zobrazuje `Gradient Boosting`) a `fig06` má na osi X posunuté textové menovky sezón (`1 = jar ... 4 = zima` namiesto správneho `1 = zima, 2 = jar, 3 = leto, 4 = jeseň`). Po opätovnom spustení `src/bike_sharing_prediction.m` ich môžete nahradiť aktualizovanými exportmi.

### Obr. 1 – Vyhodnotenie predikcie dopytu (`Figure 1`)
![Vyhodnotenie predikcie dopytu](results/fig01_vyhodnotenie_predikcie.png)

### Obr. 2 – Dôležitosť atribútov (RF) a PDP pre `hr` (`Figure 2`)
![Dôležitosť atribútov a denný profil](results/fig02_dolezitost_rf_pdp_hr.png)

### Obr. 3 – Rozšírená analýza vplyvu atribútov (`Figure 3`)
*Pozn.: Mierny nárast krivky `weathersit = 4` je artefaktom iba 3 hodín v celom datasete.*
![Rozšírená analýza vplyvu atribútov](results/fig03_rozsirena_analyza_atributov.png)

### Obr. 4 – Chronologické rozdelenie datasetu (`Figure 4`)
![Chronologické rozdelenie datasetu](results/fig04_chronologicke_rozdelenie.png)

### Obr. 5 – Heatmapa dopytu `hr × weekday` (`Figure 5`)
![Heatmapa priemerného dopytu](results/fig05_heatmapa_dopytu.png)

### Obr. 6 – Parciálna závislosť pre ročné obdobie (`Figure 6`)
![Parciálna závislosť pre sezónu](results/fig06_pdp_sezona.png)

### Obr. 7 – Rozdelenie rezíduí podľa hodiny dňa (`Figure 7`)
![Rozdelenie rezíduí](results/fig07_analyza_rezidui.png)

### Obr. 8 – Konvergencia testovacej chyby RMSE (`Figure 8`)
![Konvergencia RMSE](results/fig08_konvergencia_rmse.png)

---

## Hlavné obmedzenia a návrhy na zlepšenie

* Stromové modely neextrapolujú nad maximum trénovacej množiny (podhodnocovanie špičiek nad ~700 bicyklov/h; bez `yr` rastie RMSE na `126.45`).
* Chronologický split 80 % / 20 % pokrýva v teste len leto, jeseň a začiatok zimy roka 2012 (chýba jar); vhodné je pridať časovú krížovú validáciu (*rolling/expanding window*).
* Hyperparametre sú nastavené staticky bez samostatnej validačnej množiny.
* Do modelu by bolo vhodné doplniť autoregresné príznaky (oneskorený dopyt `t-1`, `t-24`, `t-168`), ktoré v aktuálnej verzii chýbajú, a ošetriť anomálne záznamy (`hum = 0`, `windspeed = 0`, `weathersit = 4`).
* Dáta reprezentujú historické obdobie 2011 – 2012 v jedinom meste (Capital Bikeshare, Washington, D.C.) a pred nasadením v inom prostredí vyžadujú pretrénovanie.

---

## Zdroje a literatúra

* Fanaee-T, H., & Gama, J. (2014). *Event labeling combining ensemble detectors and background knowledge*. Progress in Artificial Intelligence, Springer. *(UCI Machine Learning Repository – Bike Sharing Dataset)*
* Breiman, L., Friedman, J. H., Olshen, R. A., & Stone, C. J. (1984). *Classification and Regression Trees*. Wadsworth International Group.
* Breiman, L. (1996). *Bagging Predictors*. Machine Learning.
* Breiman, L. (2001). *Random Forests*. Machine Learning.
* Friedman, J. H. (2001). *Greedy Function Approximation: A Gradient Boosting Machine*. The Annals of Statistics.
* Hastie, T., Tibshirani, R., & Friedman, J. (2009). *The Elements of Statistical Learning* (2nd ed.). Springer.
* Hyndman, R. J., & Athanasopoulos, G. (2021). *Forecasting: Principles and Practice* (3rd ed.). OTexts.
* MathWorks – dokumentácia k prostrediu MATLAB a *Statistics and Machine Learning Toolbox*.

---

## Licencia

Zdrojový kód a textová dokumentácia v tomto repozitári sú uvoľnené pod licenciou **MIT** ([`LICENSE`](LICENSE)). Priložené súbory datasetu `data/hour.csv` a `data/day.csv` pochádzajú z verejného **Bike Sharing Dataset** (Fanaee-T & Gama, 2014).
