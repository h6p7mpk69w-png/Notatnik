# Agent SMS + e-mail na iPhone'a

Agent czyta każdego SMS-a, iMessage i e-maila, który dostajesz. Claude ocenia, czy wiadomość jest ważna, według **Twoich zasad**. Ważne i pilne wiadomości wybijają powiadomienie. Terminy trafiają do Kalendarza, a sprawy do załatwienia do Przypomnień. Wszystko zapisuje się w dzienniku.

```
SMS / iMessage ─┐                           ┌─► powiadomienie (ważne: 2, pilne: 3, z dźwiękiem)
                ├─► skrót „Agent – analiza” ─► Claude ─┼─► wydarzenie w Kalendarzu
E-mail (Mail) ──┘    + Twoje zasady.txt                ├─► przypomnienie
                                                       └─► wpis w dzienniku
„Hej Siri, naucz agenta” ──► dopisuje zasadę do zasady.txt
```

Działa bez żadnego serwera. Używa tylko aplikacji **Skróty**, **Mail** i klucza API Claude. Na iPhonie żadna aplikacja nie ma dostępu do SMS-ów, więc to jest jedyna droga.

**Wymagania:** iOS 17 lub nowszy oraz klucz API Anthropic.

---

## Krok 0. Przygotowanie (10 min)

1. **Klucz API.** Wejdź na <https://console.anthropic.com> → *API Keys* → *Create Key* i skopiuj klucz (`sk-ant-...`). W *Billing* doładuj konto i **ustaw miesięczny limit wydatków**, np. 20 $.
2. **Poczta w aplikacji Mail.** *Ustawienia → Aplikacje → Mail → Konta → Dodaj konto*:
   - **iCloud**: zwykle już jest.
   - **Gmail**: wybierz „Google”.
   - **Inna skrzynka (Onet, WP, Outlook…)**: wybierz „Inne → Dodaj konto Mail” i podaj dane IMAP od dostawcy.
   - W *Konta → Pobierz nowe dane* włącz **Push**. Tam, gdzie push nie działa (Gmail), ustaw pobieranie **co 15 minut**.
3. **Powiadomienia.** Sprawdź, że w *Ustawienia → Powiadomienia → Skróty* powiadomienia są włączone. Jeśli używasz trybów skupienia, dodaj Skróty do dozwolonych aplikacji.

---

## Krok 1. Skrót „Naucz agenta” (tworzy plik z zasadami)

Ten skrót zrób jako pierwszy, bo tworzy plik `zasady.txt`.

*Skróty → „+”*, nazwa: **Naucz agenta**. Akcje (nazwy angielskie w nawiasie):

1. **Zapytaj o dane wejściowe** (*Ask for Input*): typ *Tekst*, pytanie: `Na co mam zwracać uwagę?`
2. **Tekst** (*Text*): `- ` + zmienna *Podane dane wejściowe* + ` (dodano ` + *Bieżąca data* + `)`
3. **Dołącz do pliku tekstowego** (*Append to Text File*): plik `Agent/zasady.txt` w folderze *Skróty*, z włączonym „Utwórz nowy wiersz”.
4. **Pokaż powiadomienie** (*Show Notification*): `Zapamiętane: ` + *Podane dane wejściowe*

Uruchom go raz i wpisz pierwsze zasady. Możesz wkleić gotowe przykłady z pliku [`zasady_przyklad.txt`](zasady_przyklad.txt) i poprawić je pod siebie. Później wystarczy powiedzieć **„Hej Siri, naucz agenta”** i podyktować na przykład:

> „Wiadomości od Kasi zawsze pilne”
> „Do 20 grudnia czekam na paczkę z DHL, powiadamiaj mnie”
> „Maile z LinkedIn ignoruj”

**Edycja zasad (opcjonalnie).** Zrób skrót **Zasady agenta** z akcjami:
1. **Pobierz plik z folderu**: `Agent/zasady.txt`
2. **Zapytaj o dane wejściowe**: typ *Tekst*, wartość domyślna = *Plik*, włączone „Pozwól na wiele wierszy”
3. **Zapisz plik**: *Podane dane wejściowe* do `Agent/zasady.txt`, bez pytania o miejsce, z włączonym „Nadpisz, jeśli plik istnieje”

---

## Krok 2. Skrót „Agent – analiza” (mózg)

*Skróty → „+”*, nazwa: **Agent – analiza**. W *Szczegółach* (ikona ⓘ) ustaw, że skrót **odbiera Tekst**.

**A. Zasady i prompt**

1. **Pobierz plik z folderu** (*Get File from Folder*): folder *Skróty*, ścieżka `Agent/zasady.txt`, z **wyłączonym** „Błąd, jeśli nie znaleziono”. Potem **Ustaw zmienną** `Zasady`.
2. **Tekst**: wklej całą zawartość pliku [`prompt_systemowy.txt`](prompt_systemowy.txt), a na końcu dopisz:
   ```
   MOJE ZASADY:
   ```
   Pod spodem wstaw zmienną `Zasady`. Potem **Ustaw zmienną** `System`.
3. **Formatuj datę** (*Format Date*): *Bieżąca data*, format niestandardowy `yyyy-MM-dd HH:mm, EEEE`. Potem **Ustaw zmienną** `Teraz`.
4. **Tekst**:
   ```
   Aktualna data i godzina: [Teraz]

   [Wejście skrótu]
   ```
   Potem **Ustaw zmienną** `Wiadomosc`.

**B. Zapytanie do Claude**

5. **Pobierz zawartość URL** (*Get Contents of URL*): `https://api.anthropic.com/v1/messages`. Rozwiń opcje:
   - **Metoda:** `POST`
   - **Nagłówki:**
     | klucz | wartość |
     |---|---|
     | `x-api-key` | Twój klucz `sk-ant-...` |
     | `anthropic-version` | `2026-10-21` |
     | `anthropic-beta` | `server-side-fallback-2026-07-01` |
     | `content-type` | `application/json` |
   - **Treść żądania: JSON**, z polami:
     | klucz | typ | wartość |
     |---|---|---|
     | `model` | Tekst | `claude-opus-5-5` |
     | `max_tokens` | Liczba | `2000` |
     | `fallbacks` | Tekst | `default` |
     | `system` | Tekst | zmienna `System` |
     | `output_config` | Słownik | w środku: `effort` (Tekst) = `low` |
     | `messages` | Tablica | jeden element typu **Słownik**: `role` (Tekst) = `user`, `content` (Tekst) = zmienna `Wiadomosc` |

**C. Odczytanie odpowiedzi**

6. **Pobierz wartość ze słownika**: klucz `content`, z *Zawartości URL*.
7. **Pobierz element z listy**: **Ostatni element**. Na początku odpowiedzi może być pusty blok „myślenia”, a tekst jest zawsze ostatni.
8. **Pobierz wartość ze słownika**: klucz `text`.
9. **Jeżeli** *Słownik* **nie ma wartości**: **Pokaż powiadomienie** „Agent nie zadziałał” z treścią *Zawartość URL* (będzie w niej komunikat błędu), potem **Zatrzymaj ten skrót**. Zakończ blok „Jeżeli”.
10. **Zastąp tekst**: znajdź `` ```(json)? `` i zastąp pustym tekstem, z włączonym „Wyrażenie regularne”.
11. **Pobierz słownik z wejścia** (*Get Dictionary from Input*). Potem **Ustaw zmienną** `Wynik`.

**D. Działania.** Pola z `Wynik` pobierasz akcją *Pobierz wartość ze słownika*.

12. **Dołącz do pliku tekstowego** `Agent/dziennik.txt`, z włączonym „Utwórz nowy wiersz”:
    `[Teraz] | [waznosc] | [tytul] | [tresc] | [uzasadnienie]`
13. **Jeżeli** `waznosc` **jest** `3`: **Pokaż powiadomienie**, tytuł `🔴 [tytul]`, treść `[tresc]`, z **włączonym** „Odtwórz dźwięk”.
    **W przeciwnym razie, Jeżeli** `waznosc` **jest** `2`: **Pokaż powiadomienie** `[tytul]` / `[tresc]`.
14. **Jeżeli** `wydarzenie_dodaj` **jest** `tak`:
    - **Pobierz daty z wejścia** (*Get Dates from Input*): `wydarzenie_start`. Potem **Ustaw zmienną** `Start`.
    - **Dostosuj datę** (*Adjust Date*): dodaj `wydarzenie_minuty` minut do `Start`. Potem **Ustaw zmienną** `Koniec`.
    - **Dodaj nowe wydarzenie** (*Add New Event*): tytuł `wydarzenie_tytul`, miejsce `wydarzenie_miejsce`, początek `Start`, koniec `Koniec`, notatki `tresc`. Wybierz kalendarz.
    - **Pokaż powiadomienie**: `📅 Dodano: [wydarzenie_tytul]`
15. **Jeżeli** `przypomnienie_dodaj` **jest** `tak`:
    - **Jeżeli** `przypomnienie_termin` **ma dowolną wartość**: **Pobierz daty z wejścia**, potem **Dodaj nowe przypomnienie** z tytułem `przypomnienie_tytul` i alertem w tej dacie.
    - **W przeciwnym razie**: **Dodaj nowe przypomnienie** bez alertu.

**Test.** Uruchom skrót ręcznie (▶). Gdy zapyta o tekst, wklej linię z [`test/przyklady.txt`](test/przyklady.txt). Za pierwszym razem iOS zapyta o zgodę na połączenie z `api.anthropic.com` oraz o dostęp do Kalendarza i Przypomnień. Wybierz **„Zawsze pozwalaj”**. Bez tej zgody automatyzacje będą się zatrzymywać.

---

## Krok 3. Automatyzacja dla SMS-ów i iMessage

*Skróty → Automatyzacja → „+” → **Wiadomość***:
- **Nadawca:** dowolny. Jeśli Twoja wersja iOS wymaga wyboru, zostaw „Wiadomość zawiera” puste i wybierz nadawców.
- Zaznacz **„Uruchom natychmiast”** i wyłącz „Powiadom po uruchomieniu”.

Akcje:
1. *(opcjonalnie, dla prywatności)* **Dopasuj tekst** w *Wejściu skrótu → Treść* z wyrażeniem
   `(?i)(kod|code|hasło|haslo|BLIK|PIN).{0,40}\d{4,8}`.
   Potem **Jeżeli** *Dopasowania* **ma dowolną wartość**: **Zatrzymaj ten skrót**. Dzięki temu kody do banku i BLIK nie opuszczają telefonu.
2. **Tekst**: `Źródło: SMS | Od: [Wejście skrótu → Nadawca] | Treść: [Wejście skrótu → Treść]`
3. **Uruchom skrót** (*Run Shortcut*): **Agent – analiza**, wejście: *Tekst*.

## Krok 4. Automatyzacja dla e-maili

*Automatyzacja → „+” → **E-mail***: nadawca i konto dowolne, z zaznaczonym **„Uruchom natychmiast”**.

1. **Tekst**: `Źródło: E-mail | Od: [Wejście skrótu → Nadawca] | Temat: [Wejście skrótu → Temat] | Treść: [Wejście skrótu → Treść]`
2. **Uruchom skrót**: **Agent – analiza**, wejście: *Tekst*.

Jedna automatyzacja obsługuje wszystkie konta z aplikacji Mail: Gmail, iCloud i IMAP.

---

## Jak uczyć agenta

- **„Hej Siri, naucz agenta”** dopisuje nową zasadę. Agent stosuje ją od następnej wiadomości.
- Co jakiś czas zajrzyj do dziennika. Utwórz skrót **Dziennik agenta**: *Pobierz plik z folderu* `Agent/dziennik.txt`, a potem *Szybki przegląd*. Każdy wpis ma **uzasadnienie**, więc widać, którą zasadę agent zastosował. Jeśli coś ważnego dostało ocenę 0–1, dopisz zasadę, która to naprawi.
- Zasady mogą być tymczasowe („do 20.12…”). Po tej dacie agent sam je pomija.
- Większe zmiany zachowania (skala ważności, kategorie) wprowadzasz w tekście promptu w kroku 2A.

## Koszty

Każda wiadomość to jedno zapytanie do Claude. Na modelu **Claude Opus 5.5** jedna typowa wiadomość kosztuje około **1–2 centów**. Przy 100 wiadomościach dziennie daje to **ok. 30–45 $ miesięcznie**, a długie newslettery kosztują więcej.

Jeśli to za dużo, w kroku 5 zmień `model` na **`claude-haiku-5-5`**. Jest około 40 razy tańszy (poniżej 1–2 $ miesięcznie przy tym samym ruchu), ale gorzej radzi sobie z niejednoznacznymi wiadomościami. Pole `fallbacks: default` przy Haiku usuń. W konsoli Anthropic zawsze trzymaj limit wydatków.

Możesz to sprawdzić przed konfiguracją telefonu: na komputerze uruchom `ANTHROPIC_API_KEY=sk-ant-... ./test/test_agenta.sh`, a z `MODEL=claude-haiku-5-5` przetestujesz tańszy model.

## Prywatność i bezpieczeństwo

- Treść każdej wiadomości jest wysyłana do API Anthropic. Kody jednorazowe możesz odfiltrować w kroku 3.1. Podobnie możesz pominąć wybranych nadawców, dodając warunek „Jeżeli nadawca jest …, zatrzymaj”.
- Klucz API jest zapisany w skrócie, więc **nie udostępniaj skrótu „Agent – analiza” innym osobom**. Jeśli klucz wycieknie, usuń go w konsoli Anthropic i wygeneruj nowy.
- Agent niczego nie wysyła ani nie usuwa. Tylko powiadamia, dodaje wydarzenia i przypomnienia oraz pisze dziennik.

## Ograniczenia iOS

- Powiadomienie przychodzi od aplikacji **Skróty**, a nie od Wiadomości czy Maila.
- iOS czasem uruchamia automatyzacje z opóźnieniem, zwłaszcza w trybie niskiego zużycia energii.
- Maile z Gmaila trafiają do agenta dopiero, gdy Mail je pobierze (co 15 min).
- Wiadomości z WhatsAppa, Messengera i innych komunikatorów nie są obsługiwane, bo iOS nie udostępnia ich Skrótom.

## Pliki

| plik | co to jest |
|---|---|
| `prompt_systemowy.txt` | instrukcje dla Claude, wklejane do skrótu w kroku 2A |
| `zasady_przyklad.txt` | przykładowe zasady na start |
| `test/przyklady.txt` | przykładowe wiadomości do testów |
| `test/test_agenta.sh` | test promptu z komputera; wysyła to samo zapytanie co skrót |
