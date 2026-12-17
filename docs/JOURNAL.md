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
