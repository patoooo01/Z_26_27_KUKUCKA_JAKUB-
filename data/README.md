# Dataset: Bike Sharing Dataset

Oba súbory pokrývajú obdobie **2011-01-01 až 2012-12-31** a obsahujú dokopy **`3,292,679`** výpožičiek (`day.csv` zodpovedá dennému súčtu `hour.csv`).

| Súbor | Riadky | Stĺpce | Granularita | Použitie v projekte |
| :--- | :---: | :---: | :--- | :--- |
| `hour.csv` | `17,379` | `17` | Hodinová *(chýba `165` hodín)* | Hlavný vstup pre trénovanie a testovanie |
| `day.csv` | `731` | `16` | Denná *(všetkých 731 dní)* | Doplnkový prehľad a kontrola trendov |

## Slovník stĺpcov

| Stĺpec | Význam |
| :--- | :--- |
| `instant` | Poradový index záznamu *(odstránený)* |
| `dteday` | Dátum vo formáte `YYYY-MM-DD` *(odstránený zo vstupov modelu, uložený na kontrolu splitu)* |
| `season` | Ročné obdobie: `1` = zima (`21. 12. – 20. 3.`), `2` = jar (`21. 3. – 20. 6.`), `3` = leto (`21. 6. – 22. 9.`), `4` = jeseň (`23. 9. – 20. 12.`) |
| `yr` | Rok: `0` = 2011, `1` = 2012 |
| `mnth` | Mesiac (`1` – `12`) |
| `hr` | Hodina dňa (`0` – `23`, iba v `hour.csv`) |
| `holiday` | Štátny sviatok (`0` = nie, `1` = áno) |
| `weekday` | Deň v týždni (`0` = nedeľa, `1` = pondelok, ..., `6` = sobota) |
| `workingday` | Pracovný deň (`1` = nie je víkend ani sviatok, inak `0`) |
| `weathersit` | Počasie: `1` = jasno/polojasno, `2` = hmla/oblačno, `3` = slabý dážď/sneh, `4` = extrémne počasie *(iba 3 hodiny v `hour.csv`, v `day.csv` sa nevyskytuje)* |
| `temp` | Normalizovaná teplota `<0, 1>` |
| `atemp` | Normalizovaná pocitová teplota `<0, 1>` *(korelácia s `temp` v `hour.csv`: `0.9877`)* |
| `hum` | Normalizovaná vlhkosť vzduchu `<0, 1>` *(22 hodín dňa `2011-03-10` má hodnotu `0`)* |
| `windspeed` | Normalizovaná rýchlosť vetra `<0, 1>` *(`2180` záznamov v `hour.csv` má hodnotu `0`)* |
| `casual` | Neregistrovaní používatelia *(odstránené – data leakage)* |
| `registered` | Registrovaní používatelia *(odstránené – data leakage)* |
| `cnt` | Celkový počet vypožičaných bicyklov (`casual + registered`) – cieľová premenná |

## Pôvod dát
Fanaee-T, H., & Gama, J. (2014). *Event labeling combining ensemble detectors and background knowledge*. Progress in Artificial Intelligence, Springer. (UCI Machine Learning Repository – Bike Sharing Dataset)
