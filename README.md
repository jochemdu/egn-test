# egn-test

Testversies van **Stremio Native**, een app voor LG-tv's (webOS) die werkt met Stremio-add-ons.

> **Onofficieel.** Deze app is niet gemaakt, goedgekeurd of ondersteund door Stremio of LG. Er zitten geen films, series of streams in: je gebruikt je eigen account en je eigen add-ons. *(Unofficial test builds, not affiliated with Stremio or LG.)*

## Installeren via Homebrew Channel

Je hebt [Homebrew Channel](https://github.com/webosbrew/webos-homebrew-channel) op de tv nodig.

1. Open Homebrew Channel en kies het tandwiel (instellingen).
2. Kies **Add repository** en vul dit adres in:

   ```
   https://jochemdu.github.io/egn-test/apps.json
   ```

3. Ga terug naar de lijst, kies **Stremio Native** en dan **Install**.

Een nieuwe versie verschijnt daar vanzelf als **Update**.

## Nieuw

- **Torrents:** de streamlijst toont wie een torrent nu aanbiedt, en zet dode torrents achteraan. De app gebruikt de trackers van al je add-ons.
- **Add-ons aan en uit:** zet een add-on tijdelijk uit zonder hem te verwijderen (Add-ons, RECHTS op de afstandsbediening).

### Instellingen > Testen

- **Christelijke films en series:** een lijst die zichzelf bijwerkt. Er zitten geen streams in; je andere add-ons zoeken de titels op.
- **Taal van titels:** toont wat add-ons aanbieden in het Nederlands of Engels, via [TMDB](https://www.themoviedb.org). Je hebt er een eigen gratis TMDB-sleutel voor nodig; de app vraagt erom.
- **Probleem melden:** een QR-code naar een ingevulde melding op je telefoon.

## Waar werkt het op?

| webOS | Stand |
|---|---|
| 6 (2021) | Versie 0.1.18 is getest op een LG OLED G1; bijwerken via Homebrew Channel werkt daar ook |
| 26 (versie 11.2) | Zou moeten werken, nog niet op een tv getest |
| Andere versies | Niet getest |

## Testen of installeren vanaf je telefoon (geroote tv)

Voor een geroote tv waarop SSH aanstaat in Homebrew Channel. Je telefoon moet op dezelfde wifi zitten. Doe in [Termux](https://termux.dev) eenmalig `pkg install openssh curl`, en daarna (met het adres van de tv):

```
curl -fsSL https://jochemdu.github.io/egn-test/tv-test.sh | bash -s -- 192.168.1.50
```

Het script controleert de tv en de app, start de app en stelt een paar vragen over wat je ziet en hoort. Het verslag blijft op je telefoon; webadressen, e-mailadressen en netwerkadressen worden eruit gehaald, maar filmtitels kunnen erin staan.

- Zet `check` achter het adres om alleen te kijken, zonder de app te starten.
- Zet `install` achter het adres om de nieuwste versie te installeren als dat via Homebrew Channel niet lukt.

## Iets werkt niet?

Het makkelijkst gaat het in de app: **Instellingen > Testen > Probleem melden**. Scan de QR-code met je telefoon, schrijf op wat er misging en verstuur de melding op GitHub. Het logboek van de app staat er dan al bij.

Lukt dat niet, maak dan zelf een melding bij [Issues](https://github.com/jochemdu/egn-test/issues) met het tv-model, de webOS-versie, de versie van de app en wat je deed. Heb je het testscript gedraaid, zet dan het verslag erbij.

**Let op:** meldingen zijn openbaar. Zet er geen add-on-adressen, wachtwoorden of e-mailadressen in. In het adres van een add-on zit vaak een persoonlijke sleutel.

## Licenties

De app bevat software van anderen. De licenties staan in [THIRD-PARTY-LICENSES.txt](THIRD-PARTY-LICENSES.txt), en voor de lettertypen in [OFL-Inter.txt](OFL-Inter.txt) en [OFL-PlusJakartaSans.txt](OFL-PlusJakartaSans.txt).

FFmpeg zit er als los programma in (`bin/ffmpeg`), onder LGPL 2.1 of later, zonder GPL-onderdelen. Het is gebouwd uit de ongewijzigde broncode van [ffmpeg-7.1.1.tar.xz](https://ffmpeg.org/releases/ffmpeg-7.1.1.tar.xz) (SHA-256 `733984395e0dbbe5c046abda2dc49a5544e7e0e1e2366bba849222ae9e3a03b1`); `ffmpeg -version` toont de gebruikte instellingen.

Stremio is een merk van zijn eigenaar, LG en webOS zijn merken van LG Electronics.
