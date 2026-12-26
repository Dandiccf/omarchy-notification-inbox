# Notification Inbox für Omarchy

**Plan v2 · 26. Dezember 2026**

## Ziel und Freigabe

Notification Inbox ist ein natives Shell-Plugin, mit dem sich verpasste Desktop-Meldungen wiederfinden und abarbeiten lassen. Die Glocke öffnet eine kompakte Inbox mit aktiven Meldungen, Verlauf, Suche und einem sichtbaren Schalter für „Nicht stören“. Eine Meldung bleibt ungelesen, bis sie gezielt geöffnet oder als gelesen markiert wird.

**Primäres Testziel ist die jeweils neueste stabile Omarchy-Version der 4.6-Reihe.** Aktuell ist das Upstream-Release `v4.6.3`. Lokal installiert ist das Paket `4.6.3-1`. Das geplante Minimum bleibt `4.6.0` und wird erst nach Laufzeittests angegeben. Erscheint vor der Freigabe ein neuer 4.6-Patch, wird der Veröffentlichungskandidat auch auf diesem Stand getestet. [Omarchy v4.6.3](https://github.com/omacom/omarchy/releases/tag/v4.6.3)

Geplante Plugin-ID ist `io.github.dandiccf.notification-inbox`. [Interaktives Mockup](https://dandiccf.github.io/omarchy-notification-inbox/)

## Was das heutige Plugin bereits löst

Die lokal installierte Version von `jankeesvw.notification-center` ist **2.1.1** auf Commit `717221b`. Sie bringt eine Glocke, Suche, Tastaturnavigation, Stapel aufeinanderfolgender Meldungen derselben App und eine IPC-Anbindung für „Nicht stören“ mit. Das Panel öffnet am rechten Bildschirmrand. Der Store übernimmt geschlossene Meldungen aus Omarchys Verlauf. Ein optionaler Helfer belauscht den Sitzungsbus für Vorschaubilder. Beim Öffnen der Inbox wandert die gemeinsame Zeitmarke für ungelesene Meldungen weiter. Das globale Leeren verwendet ebenfalls eine Zeitmarke. [Quellstand des bisherigen Plugins](https://github.com/jankeesvw/omarchy-notification-center/tree/717221b2d122857ac9bd76b5e9471f27240a3851)

| Verhalten | Entwurf für Notification Inbox |
| --- | --- |
| Glocke, Suche und kompakte Stapel | Die Glocke bleibt der Einstieg. Gruppen öffnen per Klick oder Enter und zeigen Vorschau, Größe und ungelesene Meldungen. |
| Verlauf erst nach dem Schließen des Toasts | Die Inbox zeigt persistierbare aktive Meldungen und den nativen Verlauf in einer Zeitleiste oder in eigenen Abschnitten. Eine Meldung kann zwischen ihnen wechseln und behält ihren Lesestatus. |
| Globale Zeitmarken für gesehen und geleert | Lesestatus und Ausblenden gelten pro Meldungsschlüssel. Sammelaktionen verwenden die zum Klickzeitpunkt erfasste Trefferliste. |
| Eigene Kopien von Bildern und App-bezogene Verknüpfungen | Das optionale Archiv speichert begrenzte Textdaten aus Omarchys Verlauf. Detailansicht und sicher zuordenbare App-Fenster sind eigenständige Aktionen. |
| Panel am rechten Bildschirmrand | Das native Omarchy-Panel hängt an der Glocke und berücksichtigt die Leistenposition und den Bildschirm. |

## Inspiration für die Bedienung

- **macOS Notification Center.** Eingeklappte Gruppen geben über die oberste Meldung einen schnellen Überblick und lassen sich gezielt aufklappen. Für die Inbox übernehmen wir die kompakte App-Vorschau mit sichtbarer Anzahl. [Apple Support](https://support.apple.com/guide/mac-help/get-notifications-mchl2fb1258f/mac)
- **Windows 11.** „Nicht stören“ ist direkt in der Benachrichtigungszentrale erreichbar. Für Omarchy sitzt der Schalter im Kopf des Panels und zeigt den bestätigten Systemzustand. [Microsoft Support](https://support.microsoft.com/en-us/windows/experience/notifications-and-do-not-disturb-in-windows)
- **Android auf Pixel.** Laufende Meldungen und ein ausdrücklich aktivierbarer Verlauf erfüllen unterschiedliche Aufgaben. Die Inbox macht diese Trennung in einer Ansicht sichtbar und bietet das eigene Langzeitarchiv als Opt-in an. [Google Pixel-Hilfe](https://support.google.com/pixelphone/answer/16785488?hl=en)
- **GNOME.** Die Meldungsliste bleibt bei eingeschaltetem „Nicht stören“ erreichbar. Die Inbox zeigt weiterhin die von Omarchy bereitgestellten Meldungen und überlässt Omarchy die Zustellung der Toasts. [GNOME-Hilfe](https://help.gnome.org/gnome-help/shell-notifications.html.en)

## Omarchy-Design als Freigabekriterium

- **Leiste und Panel.** Native QML-Komponenten aus `qs.Ui` verwenden. `BarWidget` und `WidgetButton` tragen die Glocke und ihre Bedienzustände. `KeyboardPanel` liefert Verankerung, Fokus und Schließen per Außenklick. Das Panel soll sich wie der eingebaute Uhr-Kalender anfühlen. [Omarchy-Shell-Referenz](https://github.com/omacom/omarchy/blob/v4.6.3/docs/omarchy-shell.md), [eingebauter Uhr-Kalender](https://github.com/omacom/omarchy/tree/v4.6.3/shell/plugins/panels/clock)
- **Theme und Typografie.** `root.barForeground` und qualifizierte `Commons.Color`-Tokens verwenden. Abstände, Schriftgrößen, Radien und Motion kommen aus Omarchys `Style`. Die Glocke muss auf transparenten und deckenden Leisten lesbar sein. Das Panel erhält eine deckende Theme-Fläche. [Marketplace-Entwicklungsrichtlinien](https://plugins.omarchy.org/publish.html)
- **Größe und Bewegung.** Panel an der Glocke ausrichten und mit den Größenhelfern von `KeyboardPanel` auf der sichtbaren Displayfläche halten. Auf schmalen Displays werden Bedienelemente umgebrochen und der Listenbereich scrollt. Öffnen und Schließen folgen dem Shell-Verhalten einschließlich ausgeschalteter Animationen. Helle und dunkle Themes, horizontale und vertikale Leisten, Skalierung und mehrere Monitore gehören zur Abnahme.
- **Sprache und Lesbarkeit.** Deutsch und Englisch ab der ersten Version über `Commons.Translations` und Omarchys Formate für Zeit, Datum, Zahlen und Mehrzahl. Sprachwechsel wirken im geöffneten Panel. Meldungstexte bleiben im Original. Interne UI-Texte und der Platzhalter für verborgene Codes werden übersetzt. Fokus, Ungelesen-Status, Dringlichkeit und DND-Zustand sind durch Text, Symbole oder Umrandung auch ohne Farbunterscheidung erkennbar.

## Bedienung in Version 1

1. **Öffnen und orientieren.** Linksklick auf die Glocke öffnet oder schließt das Panel. Eine gefüllte Glocke zeigt ungelesene, sichtbare Einträge an. Sind alle gelesen, bleibt die Kontur. „Nicht stören“ hat eine eigene Glockenform, auch bei leerer Inbox. Oben stehen Suche, die Filter „Alle“, „Ungelesen“ und „Aktiv“ sowie der DND-Schalter. Ein optionales Tastenkürzel wird nur auf Wunsch eingerichtet.
2. **Gruppen und Vorschau.** Die Standardansicht „Zeit“ mischt aktive und geschlossene Meldungen nach Empfangszeit, die neueste zuerst. Mindestens drei aufeinanderfolgende sichtbare Nachrichten innerhalb von 30 Minuten derselben App und Quelle am selben lokalen Kalendertag bilden einen Stapel. „Apps“ bündelt ab zwei Meldungen derselben Quelle pro Tag auch über andere Absender hinweg, getrennt nach „Aktiv“ und „Verlauf“. Kritische Meldungen stehen einzeln. Im Zahnrad-Menü lässt sich die volle verfügbare Bildschirmhöhe dauerhaft ein- und ausschalten.
3. **Suche.** Absender, Titel und Text werden ohne Beachtung der Groß- und Kleinschreibung durchsucht. Treffer erscheinen einzeln nach Empfangszeit. Beim Öffnen ist „Ungelesen“ vorausgewählt. „Alle“ zeigt auch gelesene Meldungen. Geöffnete Details bleiben bis zum Zuklappen lesbar. Die Suche startet mit „Alle“. Nach dem Schließen gilt wieder der vorherige Filter. `Strg+F` fokussiert die Suche.
4. **Lesestatus.** Das Öffnen des Panels oder einer Gruppe lässt den Lesestatus bestehen. Das Öffnen einer einzelnen Meldung und „Als gelesen markieren“ ändern ihn gezielt. Der Status gehört zum nativen Meldungsschlüssel und bleibt beim Wechsel in den Verlauf und nach einem Shell-Neustart erhalten, solange der Eintrag vorgehalten wird.
5. **Sammelaktionen.** Aktionen gelten für eine Meldung, eine Gruppe oder alle Treffer des aktuellen Filters einschließlich der Treffer außerhalb des gerade sichtbaren Scrollbereichs. Aktion und Anzahl stehen am jeweiligen Bedienelement. „Aus Ansicht ausblenden“ bietet einen kurzen, per Tastatur erreichbaren Rückgängig-Schritt. Wird ein aktiver Eintrag ausgeblendet und danach geschlossen, bleibt er auch im Verlauf ausgeblendet. Neu eintreffende Meldungen gehören erst zur nächsten Sammelaktion.
6. **Tastatur und App-Fokus.** Klick oder Enter fokussiert das passende offene Fenster. Stapel, Bildschirmfotos und Meldungen ohne Ziel öffnen die Details. Der Pfeil an der Meldung und die Tasten Rechts und Links zeigen oder schließen Details ohne App-Wechsel. Tab erreicht Aktionen, Escape verlässt zuerst die Suche oder die Einstellungen und schließt anschließend das Panel.

## Schnittstellen und Daten

| Baustein | Vereinbarung |
| --- | --- |
| Plugin | Ein Bar-Widget und ein gemeinsam genutzter Dienst pro Omarchy-Shell. Alle Monitore teilen Meldungen, Archiv, Lesestatus und Einstellungen. Widget und Dienst tolerieren verzögertes Laden und verwenden den vorgesehenen Plugin-Facade-Zugriff. |
| Native Quellen | Omarchy bleibt zuständig für Toasts und den nativen Verlauf. Der Adapter liest `live.json` und `history.json` unter `~/.local/state/omarchy/notifications/`. Quelltext und Dateiformat wurden für `v4.6.0`, `v4.6.3` und das lokale Paket verglichen. Für die Freigabe folgen Laufzeittests. „Aktiv“ zeigt die von Omarchy in `live.json` erfassten Einträge. Bei DND kann Omarchy Meldungen direkt in den Verlauf schreiben. |
| Abgleich | Ordnerereignisse erfassen, um atomar ersetzte Dateien wiederzufinden. Bei fehlenden Ereignissen greift ein begrenzter Abgleich. Fehlende Dateien am Start gelten vorläufig als unbekannt, ein gültiges leeres Array als leer. Bei ungültigen oder unvollständigen Reads bleibt der letzte gültige Stand bis zum nächsten erfolgreichen Abgleich sichtbar. Ein Schlüssel erscheint höchstens einmal. Ein bestätigter Verlaufseintrag schließt die aktive Darstellung für denselben Schlüssel ab. |
| Identität und Sortierung | Der native Schlüssel identifiziert die Meldung. Die native Empfangszeit `ts` bestimmt die Reihenfolge, der Schlüssel löst Gleichstände auf. Der Zeitpunkt `closed_ts` dokumentiert den Übergang und verschiebt alte Meldungen beim Schließen nicht künstlich nach oben. |
| DND | Der gemeinsame Dienst fragt `notifications.isDnd` beim Start, beim Öffnen, nach Änderungen und in einem begrenzten Abgleich ab. `notifications.setDnd` setzt den gewünschten Zustand. Die Anzeige übernimmt bestätigte Antworten und erholt sich von Startreihenfolge, IPC-Fehlern und Shell-Neustart. Bei unbekanntem Zustand zeigt der Schalter einen neutralen Zustand. |
| Aktionen und Text | Die Inbox zeigt Meldungsdaten als Klartext und nutzt lokale Theme-Symbole mit generischem Ersatzsymbol. URLs, Bild-/Dateipfade, rohe Meldungstexte und vom Sender gelieferte Aktionsbefehle werden weder gerendert noch als Aktion übernommen. Aktive Toast-Aktionen werden erst geprüft, wenn Omarchy eine dokumentierte Einzelzuordnung anbietet. |

[Omarchy-Store v4.6.0](https://github.com/omacom/omarchy/blob/v4.6.0/shell/plugins/notifications/Store.js), [Omarchy-Store v4.6.3](https://github.com/omacom/omarchy/blob/v4.6.3/shell/plugins/notifications/Store.js), [Benachrichtigungsdienst v4.6.3](https://github.com/omacom/omarchy/blob/v4.6.3/shell/plugins/notifications/Service.qml)

## Archiv und Privatsphäre

- Die Inbox funktioniert zunächst mit Omarchys nativem Verlauf. Das **eigene Textarchiv ist standardmäßig aus**. Beim Aktivieren werden ab diesem Zeitpunkt neu abgeschlossene native Verlaufseinträge übernommen. Die Standardgrenzen sind **sieben Tage ab Empfang und höchstens 500 Einträge**. Es gilt die zuerst erreichte Grenze. Aufbewahrung greift beim Start, beim Lesen, bei Einstellungsänderungen und während längerer Leerlaufzeiten.
- Bei omasnap zeigt die Detailansicht die lokal gespeicherte PNG-Datei an. „Bild kopieren“ und Strg+C kopieren das Original. Dateipfade bleiben auf den nativen Verlauf beschränkt. Die Inbox führt keine mitgelieferten Befehle aus.
- Gespeichert werden ausschließlich dafür vorgesehene Felder aus gültigen nativen Verlaufseinträgen. Der Dienst beobachtet den D-Bus-Verkehr nicht und kopiert weder Bilder noch Anhänge. Flüchtige Meldungen bleiben draußen. Von Omarchy ausgeblendete Codes bleiben ausgeblendet. Für deren Darstellung wird der native Platzhalter erkannt und übersetzt.
- Der eigene Zustand folgt `XDG_STATE_HOME` mit Rückfall auf `~/.local/state`. Archiv und begrenzte Statusdaten haben ein versioniertes Schema, ein privates Verzeichnis und atomare Schreibvorgänge. Ein defekter Datensatz wird einzeln verworfen. Eingaben und Speichergröße sind begrenzt. Es gibt keinen Netzwerkzugriff.
- „Archiv löschen“ entfernt nach Bestätigung die eigenen Textkopien und setzt den Zeitpunkt für künftige Übernahmen neu. Derselbe native Altbestand wird nicht erneut ins Archiv kopiert. „Archiv deaktivieren und Kopien löschen“ schaltet die Übernahme ab und entfernt die eigenen Kopien nach Bestätigung. Der native Omarchy-Verlauf bleibt danach als Quelle verfügbar. Das Ausblenden aus der Inbox ändert lediglich die Ansicht.
- Die Inbox schreibt nicht in Omarchys Benachrichtigungsverlauf oder in fremde Plugin-Einstellungen. Alte Archive, Bilder und Einstellungen werden beim lokalen Wechsel nicht importiert. Vorschau und Marketplace-Bilder werden aus synthetischen Testmeldungen erstellt.

## Umsetzung, Wechsel und Marketplace

| Phase | Ergebnis und Abnahme |
| --- | --- |
| 1 · Adapter und Dienst | Reproduzierbare Testdaten für Ankunft, Ersatz, direktes Archivieren bei DND, verspätetes Schließen, getrennte Dateiersetzungen, fehlende Dateien und Neustart. Validierte Eingaben, deduplizierte Schlüssel und bestätigter DND-Zustand. |
| 2 · Oberfläche und Status | Native Glocke und Panel, Gruppen, Suche, Filter, Tastatur, Einzel- und Sammelaktionen, stabiler Fokus und Rückgängig. Deklarative Themen- und Sprachbindung. |
| 3 · Privates Archiv | Opt-in, Grenzen, privater Speicher, Löschverhalten und Behandlung fehlerhafter Einträge. Dateipfade unter abweichendem `XDG_STATE_HOME` und Verhalten bei ausgeschaltetem Archiv prüfen. |
| 4 · Lokaler Wechsel | Auf dem aktuell installierten 4.6-Paket das Widget am bisherigen Platz testen. Leistenkonfiguration sichern, neue Glocke an derselben Stelle einsetzen und das alte Plugin deaktivieren. Dessen Verzeichnis und Archiv für eine Rückkehr behalten. Vorhandene Tastenkürzel nur mit Zustimmung umstellen. |
| 5 · Freigabe | Veröffentlichungskandidat auf der Mindestversion, dem lokal eingesetzten Paket und der neuesten stabilen 4.6-Version installieren. Für eine Zusage zur gesamten 4.6-Reihe auch die verfügbaren Zwischenversionen prüfen. Je Teststand Paketversion, Plugin-Commit und Ergebnis festhalten. Erst nach bestandener Matrix die Kompatibilität angeben. |
| 6 · Marketplace | Im öffentlichen Repository `manifest.json`, `README.md`, `LICENSE` und ein echtes `preview.png` aus der laufenden Shell in der Wurzel ablegen. Installations-, Update-, Deaktivierungs- und Entfernungsschritte sowie Abhängigkeiten dokumentieren. Hersteller- und Asset-Angaben bestätigen, Marketplace-Validierung und Security Baseline für den eingereichten Commit abwarten. Die Listung folgt nach Freigabe durch den Marketplace. |

[Omarchy-Plugin-Workflow](https://omarchy.org/manual/shell-plugins/), [Marketplace-Veröffentlichung](https://plugins.omarchy.org/publish.html), [Einreichung und Bestätigung](https://github.com/omacom/omarchy-plugin-marketplace/blob/main/SUBMISSION.md)

### Abnahmeszenarien

- **Installation und Aktualisierung.** Manifest validiert, QML-Prüfung mit der Ziel-Shell und Start ohne Pluginfehler. Frischinstallation, Deaktivierung und Reaktivierung, Upgrade, Shell-Neustart und lokaler Rückwechsel prüfen. Die erste synthetische Meldung erscheint ohne Neustart. Unter normalem Betrieb erscheint sie nach der nativen Dateischreibung innerhalb von zwei Sekunden. Der Rückfallabgleich holt ein verpasstes Ereignis nach.
- **Darstellung.** Helles und dunkles Theme, transparente und deckende Leiste, alle vier Leistenseiten und unterschiedliche Skalierung. Bei zwei Monitoren öffnet das Panel am ausgewählten Bildschirm, passt in dessen Fläche und nutzt den gemeinsamen Zustand. Außenklick und ausgeschaltete Animationen funktionieren. Mit langen deutschen Texten bleiben die primären Aktionen erreichbar.
- **Meldungswechsel.** Beim verspäteten Schließen einer alten Meldung bleibt deren ursprüngliche Sortierung erhalten. Öffnen markiert einzelne Einträge, der Rest behält seinen Status. Ausblenden und Rückgängig verwenden den ursprünglichen Umfang. Eine aktiv ausgeblendete Meldung bleibt nach dem Schließen im Verlauf ausgeblendet.
- **DND und Fehlerfälle.** Erststart ohne `quiet.json`, Wechsel über die Inbox und über Omarchy, abgebrochene IPC-Aufrufe und Shell-Neustart testen. Das Glockensymbol findet von selbst zum bestätigten Zustand zurück. Bei fehlenden oder ungültigen Quelldaten wird ein Fehlerzustand verständlich angezeigt.
- **Privatsphäre und Aufbewahrung.** Sieben-Tage- und 500-Einträge-Grenze greifen auch ohne neue Meldungen. Testmeldungen mit flüchtigen Bildern, Codes und Markup führen zu keiner Kopie flüchtiger Daten, keiner Wiederherstellung verdeckter Inhalte und keiner externen Anfrage. Löschen und Ausschalten entfernen genau die angekündigten eigenen Daten. Das Archiv kehrt nicht durch Neuabgleich zurück.

## Nach Version 1

Anheften innerhalb der gewählten Aufbewahrung, „Später ansehen“ ohne zusätzlichen Toast, App-Filter und Prioritäten nur für die Inbox sowie eine zweispaltige Ansicht für breite Displays. Optionaler Blur setzt eine auf die Panelfläche begrenzte und auf Hyprland geprüfte Umsetzung voraus.
