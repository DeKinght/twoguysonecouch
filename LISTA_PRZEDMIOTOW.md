# Przedmioty do zleceń

Masa, cena i wytrzymałość są losowane z podanych zakresów (`scripts/houses/item_catalog.gd`, rodzaje `m_...`).
Wytrzymałość 100 = norma, im mniej, tym łatwiej coś uszkodzić. Modele: `tools/furniture/build.py` -> `assets/models/meble/`.

## Zrobione

| Rzecz | Rodzaj | Model | Wymiary (szer. x wys. x gł.) | Masa [kg] | Cena [zł] | Wytrz. | Gdzie |
|---|---|---|---|---|---|---|---|
| Różowa kanapa | `m_kanapa` | `sofa_pastelowa` | 1,99 x 0,90 x 0,88 | 40-55 | 900-1900 | 120 | wszystkie domy |
| Brązowa kanapa | `m_kanapa` | `sofa_brown` (nowe_assety) | 1,73 x 0,86 x 0,82 | 40-55 | 900-1900 | 120 | wszystkie domy |
| Fotel uszak | `m_fotel` | `fotel_uszak` | 0,84 x 1,10 x 0,86 | 22-38 | 450-1200 | 110 | wszystkie domy |
| Fotel rozkładany | `m_fotel` | `fotel_rozkladany` | 1,06 x 1,14 x 0,98 | 22-38 | 450-1200 | 110 | wszystkie domy |
| Stolik kawowy | `m_stolik_kawowy` | `stolik_kawowy` | 1,10 x 0,44 x 0,64 | 12-18 | 200-500 | 100 | wszystkie domy |
| Szafka RTV | `m_szafka_rtv` | `szafka_rtv_debowa` | 1,60 x 0,50 x 0,45 | 24-34 | 400-800 | 100 | wszystkie domy |
| Telewizor 65 cali | `m_telewizor` | `telewizor_plaski` | 1,24 x 0,82 x 0,28 | 20-26 | 2200-4500 | 30 | wszystkie domy |
| Regał z książkami | `m_regal` | `regal_ksiazki` | 0,94 x 1,93 x 0,33 | 45-65 | 300-700 | 110 | wszystkie domy |
| Witryna z porcelaną | `m_witryna` | `witryna` | 1,04 x 1,87 x 0,49 | 60-80 | 900-2200 | 35 | Rozwód, Babcia, Teściowa |
| Lampa stojąca | `m_lampa` | `lampa_stojaca` | 0,46 x 1,52 x 0,46 | 4-7 | 150-400 | 45 | wszystkie domy |
| Zegar po dziadku | `m_zegar` | `zegar_stojacy` | 0,54 x 2,14 x 0,34 | 40-55 | 1500-4000 | 40 | Rozwód, Babcia, Nawiedzona |
| Pianino | `m_pianino` | `pianino` | 1,52 x 1,24 x 0,63 | 170-210 | 3000-8000 | 70 | Rozwód, Babcia, Winda, Czwarte Bez Windy |
| Akwarium z rybkami | `m_akwarium` | `akwarium` | 0,84 x 0,54 x 0,40 | 70-95 | 500-1200 | 15 | Rozwód, Willa, Zwierzyniec |
| Lodówka retro | `m_lodowka` | `lodowka_retro` | 0,64 x 1,72 x 0,79 | 65-85 | 1200-2800 | 80 | wszystkie domy |
| Pralka | `m_pralka` | `pralka_ladowana` | 0,60 x 0,85 x 0,67 | 62-75 | 900-1900 | 80 | wszystkie domy |
| Mikrofalówka | `m_mikrofalowka` | `mikrofala_retro` | 0,50 x 0,30 x 0,43 | 11-15 | 200-450 | 60 | wszystkie domy |
| Stół jadalny | `m_stol` | `stol_jadalny` | 1,60 x 0,76 x 0,86 | 32-44 | 500-1200 | 100 | wszystkie domy |
| Krzesło | `m_krzeslo` | `krzeslo_drewniane` | 0,45 x 0,90 x 0,49 | 5-7 | 80-200 | 100 | wszystkie domy |
| Łóżko małżeńskie | `m_lozko` | `lozko_malzenskie` | 1,74 x 1,06 x 2,08 | 65-90 | 900-2200 | 120 | wszystkie domy |
| Szafa z lustrem | `m_szafa` | `szafa_dwudrzwiowa` | 1,30 x 2,05 x 0,67 | 75-100 | 700-1500 | 70 | wszystkie domy |
| Komoda | `m_komoda` | `komoda_szuflady` | 1,06 x 0,88 x 0,50 | 32-45 | 350-800 | 100 | wszystkie domy |
| Szafka nocna | `m_szafka_nocna` | `szafka_nocna` | 0,48 x 0,53 x 0,42 | 9-13 | 120-300 | 100 | wszystkie domy |
| Toaletka z lustrem | `m_toaletka` | `toaletka` | 1,00 x 1,42 x 0,44 | 22-30 | 400-1000 | 45 | Rozwód, Willa |
| Lustro stojące | `m_lustro` | `lustro_stojace` | 0,66 x 1,68 x 0,46 | 12-18 | 250-600 | 20 | Rozwód, Willa, Nawiedzona |
| Gitara | `m_gitara` | `gitara` | 0,36 x 1,06 x 0,36 | 3-5 | 400-2500 | 35 | Rozwód, Mikroapartament |
| Puchar mistrza osiedla | `m_puchar` | `puchar` | 0,28 x 0,36 x 0,18 | 1-3 | 50-150 | 120 | Rozwód, Babcia |
| Stojak z hantlami | `m_hantle` | `hantle_stojak` | 0,90 x 0,62 x 0,54 | 90-130 | 400-900 | 200 | Rozwód, Willa |
| Rower | `m_rower` | `rower` | 0,60 x 1,00 x 1,69 | 13-17 | 500-1800 | 90 | wszystkie domy |
| Maszyna do szycia | `m_maszyna` | `maszyna_do_szycia` | 0,51 x 0,40 x 0,25 | 11-15 | 300-900 | 80 | Rozwód, Babcia |
| Manekin krawiecki | `m_manekin` | `manekin` | 0,41 x 1,52 x 0,43 | 6-9 | 150-400 | 90 | Rozwód, Babcia, Nawiedzona |
| Walizka | `m_walizka` | `walizka` | 0,69 x 0,51 x 0,23 | 10-22 | 100-300 | 130 | wszystkie domy |
| Skrzynia z wianem | `m_skrzynia` | `skrzynia_wiano` | 1,05 x 0,51 x 0,53 | 35-55 | 400-1100 | 130 | Rozwód, Babcia, Nawiedzona |
| Zdjęcie ślubne (panna młoda) | `m_obraz` | `obraz_ona` | 0,54 x 0,60 x 0,06 | 2-4 | 10-60 | 25 | Rozwód |
| Zdjęcie ślubne (pan młody) | `m_obraz` | `obraz_on` | 0,54 x 0,60 x 0,06 | 2-4 | 10-60 | 25 | Rozwód |
| Grill | `m_grill` | `grill` | 0,66 x 1,02 x 0,57 | 11-15 | 250-700 | 100 | Rozwód, Teściowa, Willa |
| Karton JEJ | `m_pudlo` | `pudlo_jej` | 0,49 x 0,36 x 0,36 | 6-14 | 80-250 | 90 | Rozwód |
| Karton JEGO | `m_pudlo` | `pudlo_jego` | 0,49 x 0,36 x 0,36 | 6-14 | 80-250 | 90 | Rozwód |
| Gramofon | `m_gramofon` | `gramofon` | 0,47 x 0,46 x 0,46 | 7-10 | 400-1300 | 35 | Rozwód, Babcia |
| Wazon od teściów | `m_wazon` | `wazon` | 0,33 x 0,45 x 0,25 | 3-5 | 200-900 | 10 | Rozwód, Babcia, Teściowa |
| Sterta gazet | `m_gazety` | `gazety` | 0,44 x 0,38 x 0,32 | 9-14 | 10-30 | 200 | wszystkie domy |
| Skrzynka przetworów | `m_sloiki` | `sloiki` | 0,46 x 0,19 x 0,31 | 10-14 | 60-180 | 12 | wszystkie domy |
| Krasnal Zdzisiu | `m_krasnal` | `krasnal` | 0,37 x 0,64 x 0,28 | 6-9 | 60-250 | 25 | wszystkie domy |
| Maszyna do pisania | `m_maszyna_pisania` | `maszyna_do_pisania` | 0,52 x 0,36 x 0,34 | 9-13 | 200-700 | 90 | wszystkie domy |
| Stojak z parasolami | `m_parasole` | `parasole` | 0,28 x 0,84 x 0,27 | 4-6 | 50-150 | 120 | wszystkie domy |
| Biała sofa | `m_sofa_biala` | `sofa_modulowa` | 2,32 x 0,86 x 1,02 | 50-65 | 3500-8000 | 60 | Willa Influencerki |
| Marmurowy stolik | `m_stolik_marmur` | `stolik_marmurowy` | 0,89 x 0,54 x 0,89 | 38-55 | 1200-3200 | 45 | Willa Influencerki |
| Wiszący fotel | `m_fotel_jajo` | `fotel_jajo` | 0,96 x 1,96 x 1,04 | 24-32 | 900-2200 | 70 | Willa Influencerki |
| Lampa pierścieniowa | `m_lampa_ring` | `lampa_pierscieniowa` | 0,56 x 1,87 x 0,49 | 4-6 | 300-900 | 25 | Willa Influencerki |
| Tło do zdjęć | `m_tlo` | `tlo_foto` | 2,01 x 2,09 x 0,81 | 9-13 | 250-700 | 40 | Willa Influencerki |
| Neon LAJK | `m_neon` | `neon_lajk` | 0,96 x 0,51 x 0,18 | 5-8 | 600-1600 | 12 | Willa Influencerki |
| Popiersie w okularach | `m_popiersie` | `popiersie` | 0,38 x 1,31 x 0,38 | 45-60 | 1500-5000 | 15 | Willa Influencerki |
| Wieszak z ubraniami | `m_ubrania` | `stojak_ubran` | 1,25 x 1,58 x 0,50 | 18-28 | 1500-4000 | 120 | Willa Influencerki |
| Pikowane łóżko | `m_lozko_glamour` | `lozko_glamour` | 1,82 x 1,18 x 2,15 | 70-95 | 2500-6000 | 90 | Willa Influencerki |
| Toaletka z żarówkami | `m_toaletka_led` | `toaletka_gwiazdy` | 1,22 x 1,50 x 0,49 | 32-42 | 1200-3000 | 30 | Willa Influencerki |
| Różowy ekspres | `m_ekspres` | `ekspres_kawy` | 0,34 x 0,49 x 0,47 | 10-15 | 1800-4500 | 45 | Willa Influencerki |
| Paczki od marek | `m_paczki` | `paczki_pr` | 0,57 x 0,57 x 0,43 | 6-12 | 400-1800 | 60 | Willa Influencerki |
| Leżak | `m_lezak` | `lezak` | 0,76 x 0,85 x 1,54 | 14-20 | 400-1100 | 130 | Willa Influencerki |
| Dmuchany flaming | `m_flaming` | `flaming` | 1,28 x 1,17 x 1,59 | 2-4 | 80-250 | 140 | Willa Influencerki |
| Parasol ogrodowy | `m_parasol` | `parasol_plazowy` | 1,97 x 2,20 x 1,95 | 22-30 | 300-800 | 90 | Willa Influencerki |
| Złoty hoker | `m_hoker` | `hoker_zloty` | 0,46 x 0,99 x 0,46 | 6-9 | 350-900 | 80 | Willa Influencerki |
| Kanapa po pradziadku | `m_chesterfield` | `sofa_chesterfield` | 2,13 x 0,83 x 0,92 | 75-95 | 2500-6000 | 130 | Czwarte Bez Windy |
| Wanna na lwich łapach | `m_wanna` | `wanna_lwia` | 1,73 x 0,82 x 0,81 | 110-140 | 1800-4500 | 160 | Czwarte Bez Windy |
| Kredens z porcelaną | `m_kredens` | `kredens` | 1,36 x 2,12 x 0,54 | 90-115 | 1600-4200 | 35 | Czwarte Bez Windy |
| Sekretarzyk | `m_sekretarzyk` | `sekretarzyk` | 1,04 x 1,09 x 0,59 | 48-62 | 1400-3600 | 80 | Czwarte Bez Windy |
| Wiolonczela | `m_wiolonczela` | `wiolonczela` | 0,47 x 1,37 x 0,43 | 5-8 | 3000-9000 | 15 | Czwarte Bez Windy |
| Globus podłogowy | `m_globus` | `globus` | 0,69 x 0,92 x 0,69 | 9-14 | 500-1600 | 40 | Czwarte Bez Windy |
| Fortepian po cioci | `m_fortepian` | `fortepian` | 1,43 x 0,93 x 1,40 | 230-270 | 9000-26000 | 45 | Winda Jaka Jest |
| Meblościanka na wysoki połysk | `m_mebloscianka` | `mebloscianka` | 2,14 x 2,06 x 0,45 | 95-120 | 400-1100 | 45 | Winda Jaka Jest |
| Wersalka | `m_wersalka` | `wersalka` | 1,97 x 0,90 x 0,90 | 55-72 | 250-800 | 120 | Winda Jaka Jest |
| Kwietnik z paprotką | `m_kwietnik` | `kwietnik` | 0,55 x 1,28 x 0,59 | 7-11 | 80-260 | 20 | Winda Jaka Jest |
| Akordeon wujka Zenka | `m_akordeon` | `akordeon` | 0,53 x 0,43 x 0,36 | 9-12 | 900-3200 | 35 | Winda Jaka Jest |
| Pralka Frania | `m_frania` | `frania` | 0,62 x 1,03 x 0,61 | 28-36 | 150-700 | 160 | Winda Jaka Jest |
| Futon na stelażu | `m_futon` | `futon` | 1,58 x 0,88 x 0,84 | 32-44 | 400-1200 | 110 | Mikroapartament |
| Wieża pralka + suszarka | `m_pralkosuszarka` | `pralkosuszarka` | 0,61 x 1,90 x 0,68 | 92-116 | 2800-6000 | 100 | Mikroapartament |
| Składany stolik | `m_stolik_skladany` | `stolik_skladany` | 0,91 x 0,83 x 0,58 | 7-11 | 120-380 | 90 | Mikroapartament |
| Składane krzesło | `m_krzeslo_skladane` | `krzeslo_skladane` | 0,43 x 0,83 x 0,52 | 4-6 | 60-180 | 110 | Mikroapartament |
| Składak | `m_rower_skladany` | `rower_skladany` | 0,54 x 0,98 x 1,32 | 12-15 | 500-1900 | 90 | Mikroapartament |
| Monstera | `m_monstera` | `monstera` | 0,90 x 1,21 x 0,85 | 9-15 | 150-700 | 25 | Mikroapartament |
| Automat z przekąskami | `m_automat` | `automat` | 0,91 x 1,88 x 0,80 | 150-185 | 3500-8500 | 70 | Startup |
| Biurko z silnikiem i monitorem | `m_biurko_regulowane` | `biurko_regulowane` | 1,50 x 1,28 x 0,73 | 38-52 | 1400-3800 | 60 | Startup |
| Stół do piłkarzyków | `m_pilkarzyki` | `pilkarzyki` | 1,37 x 0,94 x 1,17 | 48-66 | 900-2800 | 90 | Startup |
| Worek do siedzenia | `m_pufa` | `pufa` | 0,97 x 0,84 x 0,98 | 5-8 | 150-500 | 220 | Startup |
| Szafa serwerowa | `m_serwer` | `serwer` | 0,60 x 2,03 x 0,78 | 80-115 | 6000-18000 | 45 | Startup |
| Kombajn z zacięciem papieru | `m_drukarka` | `drukarka` | 0,91 x 1,24 x 0,76 | 62-85 | 1800-5200 | 80 | Startup |
| Jednorożec firmowy | `m_jednorozec` | `jednorozec` | 0,48 x 1,52 x 1,38 | 16-24 | 700-3200 | 35 | Startup |
| Fotel dyrektora do spraw gier | `m_fotel_gracza` | `fotel_gracza` | 0,70 x 1,35 x 0,77 | 17-23 | 500-1900 | 110 | Startup |
| Bez tytułu (kosz) | `m_smietnik` | `kosz_a` | 0,38 x 0,48 x 0,38 | 38-46 | 6000-14000 | 25 | Galeria |
| Balonowy jamnik | `m_jamnik` | `jamnik_balonowy` | 0,96 x 0,92 x 0,49 | 34-48 | 5000-12000 | 35 | Galeria |
| Banan na taśmie | `m_banan` | `banan_na_tasmie` | 0,72 x 1,40 x 0,40 | 12-18 | 3000-9000 | 12 | Galeria |
| Źródło, hydraulik | `m_pisuar` | `pisuar_zrodlo` | 0,55 x 1,25 x 0,57 | 45-62 | 4000-10000 | 25 | Galeria |
| Ruchoma rzeźba | `m_mobil` | `mobil` | 1,15 x 1,52 x 0,53 | 9-14 | 3000-8000 | 18 | Galeria |
| Szklana instalacja | `m_szklo` | `szklany_lek` | 0,50 x 1,31 x 0,49 | 26-36 | 5000-13000 | 8 | Galeria |
| Płótno XXL | `m_obraz_xxl` | `obraz_plamy` | 1,84 x 1,60 x 0,34 | 14-20 | 3000-11000 | 30 | Galeria |
| Płótno XXL | `m_obraz_xxl` | `obraz_kratka` | 1,84 x 1,60 x 0,34 | 14-20 | 3000-11000 | 30 | Galeria |
| Płótno XXL | `m_obraz_xxl` | `obraz_bialy` | 1,84 x 1,60 x 0,34 | 14-20 | 3000-11000 | 30 | Galeria |
| Kanapa usta | `m_kanapa_usta` | `kanapa_usta` | 1,96 x 0,87 x 0,79 | 42-56 | 2500-6500 | 110 | Galeria |
| Skrzynia na sztukę | `m_skrzynia_sztuki` | `skrzynia_na_sztuke` | 1,26 x 1,22 x 0,55 | 35-60 | 600-2400 | 90 | Galeria |
| Kula dyskotekowa | `m_kula_disco` | `kula_disco` | 0,57 x 1,51 x 0,57 | 14-20 | 900-3200 | 10 | Klub |
| Szafa grająca | `m_szafa_grajaca` | `szafa_grajaca` | 0,90 x 1,44 x 0,65 | 95-130 | 3500-9000 | 55 | Klub |
| Stół bilardowy | `m_bilard` | `stol_bilardowy` | 2,09 x 0,92 x 1,23 | 170-220 | 2800-7500 | 120 | Klub |
| Beczka piwa | `m_beczka` | `beczka_piwa` | 0,41 x 0,70 x 0,42 | 30-60 | 250-700 | 200 | Klub |
| Stołek barowy | `m_hoker_barowy` | `hoker_barowy` | 0,44 x 0,81 x 0,44 | 8-12 | 120-420 | 150 | Klub |
| Konsola didżeja | `m_konsola_dj` | `konsola_dj` | 1,60 x 1,40 x 0,68 | 55-75 | 4000-9500 | 40 | Klub |
| Kolumna klubowa | `m_kolumna` | `kolumna_klubowa` | 0,70 x 1,62 x 0,63 | 48-70 | 1500-4200 | 110 | Klub |
| Fliper Turbo Kanapa | `m_fliper` | `fliper` | 0,66 x 1,72 x 1,45 | 85-115 | 3000-8000 | 50 | Klub |
| Loża VIP | `m_loza` | `loza_vip` | 1,86 x 0,96 x 0,86 | 55-75 | 1500-4500 | 100 | Klub |
| Skrzynia (nie cieknie) | `m_skrzynia_cieknie` | `skrzynia_ciekaca` | 0,99 x 0,82 x 0,77 | 45-70 | 1500-5200 | 60 | Magazyn w porcie |
| Skrzynia (nie tyka) | `m_skrzynia_tyka` | `skrzynia_tykajaca` | 0,95 x 0,80 x 0,69 | 35-55 | 2200-7000 | 30 | Magazyn w porcie |
| Skrzynia (nie szczeka) | `m_skrzynia_szczeka` | `skrzynia_szczekajaca` | 1,20 x 0,81 x 0,81 | 40-60 | 900-3800 | 70 | Magazyn w porcie |
| Długa skrzynia | `m_skrzynia_cicha` | `skrzynia_cicha` | 1,80 x 0,57 x 0,74 | 85-120 | 3000-9000 | 90 | Magazyn w porcie |
| Chłodziarka z kłódką | `m_chlodziarka` | `chlodziarka_klodka` | 1,06 x 0,97 x 0,78 | 60-90 | 800-6000 | 80 | Magazyn w porcie |
| Dywan (tylko dywan) | `m_dywan_rulon` | `dywan_rulon` | 1,94 x 0,56 x 0,59 | 70-95 | 300-2600 | 250 | Magazyn w porcie |
| Beczka zupy | `m_beczka_zupy` | `beczka_zupa` | 0,58 x 0,84 x 0,61 | 80-115 | 400-2400 | 180 | Magazyn w porcie |
| Sejf prezesa | `m_sejf` | `sejf_prezesa` | 0,99 x 1,47 x 0,90 | 140-190 | 6000-16000 | 700 | Stara fabryka |
| Biurko prezesa | `m_biurko_prezesa` | `biurko_prezesa` | 1,78 x 1,15 x 0,91 | 85-115 | 2500-7000 | 130 | Stara fabryka |
| Portret prezesa | `m_portret` | `portret_prezesa` | 0,92 x 1,18 x 0,13 | 12-18 | 300-3500 | 45 | Stara fabryka |
| Złoty Trybik 1974 | `m_trybik` | `zloty_trybik` | 0,37 x 0,52 x 0,24 | 6-11 | 400-2200 | 60 | Stara fabryka |
| Zegar na karty | `m_zegar_zakladowy` | `zegar_zakladowy` | 0,51 x 1,31 x 0,37 | 22-34 | 500-1800 | 70 | Stara fabryka |
| Szafka BHP | `m_szafka_bhp` | `szafka_bhp` | 0,84 x 2,05 x 0,61 | 38-52 | 120-480 | 200 | Stara fabryka |
| Tokarka stołowa | `m_tokarka` | `tokarka_stolowa` | 1,12 x 1,30 x 0,52 | 75-100 | 1800-5200 | 260 | Stara fabryka |
| Łabędź z lodu | `m_labedz` | `labedz_z_lodu` | 0,73 x 0,90 x 0,57 | 38-52 | 2600-7200 | 22 | Chłodnia |
| Mamut w bryle lodu | `m_mamut` | `mamut_w_lodzie` | 1,07 x 1,05 x 0,74 | 110-145 | 4500-12000 | 90 | Chłodnia |
| Tort lodowy na wesele | `m_tort_lodowy` | `tort_lodowy` | 0,52 x 0,71 x 0,52 | 14-20 | 700-2600 | 25 | Chłodnia |
| Skrzynka ryb na lodzie | `m_ryby` | `skrzynka_ryb` | 0,77 x 0,40 x 0,53 | 24-34 | 400-1500 | 80 | Chłodnia |
| Wózek z szynkami | `m_szynki` | `wozek_szynek` | 1,14 x 1,55 x 0,60 | 60-85 | 900-3200 | 150 | Chłodnia |
| Wiadro lodów pistacjowych | `m_wiadro_lodow` | `wiadro_lodow` | 0,38 x 0,47 x 0,38 | 9-14 | 200-900 | 90 | Chłodnia |
| Lodziarka sklepowa | `m_zamrazarka_lody` | `lodziarka` | 1,28 x 1,48 x 0,74 | 62-85 | 900-3400 | 90 | Chłodnia |
| Pingwin Roman | `m_pingwin` | `pingwin_roman` | 0,57 x 0,99 x 0,42 | 18-28 | 350-2200 | 55 | Chłodnia |
| Trumna (pusta, chyba) | `m_trumna` | `trumna_debowa` | 1,99 x 0,57 x 0,71 | 62-84 | 3500-12000 | 70 | Dom pogrzebowy |
| Trumna (pusta, chyba) | `m_trumna` | `trumna_turbo` | 2,05 x 0,71 x 0,71 | 62-84 | 3500-12000 | 70 | Dom pogrzebowy |
| Urna (to nie kawa) | `m_urna` | `urna` | 0,39 x 0,47 x 0,27 | 5-9 | 600-3200 | 22 | Dom pogrzebowy |
| Wieniec na sztaludze | `m_wieniec` | `wieniec` | 0,83 x 1,52 x 0,63 | 9-14 | 250-900 | 60 | Dom pogrzebowy |
| Fisharmonia | `m_fisharmonia` | `fisharmonia` | 1,32 x 1,81 x 0,56 | 88-118 | 2500-7500 | 65 | Dom pogrzebowy |
| Katafalk na kółkach | `m_katafalk` | `katafalk` | 2,19 x 0,63 x 0,73 | 48-66 | 900-2600 | 160 | Dom pogrzebowy |
| Znudzony anioł | `m_aniol` | `aniol_znudzony` | 0,84 x 1,42 x 0,64 | 95-130 | 1800-6500 | 80 | Dom pogrzebowy |
| Kandelabr | `m_kandelabr` | `kandelabr` | 0,61 x 1,56 x 0,59 | 14-22 | 500-2200 | 55 | Dom pogrzebowy |
| Nagrobek wystawowy | `m_nagrobek` | `nagrobek_wystawowy` | 0,84 x 0,96 x 0,45 | 80-115 | 900-3200 | 120 | Dom pogrzebowy |
| Hantel 60 kg | `m_hantel` | `hantel_60` | 0,42 x 0,22 x 0,22 | 45-68 | 250-900 | 900 | Siłownia |
| Sztanga z talerzami | `m_sztanga` | `sztanga` | 1,87 x 0,45 x 0,45 | 88-125 | 1200-3600 | 900 | Siłownia |
| Zły kettlebell | `m_kettlebell` | `kettlebell` | 0,34 x 0,45 x 0,34 | 48-75 | 300-1100 | 900 | Siłownia |
| Piłka fitness | `m_pilka` | `pilka_fitness` | 0,68 x 0,68 x 0,69 | 2-4 | 60-220 | 120 | Siłownia |
| Bieżnia | `m_bieznia` | `bieznia` | 0,78 x 1,33 x 1,68 | 72-98 | 2500-8000 | 90 | Siłownia |
| Ławka do wyciskania | `m_lawka_sztanga` | `lawka_do_wyciskania` | 1,56 x 1,19 x 1,44 | 82-112 | 1100-3400 | 300 | Siłownia |
| Rower stacjonarny | `m_rower_st` | `rower_stacjonarny` | 0,55 x 1,20 x 1,00 | 34-48 | 700-2600 | 110 | Siłownia |
| Waga, która kłamie | `m_waga` | `waga_lekarska` | 0,55 x 1,86 x 0,58 | 26-38 | 350-1400 | 80 | Siłownia |
| Worek z kierownikiem | `m_worek` | `worek_treningowy` | 0,98 x 2,05 x 0,88 | 55-75 | 400-1500 | 250 | Siłownia |
| Białko 10 kg (beton) | `m_odzywka` | `odzywka` | 0,44 x 0,48 x 0,41 | 10-13 | 120-480 | 150 | Siłownia |
| Akwarium z zamkiem | `m_akwarium_xl` | `akwarium_duze` | 1,26 x 1,21 x 0,57 | 78-104 | 1800-5600 | 45 | Sklep zoologiczny |
| Kula ze złotą rybką | `m_kula` | `akwarium_kula` | 0,36 x 0,29 x 0,37 | 9-13 | 250-900 | 22 | Sklep zoologiczny |
| Papuga Henryk | `m_papuga` | `klatka_papuga` | 0,60 x 1,20 x 0,60 | 10-15 | 1500-5200 | 60 | Sklep zoologiczny |
| Chomik Mietek | `m_chomik` | `klatka_chomik` | 0,77 x 0,55 x 0,45 | 7-11 | 200-850 | 60 | Sklep zoologiczny |
| Wąż Zygmunt | `m_waz` | `terrarium_waz` | 0,92 x 0,51 x 0,50 | 30-42 | 1400-4800 | 45 | Sklep zoologiczny |
| Kanapa dla psa | `m_kanapa_psa` | `kanapa_dla_psa` | 0,94 x 0,59 x 0,58 | 12-18 | 600-2600 | 110 | Sklep zoologiczny |
| Buda willowa | `m_buda` | `buda_willa` | 1,08 x 1,12 x 0,97 | 34-48 | 500-2200 | 130 | Sklep zoologiczny |
| Drapak z kotem | `m_drapak` | `drapak` | 0,73 x 1,61 x 0,61 | 20-29 | 400-1700 | 90 | Sklep zoologiczny |
| Karma 15 kg | `m_karma` | `karma_dla_psa` | 0,46 x 0,71 x 0,27 | 15-16 | 80-260 | 200 | Sklep zoologiczny |
| Kanapa, która ziewa | `m_kanapa_duch` | `kanapa_nawiedzona` | 2,08 x 1,48 x 0,90 | 58-78 | 2200-7200 | 90 | Stary dwór |
| Kufer z zębami | `m_mimik` | `kufer_mimik` | 1,09 x 0,93 x 0,74 | 32-46 | 900-3600 | 120 | Stary dwór |
| Zbroja z zegarkiem | `m_zbroja` | `zbroja` | 1,01 x 2,16 x 0,57 | 44-62 | 2600-8600 | 140 | Stary dwór |
| Lustro z lokatorem | `m_lustro_duch` | `lustro_duch` | 1,00 x 1,83 x 0,57 | 24-34 | 1300-4600 | 35 | Stary dwór |
| Lalka na bujaku | `m_lalka` | `lalka_bujana` | 0,57 x 1,12 x 0,86 | 9-14 | 500-2300 | 60 | Stary dwór |
| Gargulec domowy | `m_gargulec` | `gargulec` | 0,77 x 0,89 x 0,50 | 58-82 | 900-3400 | 260 | Stary dwór |
| Kociołek z ogórkową | `m_kociolek` | `kociolek` | 0,69 x 0,93 x 0,64 | 28-40 | 400-1700 | 200 | Stary dwór |
| Księga zaklęć | `m_ksiega` | `ksiega_zaklec` | 0,74 x 1,03 x 0,58 | 17-25 | 1500-5600 | 90 | Stary dwór |

## Gotowe z `nowe_assety`, używane w zleceniach

| Rzecz | Rodzaj | Gdzie |
|---|---|---|
| Drewniane biurko | `biurko_drewniane` | Rozwód, Startup, Mikroapartament |
| Fotel biurowy | `fotel_biurowy` | Rozwód, Startup |
| Stary komputer, laptop | `komputer` | Rozwód, Startup |
| Stary telewizor | `telewizor_stary` | Babcia, Nawiedzona |
| Radio, głośnik | `sprzet_audio` | Babcia, Ostatnia Kolejka, Willa |
| Ekspres, blender | `agd_kuchenne` | Willa, Startup |
| Lampka | `lampka_biurkowa` | wszystkie domy |
| Rośliny | `roslina_doniczkowa` | wszystkie domy, Startup |
| Pudła | `pudlo` | wszystkie |
| Szafka na dokumenty | `szafka_na_dokumenty` | Startup, Sejf Prezesa |
| Dystrybutor wody | `dystrybutor_wody` | Startup, Sejf Prezesa |
| Tablica | `tablica` | Startup |
| Gaśnica | `gasnica` | Startup, magazyny |
| Zwinięty dywan | `dywan` | Babcia, Nie Pytaj, Nawiedzona |
| Drabina | `drabina` | Rozwód (garaż), Babcia |
| Regał metalowy | `regal_metalowy` | Towar Wrażliwy, Wszystko Na Złom |
| Wózek narzędziowy | `wozek_narzedziowy` | Rozwód (garaż), Złom |
| Stół warsztatowy | `stol_warsztatowy` | Złom |
| Beczka, paleta, pachołek | `beczka, paleta, pacholek` | port, Złom, Nie Pytaj |
| Folia bąbelkowa | `folia` | Sztuka Nowoczesna, Towar Wrażliwy |
| Pudełka po pizzy | `pizza` | Startup, Dieta Cud |

## Do zrobienia przy kolejnych zleceniach

| Rzecz | Masa [kg] | Cena [zł] | Wytrz. | Zlecenie |
|---|---|---|---|---|
| Stary piecyk, kolekcja figurek | 5-60 | 50-400 | 120 / 15 | Babcia Nie Wyrzuca |
| Sejf | 400-600 | 5000-20000 | 500 | Sejf Prezesa |
| Skrzynia ADR, butla, pojemnik z probówkami | 10-90 | 500-9000 | 10-25 | Towar Wrażliwy |
| Silnik, wanna, kaloryfer, wrak skutera | 30-180 | 50-300 | 300 | Wszystko Na Złom |
| Trumna, znicze, wieniec | 2-110 | 50-6000 | 60 | Ostatnia Przeprowadzka |
| Lodówka z zapasami, tort, bieżnia | 5-120 | 50-4000 | 10-90 | Dieta Cud |
| Klatka z papugą, terrarium, drapak, legowisko | 2-60 | 80-1500 | 15-80 | Zwierzyniec |
| Lalka, portret z oczami, świecznik, tabliczka ouija | 1-15 | 20-3000 | 30 | Nawiedzona Okazja |
