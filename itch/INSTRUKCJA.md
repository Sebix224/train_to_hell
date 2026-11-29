# Publikacja na itch.io krok po kroku

## Stan na 29 listopada 2026

Gotowe:
- strona https://sebix224.itch.io/train-to-hell jest zapisana jako **Draft** (widoczna tylko dla właściciela): opis, okładka, 8 zrzutów, tagi, cena „$0 or donate” ($2), ujawnienie AI, komentarze, okno gry 1280×720, motyw (baner, kolory, fonty Courier Prime i Grenze Gotisch);
- zmienna GitHub `ITCH_TARGET` = `sebix224/train-to-hell`.

Do zrobienia:
1. Wygenerować klucz na https://itch.io/user/settings/api-keys i dodać go jako sekret: `gh secret set BUTLER_API_KEY --repo Sebix224/train_to_hell`.
2. Ponownie uruchomić build wydania v0.1.1 (wyśle kanały `windows` i `html5` na itch.io).
3. Na itch.io w **Edit game** zaznaczyć przy kanale `html5` „This file will be played in the browser”.
4. Sprawdzić stronę i grę, potem ustawić Visibility na **Public**.
5. (Później, opcjonalnie) wypłaty: Settings → Payouts, tryb *Collected by itch.io* i metoda Payoneer (wypłata na konto bankowe) albo PayPal. Formularz podatkowy jest darmowy, a opłatę $3 itch.io potrąca z pierwszej wypłaty.

Wszystkie teksty są w [OPIS.md](OPIS.md), a obrazki w tym folderze. Podgląd strony: otwórz [strona.html](strona.html) w przeglądarce.

## 1. Konto i wypłaty (raz)

1. Załóż konto na [itch.io](https://itch.io/register), jeśli go nie masz.
2. **Settings → Payment / Payouts:** podłącz PayPal albo Stripe. Bez tego nikt nie wpłaci pieniędzy.
   - *Direct to you* (PayPal): wpłaty idą od razu na Twoje konto.
   - *Collected by itch.io*: itch zbiera wpłaty i wypłaca je co jakiś czas, ale najpierw trzeba wypełnić formularz podatkowy (tax interview).

## 2. Nowy projekt

Wejdź w **Dashboard → Create new project** i uzupełnij pola z tabeli w [OPIS.md](OPIS.md): tytuł, adres `train-to-hell`, slogan, Classification: Games, Kind of project: **HTML**, Release status: In development.

## 3. Pliki gry

Pobierz oba pliki z [najnowszego wydania na GitHubie](https://github.com/Sebix224/train_to_hell/releases/latest):

| Plik | Ustawienie na itch.io |
|---|---|
| `TrainToHell-web.zip` | zaznacz **This file will be played in the browser** |
| `TrainToHell-windows.zip` | zaznacz **Windows** |

**Embed options** (gra w przeglądarce): Viewport 1280 × 720, Fullscreen button włączony, Mobile friendly wyłączony. SharedArrayBuffer nie jest potrzebny.

## 4. Cena

**Pricing: $0 or donate**, Suggested donation: **$2**. Gra jest darmowa, a kto chce, może wrzucić dowolną kwotę.

## 5. Opis, okładka i zrzuty

- **Description:** otwórz `strona.html`, zaznacz tekst z lewej kolumny (od tytułu do stopki), skopiuj i wklej do edytora opisu.
- **Cover image:** `okladka_630x500.png`
- **Screenshots:** pliki `scena_*.png` i `zrzut_*.png` (kolejność w [OPIS.md](OPIS.md)).
- **Genre, Tags, AI disclosure, Languages, Inputs:** z tabeli w [OPIS.md](OPIS.md).

Zapisz projekt jako **Draft**.

## 6. Wygląd strony

Na stronie projektu kliknij **Edit theme**:
- Banner: `baner_960x320.png`
- kolory z tabeli „Motyw strony” w [OPIS.md](OPIS.md)

## 7. Publikacja

Sprawdź stronę i uruchom grę w przeglądarce. Potem w **Edit game** ustaw Visibility na **Public**.

## 8. Automatyczne aktualizacje (opcjonalnie)

Po tym każde nowe wydanie na GitHubie (Releases) samo trafi na itch.io:

1. Na itch.io: **Settings → API keys → Generate new API key**.
2. Na GitHubie w repozytorium: **Settings → Secrets and variables → Actions**
   - zakładka **Secrets**: `New repository secret`, nazwa `BUTLER_API_KEY`, wartość: klucz z itch.io;
   - zakładka **Variables**: `New repository variable`, nazwa `ITCH_TARGET`, wartość: `twoja-nazwa-na-itch/train-to-hell`.
3. Gotowe. Kanały `windows` i `html5` aktualizują się przy każdym wydaniu. Pliki wysłane ręcznie w kroku 3 możesz wtedy usunąć, żeby nie dublowały się z kanałami.
