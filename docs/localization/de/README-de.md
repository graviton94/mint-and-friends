# Deutsch (de-DE) – Sprachmodul, Prüfentwurf

Basis: aktueller EN- und KO-Schlüsselbestand der Branch `ccr-dfef2a86-bm7r83`, Stand f1baf78e09d503ae4803bedc736eccd0d306f194 (2026-12-24). Noch nicht in der App oder im Store aktiviert.

## Dateien
- `de.json`: vollständige deutsche Spieltexte; bestehende IDs und Platzhalter unverändert, Namen der Tierfreunde wie im englischen Original. Lokale Übersetzung durch Argos en→de 1.3/CTranslate2 mit manuell überarbeiteten Kernoberflächen, Fachbegriffen und dem aktuellen Patchtext.
- `store-de-DE.json`: Eintragsobjekt nach `docs/store/store.json` sowie deutsche Texte für Einmalkäufe und Gartenpass-Abonnement; Entwurf.
- `LISTING-de-DE.md`: lesbarer Google-Play-Eintrag.
- `qa-de.json`: maschinenlesbares Prüfprotokoll einschließlich unveränderter englischer Verdachtsfälle und Fallbacks.

## Terminologie
Merge → zusammenfügen; request → Wunsch; coins → Münzen; diamonds → Diamanten; stars → Sterne; energy → Energie; Golden Seeds → Goldene Samen; Garden Pass → Gartenpass; garden renewal → Gartenerneuerung; Graduation Garden → Erinnerungsgarten. Die Gärten und Monatsveranstaltungen haben einheitliche deutsche Namen. Charaktere behalten ihre kanonischen Namen (Mint, Sage, Basil, Lavender, Nutmeg, Matcha, Cinnamon, Pepper, Rosemary, Vanilla, Chamomile, Thyme, Lemon Balm, Ginger, Hibiscus, Rooibos).

## Noch offen vor produktiver Aktivierung
- Deutschsprachige Muttersprachlerprüfung aller Dialoge, Witze, Orts-/Objektnamen, Flexion/Kasus und langen zusammengesetzten Wörter; die maschinelle Übersetzung ist kein vollständiges menschliches Lektorat.
- In-App-Testlauf: Umlaute, ß, Schriftdateien, Zeilenumbrüche, dynamische Namen/Ortsnamen mit Artikeln, Textbreiten, alle langen Dialoge und Platzhalter.
- Rechtliche und kommerzielle Texte (Datenschutz, Einwilligung, Kauf/Erstattung/Abonnement) vor Freigabe durch sprachlich qualifizierte Personen prüfen. Produktpreise und Bedingungen gegen aktuelle Konfiguration abgleichen.
- `de` in bestehende Sprachregistrierung und Sprachwahl aufnehmen, Test und Preview bauen, deutsche Screenshots/Feature-Grafik erstellen. Keine Änderungen an Spielcode, Remote Config, Veröffentlichung, Store oder realen Spielständen in diesem Paket.

`promo-store-text-de.json` entspricht dem Schlüsselschema der Screenshot-Textdatei `tool/promo/store/text/en.json`; `promo-event-de.json` enthält Januar- und Februar-Texte für die entsprechenden Eventkonfigurationen. Deutsche Spielansichten und Grafiken sind noch nicht erstellt.
