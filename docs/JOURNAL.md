# Dnevnik rada

Kratki zapisi o tome šta je urađeno, šta je zapelo i zašto su odluke donesene. Najnoviji unos je na vrhu.

## Šablon unosa

```
## YYYY-MM-DD: <kratak naslov>

**Kontekst:** zašto sam se ovim bavio.
**Danas urađeno:** šta je stvarno ušlo u repo.
**Problemi:** šta nije išlo kako sam očekivao.
**Rješenje/odluke:** kako sam to riješio i zašto baš tako.
**Sljedeće:** prvi naredni korak.
```

## 2026-12-21: Desktop ekrani šifarnika

**Kontekst:** API za šifarnike je bio gotov, a desktop je za Gradove, Sportove i Ostale šifarnike još prikazivao praznu stranicu. Ovo je prvi pravi admin ekran, pa sam htio da tabela, filter traka i forma budu obrazac koji kasnije koriste i objekti, tereni, korisnici i rezervacije.
**Danas urađeno:** Filter traka (pretraga po nazivu, status i dugme "Traži"), tabela sa serverskom paginacijom ("Prikazano 1–20 od 47" i brojevi stranica), modal forme s "X" gore desno, potvrdni dijalog i akcija u tabeli koja je onemogućena uz tooltip s razlogom. Sve to koristi jedan ekran liste koji za svaki šifarnik dobija kratak opis: rutu, nazive, dodatna polja i kolone. Gradovi i Sportovi imaju svoje stavke u meniju, a ostalih šest šifarnika su tabovi. Statusi rezervacija biraju boju iz prigušene palete. U `sportreserve_core` su dodani modeli šifarnika, `PagedResult`, validatori naziva, poštanskog broja i opisa (iste poruke kao backend), potvrdni dijalog i padajuća lista s labelom iznad polja.
**Problemi:** Backend vraća šifarnike sortirane po nazivu, a upute traže da poslije snimanja novi zapis bude na vrhu liste. Sistemski statusi i role imaju pravila koja backend provjerava tek kad zahtjev stigne, pa bi korisnik prvo kliknuo, a tek onda saznao da akcija nije dozvoljena. Brzo klikanje po stranicama moglo je pustiti da stariji odgovor stigne poslije novijeg i pokaže pogrešnu stranicu.
**Rješenje/odluke:** Sortiranje na backendu sam ostavio, jer je po nazivu ispravno za padajuće liste. Ekran sačuvani zapis prikači na vrh liste dok se ne promijeni pretraga ili stranica. Za sistemske zapise su Obriši i Deaktiviraj onemogućeni, a tooltip pokazuje istu poruku koju bi vratio backend. Status "Otkazana" u formi ima isključen prekidač za uračunavanje u vrijednost, s objašnjenjem. Deaktivacija i brisanje traže potvrdu, a aktivacija ne, jer se lako vrati. Kad se zapis koristi, prikaže se poruka backenda koja kaže ko ga koristi, bez automatske deaktivacije. Paleta boja ima i boje sistemskih statusa iz seeda, a kod izmjene se ponudi i boja koja nije u paleti, da se postojeća vrijednost ne izgubi. Svaki zahtjev liste nosi redni broj, pa se zastarjeli odgovor odbaci.
**Sljedeće:** API objekata i terena (task 14).

## 2026-12-21: API za svih osam šifarnika

**Kontekst:** Generički CRUD je bio spreman, ali ga nijedan pravi šifarnik nije koristio. Upute traže CRUD za sve referentne podatke, a prijava za njih ima i pravila: naziv se ne smije ponoviti, zapis koji se koristi se samo deaktivira, a sistemski statusi i role se ne diraju.
**Danas urađeno:** Rute za gradove, sportove, vrste podloge, tipove terena, statuse rezervacija, razloge otkazivanja, razloge blokade i role, svaka s listom, detaljem, dodavanjem, izmjenom i brisanjem. Provjera jedinstvenog naziva je na jednom mjestu za sve šifarnike i vraća poruku tipa "Grad Mostar već postoji.". Brisanje zapisa koji se koristi nabroji ko ga koristi i koliko puta. Sport se ne može deaktivirati dok ima aktivnih terena. Sistemski statusi se ne mogu obrisati ni deaktivirati, a status "Otkazana" se ne može uračunati u vrijednost. Sistemske role se ne mogu obrisati, preimenovati ni deaktivirati. Korisnik mobilne aplikacije u listama dobija samo aktivne zapise, a role vidi samo administrator.
**Problemi:** Za pravilo pri izmjeni servis mora znati novi naziv prije nego što se podaci prepišu, a svaki šifarnik ima svoj request. Ako bi se lista samo aktivnih zapisa nametnula mobilnoj, ne bi išla u keš, jer je do sada svaki filter preskakao keš, pa bi keš pomagao samo desktopu. Za testove "u upotrebi" trebala je rezervacija u testnoj bazi, ali SQLite ne generiše kolonu za verziju reda, a EF je ne šalje sam.
**Rješenje/odluke:** Svi requesti šifarnika nasljeđuju jednu klasu s nazivom i statusom, pa bazni servis zna naziv i validira ga jednom. Naziv se prije provjere skrati za razmake. Kod i oznaka sistemskog zapisa nisu u requestu, pa ih API ne može promijeniti. Role i statusi koje doda administrator su uvijek nesistemski. Keš sada pamti prvu stranicu posebno za aktivne, neaktivne i sve, a pretraga po nazivu i dalje ide u bazu. Za ne-admina se filter aktivnih postavlja u controlleru, jer servis ne zna ko šalje zahtjev. U testu se rezervacija upisuje direktnim SQL-om. Ako dva administratora u istoj sekundi upišu isti naziv, drugi dobija grešku baze. To je rijetko i zabilježeno.
**Sljedeće:** Desktop: generički ekran tabele i šifarnici (task 13).

## 2026-12-21: Generički CRUD za šifarnike

**Kontekst:** Sistem ima osam šifarnika (gradovi, sportovi, podloge, tipovi terena, statusi, dva razloga i role) i svaki treba listu s pretragom i paginacijom, detalj, dodavanje, izmjenu i brisanje. Pisati to osam puta značilo bi osam kopija istog koda, pa sam prvo napravio zajednički obrazac, kao na vježbama.
**Danas urađeno:** Search objekat s brojem stranice, veličinom stranice i pretragom, i `PagedResult` kao jedan oblik odgovora za svaku listu. Bazni servisi za čitanje i za pisanje, s mjestima za pravila prije dodavanja, izmjene i brisanja, i pomoćnom metodom koja odbije brisanje zapisa koji se koristi i kaže ko ga koristi. Sloj za šifarnike dodaje pretragu po nazivu, filter aktivnih i sortiranje po nazivu. Keš za prvu stranicu šifarnika i bazni controlleri: čitanje za svakog prijavljenog, pisanje samo za administratora. Mapiranje ide preko Mapstera.
**Problemi:** Nijedan šifarnik još ne koristi ove klase, a htio sam ih provjeriti kroz pravi HTTP zahtjev, s prijavom i ulogama. Za keš je trebalo smisliti kako ga poništiti bez pamćenja svih ključeva koji su upisani.
**Rješenje/odluke:** Testovi koriste mali testni šifarnik nad tabelom gradova, koji postoji samo u test projektu. Prvi stvarni šifarnici dolaze u sljedećem tasku. Veličina stranice preko 100 se spušta na 100 umjesto da se odbije, pa nijedna lista ne može vratiti više redova. Keš za svaki entitet drži broj verzije u ključu. Svaka izmjena kroz servis poveća verziju, pa se stari unosi više ne čitaju i sami isteknu za 10 minuta. Filtrirane liste ne idu u keš. Pravilo za izmjenu se izvršava prije nego što se novi podaci prepišu, da može uporediti staru i novu vrijednost.
**Sljedeće:** API za svih osam šifarnika (task 12).

## 2026-12-21: Logo aplikacije

**Kontekst:** Obje aplikacije su imale podrazumijevanu Flutter ikonu, a na ekranima nije bilo nikakvog znaka. Htio sam da aplikacija na telefonu i na Windowsu izgleda kao gotov proizvod.
**Danas urađeno:** Mobilna ima adaptivnu Android ikonu s teal pozadinom i jednobojnu verziju za temirane ikone (Android 13+). Desktop `.exe` ima novu ikonu u veličinama 16, 32, 48 i 256 px. Znak je na ekranima prijave obje aplikacije i u meniju desktopa, preko zajedničkog widgeta `SrLogo` iz core paketa.
**Problemi:** Generator ikona podrazumijevano uvlači znak još 16%, pa bi na telefonu bio sitan, iako je slika već pripremljena za sigurnu zonu adaptivne ikone. Slike znaka od 512×512 imale su prazan prostor iznad i ispod, pa bi znak na ekranu bio upola niži od zadate visine. Prvi Windows build poslije zamjene ikone pao je zbog pokvarenog keša u `build/`.
**Rješenje/odluke:** Uvlačenje sam isključio, a prije toga izmjerio da je cijeli znak unutar sigurnog kruga (293 od 313 px od centra). Slike za ekrane sam izrezao na granice znaka. SVG verziju ne koristim, jer bi za nju trebao dodatni paket, a PNG je dovoljno oštar. Ikone se generišu iz slika u `assets/launcher/`, pa se mogu ponovo napraviti jednom komandom. Za Windows je bio dovoljan `flutter clean`.
**Sljedeće:** Generički read/CRUD servisi i controlleri (task 11).

## 2026-12-21: Prijava, registracija i reset lozinke u aplikacijama

**Kontekst:** Backend je već imao prijavu, registraciju, odjavu i reset lozinke, ali obje aplikacije su otvarale shell bez prijave. Ovo je i prva forma u Flutteru, pa sam htio da njen obrazac odmah bude onaj koji će koristiti sve kasnije forme.
**Danas urađeno:** U `sportreserve_core` su stanje prijave (`AuthController`), čuvanje tokena u sigurnom skladištu platforme i zajednička forma za prijavu. Tu su i dijelovi svake forme: polje s labelom iznad i greškom ispod, validatori s istim pravilima i porukama kao backend, mixin koji šalje formu i pamti grešku servera, te dugme koje je onemogućeno dok zahtjev traje. Desktop ima ekran za prijavu i "Administrator | Odjava" gore desno. Mobilna ima prijavu, registraciju poslije koje je korisnik odmah prijavljen, reset lozinke u dva koraka i odjavu na profilu. Aplikacija pri startu provjeri sačuvan token s `GET /users/me`.
**Problemi:** `ApiClient` je svaki 401 tretirao kao isteklu sesiju i odjavljivao korisnika, iako 401 može doći i sa rute za koju korisnik nije ni bio prijavljen. Token se uopšte nije slao uz zahtjeve. Kontroler prijave koristi API klijent, a API klijent na 401 zove kontroler, pa bi njihovo direktno povezivanje napravilo krug. Od ovog taska aplikacije imaju plugin s nativnim kodom (`flutter_secure_storage`), a na Windowsu Flutter takve pluginove povezuje symlinkovima i bez uključenog Developer Mode build ne prolazi.
**Rješenje/odluke:** Na 401 se odjavljuje samo kad je zahtjev nosio token, a korisnik vidi poruku backenda ako je odgovor ima. Klijent token čita iz malog objekta koji mijenja samo kontroler, pa kruga nema. Lokalna odjava zbog 401 ne zove `/auth/logout`, pa više istovremenih 401 napravi samo jednu odjavu. Obična odjava briše sesiju i kad server ne odgovori. Kad server ne odgovara pri startu, aplikacija pokaže grešku s dugmetom "Pokušaj ponovo" i ne briše sačuvanu sesiju. Router se ne gradi iznova kad se prijava promijeni, nego samo ponovo izračuna preusmjeravanje. Dugme za novi kod je onemogućeno 60 sekundi, uz tekst koliko još treba čekati. Testovi zamjenjuju sigurno skladište i HTTP vezu, a JSON odgovore sam provjerio i na pravom API-ju: 403 za pogrešnu aplikaciju, 401 s porukom za opozvan token i grešku `email` za zauzet email.
**Sljedeće:** Ručna provjera na Windowsu i Android emulatoru, kad Developer Mode bude uključen.

## 2026-12-20: Reset lozinke

**Kontekst:** Korisnik koji zaboravi lozinku mora je moći promijeniti sam, a da odgovor na zahtjev ne otkrije postoji li račun s tim emailom.
**Danas urađeno:** `POST /auth/forgot-password` šalje šestocifreni kod na email, a `POST /auth/reset-password` s tim kodom postavlja novu lozinku. Kod važi 15 minuta i može se iskoristiti jednom, a u bazi je samo njegov hash. Ovo je prvi put da API stvarno objavi poruku koju Worker pretvori u email.
**Problemi:** Ograničenje od 5 pokušaja nije dovoljno samo provjeriti u kodu: istovremeni zahtjevi bi svi pročitali isti broj i svi prošli. Isto je važilo i za razmak između kodova: prva verzija bi na više zahtjeva odjednom poslala više emailova. Uz to bi neko mogao poslije svakih 5 pokušaja tražiti novi kod i pogađati dalje.
**Rješenje/odluke:** Provjera i brojanje pokušaja su jedna SQL naredba, a iskorišten kod i nova lozinka se upisuju u istoj transakciji. Novi kod se može tražiti tek poslije 60 sekundi, a zahtjevi za isti račun čekaju jedan drugog, jer transakcija prvo zaključa red korisnika. Provjerio sam to na SQL Serveru: 20 istovremenih zahtjeva za kod napravi jedan kod i jedan email, a od 20 istovremenih pogrešnih unosa upisano je tačno 5 pokušaja i poslije toga je odbijen i tačan kod. Poruka je ista za nepoznat račun, pogrešan i istekao kod, a kod se hashira i za nepostojeći račun, da razlika u trajanju odgovora bude što manja. Mala razlika ostaje, jer se samo za postojeći račun upisuje kod i čeka potvrda brokera. Reset ne odjavljuje uređaje koji su već prijavljeni, njihov token važi do isteka.
**Sljedeće:** Prijava, registracija i reset lozinke u Flutter aplikacijama.

## 2026-12-20: Slanje emailova kroz Worker

**Kontekst:** Reset lozinke, potvrda i otkazivanje rezervacije šalju email, a korisnik ne treba čekati SMTP server. Zato API samo objavi poruku na RabbitMQ, a email šalje Worker.
**Danas urađeno:** API ima publisher koji čeka potvrdu brokera. Worker sluša red `email`, sastavi tekst iz baze, pošalje ga i upiše ishod u `EmailNotifications`. Postoje tekstovi za sva četiri tipa emaila. Kad slanje ne uspije, Worker pokuša još četiri puta, poslije 1, 2, 4 i 8 sekundi, pa poruku prebaci u `email.dlq`. Ista poruka se ne šalje dvaput. Reset lozinke i rezervacije još ne objavljuju poruke, to dolazi s tim funkcionalnostima.
**Problemi:** Poruka poslana u red koji ne postoji nestane bez ikakve greške, a Worker kreće poslije API-ja. Kad sam ugasio Mailpit i zaustavio Worker usred slanja, Docker ga je morao nasilno ugasiti: DNS upit za server kojeg nema traje nekoliko sekundi i ne može se prekinuti.
**Rješenje/odluke:** Redove sada deklarišu i API i Worker, a publisher traži potvrdu, pa se nepostojeći red vidi kao greška. Priprema i slanje se ponavljaju odvojeno, pa kratak restart baze ne prebaci cijeli red u `email.dlq`. Upis ishoda poslije slanja se ne ponavlja, jer bi inače greška baze poslala isti email više puta. Pri gašenju Worker više ne čeka DNS, a nezavršena poruka ostaje u redu i stiže poslije ponovnog pokretanja. Ako objava ne uspije, zahtjev korisnika svejedno uspijeva, jer je promjena već u bazi, a greška ostaje u logu. Worker adresu čita iz baze, pa je poruka ne nosi. Čitanje rezervacije sam provjerio ručno nad SQL Serverom, jer SQLite u testovima ne može upisati rezervaciju.
**Sljedeće:** Reset lozinke kodom koji stiže na email.

## 2026-12-20: Registracija, prijava i odjava

**Kontekst:** Svaki sljedeći endpoint mora znati ko ga zove. Zato su prvi na redu prijava i token, prije bilo kojeg ekrana.
**Danas urađeno:** `POST /auth/register`, `POST /auth/login`, `POST /auth/logout` i `GET /users/me`. Prijava prima email ili korisničko ime i aplikaciju iz koje dolazi, pa administrator ne može u mobilnu, a korisnik ne može u desktop. Odjava upisuje broj tokena u `RevokedTokens`, a API na svakom zahtjevu provjerava da token nije opozvan i da je korisnik aktivan. Testovi šalju stvarne HTTP zahtjeve na API u memoriji, sa SQLite bazom, pa rade i u CI-ju. Jedan test pada ako neki controller ostane bez `[Authorize]`.
**Problemi:** Paket za JWT povlači stariju verziju `Microsoft.Bcl.Cryptography` s poznatom ranjivošću, pa je build pao. Za neispravan JSON ASP.NET je vraćao engleski tekst s internim nazivom tipa. SQLite razlikuje velika i mala slova, a SQL Server ne, pa testovi ne pokazuju ponašanje prave baze za `DESKTOP` i `desktop`.
**Rješenje/odluke:** Dodao sam direktnu referencu na ispravljenu verziju paketa umjesto da utišam upozorenje. Klijent sada uvijek dobija naziv polja u istom obliku i poruku na bosanskom. Velika i mala slova sam provjerio ručno na SQL Serveru. Za nepostojeći račun se lozinka svejedno provjerava, nad lažnim hashom, da se po trajanju odgovora ne vidi postoji li račun. Da je račun deaktiviran, sazna samo onaj ko unese tačnu lozinku. Rezultat provjere tokena se pamti 30 sekundi da baza ne dobija dva upita po zahtjevu, a odjava ga odmah poništi.
**Sljedeće:** RabbitMQ publisher i Worker koji šalje emailove.

## 2026-12-20: Podaci za testiranje

**Kontekst:** Prazna baza ne pokazuje ništa, ni meni dok pravim ekrane ni profesoru kad pokrene rad. Htio sam da poslije `docker compose up` odmah postoje objekti, termini, korisnici i pola godine rezervacija.
**Danas urađeno:** API pri startu napuni bazu ako u njoj nema nijednog korisnika. Nastaje 14 objekata s 36 terena, 16 korisnika i oko 350 rezervacija s historijom statusa, zapisima o emailovima i pregledima objekata. Dodao sam i `PasswordHasher` (PBKDF2), koji će koristiti i prijava i reset lozinke. Pristupni podaci su u README-u.
**Problemi:** Datumi moraju biti relativni na dan pokretanja, inače bi za mjesec dana sve bilo u prošlosti, pa EF `HasData` nije dolazio u obzir. Uz to CI nema SQL Server, a htio sam testove koji dokazuju da se rezervacije ne preklapaju.
**Rješenje/odluke:** Pravljenje podataka sam odvojio od upisa. `SeedData` sve napravi u memoriji za zadani trenutak, a `DataSeeder` to upiše u jednoj transakciji. Zato testovi rade bez baze i provjeravaju ista pravila za običan dan, za Novu godinu iza ponoći i za dane poslije pomjeranja sata. Rezervacije poštuju sve što će važiti i u aplikaciji: raspored, blokade, otkazivanje do dva sata prije početka i, gledano u trenutku pokretanja, najviše tri predstojeće po korisniku. Dvije potvrđene rezervacije su namjerno ostale s prošlim terminom, da se vidi kad ih Worker bude sam završavao.
**Sljedeće:** Registracija, prijava i odjava (JWT).

## 2026-12-18: Model baze

**Kontekst:** Prije prve funkcionalnosti htio sam cijelu šemu na jednom mjestu, da kasnije dodajem logiku, a ne tabele.
**Danas urađeno:** 19 tabela, 11 glavnih i 8 šifarnika, svaka kao entitet sa svojom EF konfiguracijom, i prva migracija `InitialSchema`. Šifarnici dijele baznu klasu s nazivom i oznakom aktivan. Datum kreiranja i izmjene upisuje interceptor, a ne svaki servis posebno. Dijagram je u `docs/erd.mmd`. Testovi čitaju EF model bez baze, pa rade i u CI-ju.
**Problemi:** Filter unique indeksa u SQL Serveru ne može gledati status iz druge tabele, a otkazana rezervacija mora osloboditi termin. Uz to je migracija koju EF generiše rušila build zbog neiskorištenog `using`.
**Rješenje/odluke:** Rezervacija ima kolonu `HoldsSlot`, koja je tačna dok je na čekanju ili potvrđena, i unique indeks nad terenom i početkom važi samo za takve redove. Tako baza odbije drugu rezervaciju istog termina i kad dva zahtjeva stignu istovremeno. Kolona `RowVersion` čuva od toga da potvrda korisnika i automatski istek prepišu jedno drugo. Nijedan strani ključ nije kaskadni, jer se rezervacije i historija nikad ne brišu. Folder s migracijama je označen kao generisan kod, pa se na njega ne primjenjuju pravila stila. Baza provjerava i da historija statusa uvijek navodi ko je napravio promjenu, osim kad je napravi sistem. Jedan test pada ako promijenim entitet, a zaboravim napraviti migraciju.
**Sljedeće:** Seed podataka za testiranje.

## 2026-12-18: CI na GitHub Actions

**Kontekst:** Build i testove sam do sada pokretao samo na svom računaru. Htio sam da GitHub provjeri svaki PR prije nego što uđe u `development`, da pokvaren kod ne može proći ni kad nešto zaboravim pokrenuti.
**Danas urađeno:** Workflow `.github/workflows/ci.yml` koji se pokreće na svaki PR prema `development` i `main`. Ima dva posla koji rade paralelno: `backend` gradi rješenje tako da je svako upozorenje greška i pokreće testove, a `flutter` za core, mobilnu i desktop aplikaciju radi `pub get`, `analyze` i `test`. Komande su iste one koje pokrećem lokalno. Flutter je zaključan na verziju 3.50.3 koju imam lokalno, a .NET verziju CI čita iz `global.json`. Oba checka su sada obavezna u pravilima grana `development` i `main`.
**Problemi:** Za keširanje NuGet paketa potreban je `packages.lock.json`, a projekti ga ne koriste. Nisam znao ni hoće li build na Linuxu izbaciti neko upozorenje kojeg na Windowsu nema.
**Rješenje/odluke:** NuGet keš sam izostavio, jer bi lock fajlovi značili izmjenu svih projekata samo da build traje desetak sekundi kraće. Linux build je prošao bez ijednog upozorenja, sa svih 26 backend i 53 Flutter testa. Da bih bio siguran da CI stvarno hvata greške, na privremenoj grani sam namjerno ostavio neiskorištenu varijablu. Check `backend` je pao na CS0219, a tu granu i njen PR sam zatim obrisao. Workflow smije samo čitati repo i ne koristi nikakve tajne.
**Sljedeće:** Sprint 1, model baze: entiteti, konfiguracije, prva migracija i ERD.

## 2026-12-18: Kostur Flutter aplikacija

**Kontekst:** Prije prvog ekrana trebale su mi obje aplikacije koje se pokreću, s istom temom i jednim API klijentom, da svaki sljedeći ekran samo uđe u gotov okvir.
**Danas urađeno:** Tri paketa u `sportreserve.frontend/`: `sportreserve_core`, `sportreserve_mobile` (Android) i `sportreserve_desktop` (Windows). U core-u su konfiguracija (adresa API-ja samo kroz `--dart-define=API_BASE_URL`), API klijent koji čita poruke grešaka u istom obliku u kojem ih backend šalje, tema po mockupima i zajednički widgeti (status pilula, cijena u KM, datum, prazno stanje i stanje greške). Desktop ima lijevi meni kao mockup sportskih objekata, s četiri grupe i deset stavki, a mobilna donju navigaciju Objekti, Rezervacije i Profil s teal zaglavljem. Stavke za sada vode na prazne stranice, a svaku će zamijeniti njen ekran.
**Problemi:** Kad sam izračunao kontrast boja s mockupa, sivi pomoćni tekst `#64748B` na sivoj pozadini imao je 4,34:1, ispod potrebnih 4,5:1. Isto je bilo s crvenim tekstom na svijetlocrvenoj piluli za otkazanu rezervaciju. Flutter 3.50 je izdvojio Material u zaseban paket `material_ui`, pa stari `flutter_localizations` daje lokalizacije za drugu klasu i ne radi s njim. Android build s .NET pravilom `[Dd]ebug/` iz `.gitignore` nije vidio `src/debug/AndroidManifest.xml`.
**Rješenje/odluke:** Pomoćni tekst je tamniji (`#475569`), a crvena pilula ima tamniji tekst (`#B91C1C`). Test kontrasta provjerava svaki par boja iz teme, pa niko ne može kasnije slučajno vratiti slabiju boju. Lokalizacije uzimam iz `material_ui`. Dozvolu za internet sam stavio u glavni manifest, jer i release APK mora zvati API, pa su debug i profile manifesti postali višak. HTTP bez TLS-a je dozvoljen samo za `10.0.2.2` i `localhost`. Bez `API_BASE_URL` aplikacija ne pada, nego pokaže poruku s tačnom komandom.
**Sljedeće:** CI na GitHub Actions za backend i sva tri Flutter paketa.

## 2026-12-17: Docker Compose

**Kontekst:** Profesor pokreće rad jednom komandom, `docker compose up`. Prije bilo kakve funkcionalnosti htio sam da se baza, RabbitMQ, Mailpit, API i Worker dižu zajedno i u pravom redoslijedu.
**Danas urađeno:** `docker-compose.yml` s pet servisa i eksplicitnim verzijama image-a, Dockerfile za API i za Worker (build u SDK image-u, pokretanje u manjem runtime image-u, kao korisnik bez root prava) i `.dockerignore`. API pri startu primijeni migracije, a Worker se spoji na RabbitMQ i napravi redove `email` i `email.dlq`. Oba to ponove nekoliko puta ako baza ili broker još nisu spremni. README sada opisuje pokretanje kroz Docker.
**Problemi:** Ponovni pokušaji u početku nisu radili. Kad baza nije dostupna, EF Core ne baca `SqlException` direktno nego ga umota u `InvalidOperationException`, pa ga moj `catch` nije uhvatio i API se srušio. Primijetio sam to tek kad sam namjerno ugasio SQL Server i restartovao API. Drugi problem: dok se SQL Server tek diže, baza postoji, ali još nije dostupna, pa EF pokuša da je napravi ponovo i dobije grešku da već postoji. Uz to je aspnet image podrazumijevano slušao na portu 8080 i u logu je stajalo upozorenje.
**Rješenje/odluke:** Hvatam `SqlException` i kad je umotan, a ostale greške i dalje zaustavljaju start, jer znače grešku u kodu. Grešku "baza već postoji" za vrijeme oporavka rješava sljedeći pokušaj. Nisam uključio `EnableRetryOnFailure`, jer bi tada svaka transakcija morala ići kroz posebnu strategiju izvršavanja, a rezervacija termina upravo zavisi od transakcije. API ne otvara port dok baza nije spremna, pa Docker provjerava samo da li port odgovara i nema potrebe za javnom `/health` rutom. Worker čeka da API bude spreman. Podrazumijevani port 8080 sam isključio u Dockerfile-u.
**Sljedeće:** Flutter kostur (core paket, mobilna i desktop aplikacija).

## 2026-12-17: Kostur backenda

**Kontekst:** Prije prve funkcionalnosti trebao mi je backend u koji se sve kasnije samo uklapa: slojevi, konfiguracija na jednom mjestu i isti oblik greške za svaki endpoint.
**Danas urađeno:** .NET 10 rješenje s projektima Model, Services, API, Worker i Tests. Build pravila su zajednička (`Directory.Build.props`, upozorenja su greške, neiskorišteni `using` ruši build), a `global.json` zakucava SDK 10. Konfiguracija ide kroz Options klase koje se pune iz env varijabli i provjeravaju pri startu. Dodao sam `.env.example`, custom izuzetke, `ErrorResponse` i `ExceptionMiddleware` koji ih mapira na HTTP statuse. Testovi pokrivaju middleware, provjeru konfiguracije i učitavanje `.env` fajla.
**Problemi:** Kad je falilo više varijabli, host je ispisao stack trace i ugasio se prije nego što sam stigao zapisati poruku, pa je i moj log pao jer je logger već bio zatvoren. Na mašini su instalirani SDK 8, 10 i 11, pa bi bez `global.json` build išao sa 11.
**Rješenje/odluke:** Provjeru konfiguracije pozivam sam, prije `RunAsync`, i ispišem sve varijable koje fale odjednom, bez vrijednosti, pa izađem s kodom 1. Svaki servis provjerava samo ono što koristi, pa API ne pada zbog SMTP postavki. Port API-ja je samo u `API_PORT`, a ne i u `launchSettings.json`. Validacija zahtjeva ide preko DataAnnotations. Klasa za CORS postavke se zove `CorsPolicyOptions`, jer ASP.NET već ima `CorsOptions`.
**Sljedeće:** Docker Compose (baza, RabbitMQ, Mailpit, API i Worker).

## 2026-12-16: Postavka repozitorija

**Kontekst:** Repo za seminarski je postojao, ali je bio prazan. Prije prvog reda koda htio sam imati ispravan `.gitignore`, grane i dogovoren način rada, da historija od početka bude uredna.
**Danas urađeno:** Dodao sam `.gitignore` za .NET, Flutter, IDE fajlove i lokalne tajne, kostur README-a na engleskom, ovaj dnevnik i šablon za pull requestove. Napravio sam grane `main` i `development`.
**Problemi:** Na besplatnom GitHub planu zaštita grana (rulesets) ne radi na privatnom repou.
**Rješenje/odluke:** Repo postaje javan odmah, a ne tek pred predaju, da zaštita `main` i `development` radi od prvog dana. Od sada sve ide preko zasebne grane i PR-a u `development`, uz merge commit. U `main` ulazi samo release na kraju sprinta. `.env` se ne commituje, nego samo `.env.example`.
**Sljedeće:** Kostur backenda (.NET rješenje, konfiguracija i obrada grešaka).
