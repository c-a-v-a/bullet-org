# BulletOrg
Aplikacja multiplatformowa do synchronizacji zadań, zbudowana na podstawie formatu (Org Mode)[https://orgmode.org/].
Aplikacja pozwala na szybkie trackowanie notatek oraz zadań, synchronizacje ich z naszym własnym serwerem oraz synchronizacje zadań z zadaną datą z google callendar.
Format plików jest jednym z głównych założeń, ponieważ dużo osób (zwłasza korzystających z programów GNU, w szczególności emacsa), wykorzystuje już ten format do organizacji zadań,
problemami jednak dla takich użytkowników są problematyczne (lub płatne) aplikacje na platformy mobilne oraz brak synchronizacji.

## Pakiety
### BulletOrg
Aplikacja multiplarformowa w flutterze, działająca na Android i Linux.

#### Architektura
Wszystkie dane są przechowywane w Store. Store jest modyfikowany przez transakcje ze store lub serwisy. Kontrolery wycągają odpowiedne dane ze store, wykonują pewne operacje i przesyłają je do stron, które de danę prezentują.
Mamy tutaj więc architekturę podobną do MVC, jednak zamiast modeli mamy ujednolicony wspólny store do przechowywania naszych danych.
##### Controllers
Zawiera kontrolery do odpowiednich stron. Kontrolery są odpowiedzialne za integracje UI z danymi, poprzez zapewnienie odpowiednich funkcji. Każda strona posiadająca stan (Stateful Widget) ma swój własny kontroler, mimo tego że każda z naszych stron operuje na jednym typie danych (EntryArchive).
##### Services
Zawiera dodatkowe serwisy, których działanie wychodzi poza ramy kontrolera.
* AgendaService - Zapewnia specjalne query, do wybierania odpowiednich danych do widoków.
* CalendarSyncService - Zapewnia synchronizację zadań z GoogleCallendar.
* DailyEntryBuilderService - Serwis do jednolitej budowy nowych wpisów.
* GoogleAuthService - Zapewnia autoryzacje z google, zarówno dla androida jaki i linuxa. Jest wymagany przy integracji z kalendarzem.
* MonthFileService - Czyta dane dla danego miesiąca wykorzystując OrgParser.
* ServerSyncService - Zapewnia funkcjonalność do synchronizacji danych z BulletSyncServer.
* SettingsService - Ustawia i zapamiętuje ustawienia użytkownika - w obecnej wersji jedynie adres serwera.
##### Stores
Głowne repozytorium w którym trzymane są dane, to na nim pracują kontrolery. Ten store jest odpowiedzialny także za atomiczność transakcji, aby nie pozwolić żeby dwie zmiany nadpisały się nawzajem.
##### UI
* Dialogs - zawiera okienka do tworzenia nowych wpisów oraz do edycji istniejących wpisów.
* Screens - Ekrany aplikacji
* Widgets - Widżety aplikacji, używane na wielu stronach. W naszym przypadku jest to DailyEntriesCard - który reprezentuje pojedyńczy wpis.
###### Screens
Agenda - Pokazuje agende na dzisiaj, cały tydzień i cały miesiąc.
DailyEntries - Pokazuje wszystkie wpisy na dany dzień.
DaySelector - Pokazuje wszystkie możliwe dni do wyboru dla danego miesiąca.
MonthSelector - Pokazuje wszystkie możliwe miesiące do wyboru dla danego roku.
Settings - Strona z ustawieniami
YearSelector - Pokazuje wszystkie możliwe lata do wyboru.


### BulletSyncServer
Serwer do synchronizacji naszych danych oparty na websocketach.
#### Architektura
* ArchiveStorage - Odpowiada za zapis danych do plików.
* SyncEngine - Odpowiada za scalanie dwóch drzew danych (tego z serwera i tego z aplikacji)
* SyncProtocol - Definiuje nasz "protokół" na websocket - format danych, jak je serializować/deserializować
* SyncServer - Definiuje server websocket, który wykorzystuje wyżej wymienione moduły.


### OrgParser
Biblioteka do serializacji i deserializacji plików Org Mode. Wykorzystywana w poprzednich pakietach, aby ustandaryzować sposób w jaki zapisywane są pliki.
#### Architektura
* DailyEntry - Typ danych dla pojedyńczego wpisu.
* Day - Typ danych dla pojedyńczego dnia; każdy dzień zawiera listę wpisów.
* Parser - Przetwarza miesięczny plik Org Mode na typ List<Day>.
