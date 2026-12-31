# Sistem preporuke sportskih objekata

Korisnik na početnom ekranu mobilne aplikacije vidi sekciju "Preporučeno za tebe": do pet sportskih objekata i uz svaki jedan ili dva razloga zbog kojih je preporučen.

## Pristup

Preporuka je kombinacija dva pristupa:

- **Na osnovu sadržaja (content-based):** osobine objekta (sportovi, grad, cijene) porede se s onim što je korisnik do sada rezervisao i pregledao.
- **Popularnost:** objekti koje svi korisnici zajedno više rezervišu dobijaju dodatne bodove. Zahvaljujući tome i novi korisnik dobija preporuke.

Skor je zbir poznatih brojeva, pa se svaka preporuka može objasniti i izračunati ručno.

## Podaci

| Podatak | Tabela | Kada nastaje |
|---|---|---|
| Rezervacije | `Reservations` | korisnik zadrži termin; za preporuke se računa tek kad ga potvrdi |
| Pregledi objekata | `FacilityViews` | korisnik otvori detalje objekta (najviše jedan zapis po objektu u 30 minuta; dva istovremena otvaranja mogu upisati dva) |
| Grad korisnika | `Users` | izmjena profila (registracija ne traži grad) |
| Sportovi i cijene | `Courts` | administrator uređuje terene |

Rezervacija se računa samo ako je bila potvrđena (`ConfirmedAt` nije prazan) i nije otkazana. Termin koji je korisnik zadržao, a nije potvrdio, nije znak interesa.

Preporučuju se samo objekti koje korisnik može otvoriti: aktivan objekat, u aktivnom gradu, s bar jednim aktivnim terenom. To je isto pravilo kao za listu objekata (`PublicFacilityProjections.IsPublic`).

## Signali i težine

Svaki signal ima vrijednost od 0 do 1. Težine i granice su konstante u klasi `RecommendationRules`.

| Signal | Težina | Kako se računa vrijednost |
|---|---|---|
| Sport | 0,35 (`SportWeight`) | udio korisnikovih rezervacija u sportovima koje objekat nudi |
| Grad | 0,25 (`CityWeight`) | 1 ako je objekat u gradu iz profila, inače udio korisnikovih rezervacija u tom gradu |
| Pregledi | 0,15 (`ViewsWeight`) | broj korisnikovih pregleda objekta u zadnjih 30 dana / 5, najviše 1 |
| Popularnost | 0,15 (`PopularityWeight`) | rezervacije svih korisnika potvrđene u zadnjih 30 dana / najveći takav broj među objektima |
| Cijena | 0,10 (`PriceWeight`) | 1 − razlika / (30% prosjeka), najmanje 0 |

Sport, grad iz rezervacija, cijena i poznatost (opisana ispod) računaju se iz svih korisnikovih rezervacija, bez vremenskog ograničenja, jer navike traju duže od mjesec dana. Na zadnjih 30 dana ograničeni su samo pregledi i popularnost.

Kod cijene je *prosjek* prosječna cijena korisnikovih rezervacija, a *razlika* udaljenost najbliže cijene aktivnog terena od tog prosjeka. Ako je prosjek 0 KM, vrijednost je 1 za objekat s besplatnim terenom, a 0 za ostale.

Sport i grad imaju najveće težine jer od njih zavisi da li je objekat korisniku uopšte upotrebljiv. Ostali signali dotjeruju redoslijed.

### Umanjenje za poznate objekte

Bez umanjenja bi prvi uvijek bili objekti u kojima korisnik već igra. Zato se od skora oduzima:

`0,30 (FamiliarityPenalty) × poznatost`

Poznatost je broj korisnikovih rezervacija u tom objektu / 5, najviše 1. Omiljeni objekat i dalje može ostati na listi, ali ne potiskuje nove.

## Formula

```
skor = 0,35 · sport + 0,25 · grad + 0,15 · pregledi + 0,15 · popularnost + 0,10 · cijena − 0,30 · poznatost
```

Objekti se redaju po skoru, od najvećeg. Kod istog skora odlučuje naziv.

## Objašnjenja

Uz svaki objekat idu najviše dva razloga. Razlog dobijaju samo signali koji su stvarno dodali bodove, redom od najvećeg doprinosa (težina × vrijednost). Kod istog doprinosa važi redoslijed iz tabele.

| Signal | Tekst |
|---|---|
| Sport | "Igraš: Mali fudbal" (sport koji korisnik najčešće igra, od onih koje objekat nudi) |
| Grad | "U tvom gradu: Mostar" za grad iz profila, "Tvoje rezervacije u gradu: Sarajevo" za grad iz rezervacija |
| Pregledi | "Nedavno pregledano" |
| Popularnost | "Rezervacija u zadnjih 30 dana: 10" |
| Cijena | "Cijena blizu tvog prosjeka" |

Objekat kojem nijedan signal nije dodao bodove se ne preporučuje, pa preporuka bez objašnjenja ne postoji.

## Novi korisnik (hladan start)

Korisnik bez rezervacija i pregleda ide kroz istu formulu. Sport, pregledi i cijena su tada 0, pa odlučuju samo grad iz profila i popularnost.

Registracija ne traži grad, pa tek registrovan korisnik dobija najpopularnije objekte. Kad u profilu izabere grad, prvo dolaze svi objekti u tom gradu, poredani po popularnosti, a zatim popularni objekti u ostalim gradovima. Grad ide ispred jer nosi 0,25, a popularnost najviše 0,15.

## Primjer računa

Korisnik iz Mostara ima 10 rezervacija s prosječnom cijenom 40 KM: šest za mali fudbal u objektu "SC Most" i četiri za tenis u objektu "Dvorana Vrelo" u Sarajevu. Dozvoljena razlika u cijeni je 30% od 40 KM, dakle 12 KM. Najviše rezervacija u zadnjih 30 dana ima "Dvorana Vrelo" (10).

| | SC Most | Teniski park | Dvorana Vrelo |
|---|---|---|---|
| Grad | Mostar | Mostar | Sarajevo |
| Sportovi | Mali fudbal | Tenis | Mali fudbal, Tenis |
| Najbliža cijena | 40 KM | 34 KM | 46 KM |
| Pregledi korisnika | 5 | 2 | 0 |
| Rezervacije svih korisnika | 8 | 5 | 10 |
| Rezervacije korisnika | 6 | 0 | 4 |

| Doprinos | SC Most | Teniski park | Dvorana Vrelo |
|---|---|---|---|
| Sport | 0,35 · 0,6 = 0,210 | 0,35 · 0,4 = 0,140 | 0,35 · 1 = 0,350 |
| Grad | 0,25 · 1 = 0,250 | 0,25 · 1 = 0,250 | 0,25 · 0,4 = 0,100 |
| Pregledi | 0,15 · 1 = 0,150 | 0,15 · 0,4 = 0,060 | 0 |
| Popularnost | 0,15 · 0,8 = 0,120 | 0,15 · 0,5 = 0,075 | 0,15 · 1 = 0,150 |
| Cijena | 0,10 · 1 = 0,100 | 0,10 · 0,5 = 0,050 | 0,10 · 0,5 = 0,050 |
| Umanjenje | 0,30 · 1 = 0,300 | 0 | 0,30 · 0,8 = 0,240 |
| **Skor** | **0,530** | **0,575** | **0,410** |

Redoslijed je Teniski park, SC Most, Dvorana Vrelo. Bez umanjenja bi prvi bio SC Most, koji korisnik već dobro poznaje. Teniski park ima razloge "U tvom gradu: Mostar" i "Igraš: Tenis".

Isti primjer provjerava test `DocumentationExample_GivesTheSameScores`.

## Implementacija

| Dio | Uloga |
|---|---|
| `GET /recommendations?take=5` | samo za ulogu Korisnik; `take` je od 1 do 10, zadano 5 |
| `RecommendationService` | čita podatke prijavljenog korisnika i objekata, s nekoliko upita čiji broj ne zavisi od broja objekata |
| `RecommendationScorer` | računa skor i razloge, bez pristupa bazi |
| `RecommendationRules` | težine i granice |

Preporuke se računaju pri svakom zahtjevu i ne čuvaju se, pa nova rezervacija ili pregled odmah utiču na njih.

## Ograničenja

- Cijena se poredi po terminu, kako je korisnik i vidi, bez obzira na to da li termin traje 30, 60 ili 90 minuta.
- Skor se računa u memoriji za sve aktivne objekte. To odgovara broju objekata ovog sistema; za hiljade objekata trebalo bi prvo suziti izbor u bazi.
- Preporučuju se objekti, a ne pojedini tereni ili termini.
