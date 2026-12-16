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

## 2026-12-16: Postavka repozitorija

**Kontekst:** Repo za seminarski je postojao, ali je bio prazan. Prije prvog reda koda htio sam imati ispravan `.gitignore`, grane i dogovoren način rada, da historija od početka bude uredna.
**Danas urađeno:** Dodao sam `.gitignore` za .NET, Flutter, IDE fajlove i lokalne tajne, kostur README-a na engleskom, ovaj dnevnik i šablon za pull requestove. Napravio sam grane `main` i `development`.
**Problemi:** Na besplatnom GitHub planu zaštita grana (rulesets) ne radi na privatnom repou.
**Rješenje/odluke:** Repo postaje javan odmah, a ne tek pred predaju, da zaštita `main` i `development` radi od prvog dana. Od sada sve ide preko zasebne grane i PR-a u `development`, uz merge commit. U `main` ulazi samo release na kraju sprinta. `.env` se ne commituje, nego samo `.env.example`.
**Sljedeće:** Kostur backenda (.NET rješenje, konfiguracija i obrada grešaka).
