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

## V2 – gezielte redaktionelle Revision (2026-12-24)
Referenz-Commit: 6f28193fbb6f0495880bc771bcc0426d22203e23. Zusätzlich 480 Schlüssel direkt bearbeitet, davon 479 tatsächlich geändert. Schwerpunkt: Einstiegsdialoge, Bedienung, Benachrichtigungen, Konto, Käufe und Erstattung, Freundereisen, Figurenstimmen, fehlende Sätze und fehlerhafte Übersetzungen (z. B. Quack→Quak, Mint als Name, Pop→Platzen lassen). Alle 3.764 Schlüssel stimmen mit EN/KO überein. Platzhalter-/Icon-Multiset und kanonische Figuren-Namen geprüft; keine neu eingeführten verbotenen UI-Emoji und keine sichtbaren Markerreste.

Siehe GLOSSARY-de.md für Terminologie, du-Stimme und konkrete Lektoratsfragen. Die bestehenden Store-/Screenshot-/Event-Entwürfe wurden übernommen und bleiben unveröffentlicht. Der gesamte Text wurde nicht von Muttersprachlern lektoriert. Test auf echter Vorschau/kleinen Displays sowie technische Integration und rechtliche Prüfung fehlen weiterhin.

Weitere V2-Korrekturen: Stufe-2-Wahrscheinlichkeit, Begrüßung am 3. Tag sowie Patch 1.0.11. Insgesamt 482 gegenüber V1 geänderte Spieltexte; numerische Unterschiede sowie Token und Zeilenumbrüche erneut geprüft. `promo-season-text-de.json` ergänzt die Textentwürfe für saisonale Store-Grafiken und den Video-Endtitel; Bilder wurden nicht erstellt.
