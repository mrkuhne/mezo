# 06 — Saját képek és költség (ATLAS Rosé, második, bátor kör)

A tulajdonos jóváhagyott kerete: **legfeljebb 0,50 USD**. Elköltve: **kb. 0,12 USD** (6 kép).

| Kép | Hol látszik | Mit ábrázol | Méret | Becsült ár |
|---|---|---|---|---|
| `rz-ma` | Ma — Atlas reggeli üzenete | nyugodt tenger napfelkeltekor, ködös kék hegyek | 1024×768 | ~0,020 USD |
| `rz-etel` | Étel | olajfás rét aranyórában, rózsa-barack ég | 1024×768 | ~0,020 USD |
| `rz-naplo` | Napló — a nap négy bejelentkezése | üres tengerpart reggeli ködben, gyöngyház fény | 1024×768 | ~0,020 USD |
| `rz-edzes` | Edzés — a mai edzés kártyája | egymás mögötti hegygerincek hajnalban, barackszínű pára | 1024×768 | ~0,020 USD |
| `rz-test` | Test | dűnék hajnalban, rózsaarany fény, halvány kékeszöld ég | 1024×768 | ~0,020 USD |
| `rz-alvas` | Test — Alvás kártya | tó késő alkonyatkor, levendula és rózsa ég, első csillagok | 1024×768 | ~0,020 USD |

- **Eszköz:** fal.ai, „flux/dev" modell, egy körben, újragenerálás nélkül. Kulcs a gépen, sehol nem került
  kódba vagy dokumentumba.
- **A leírásokban** csak tájkép és hangulat szerepel. Nincs bennük ember, név, egészségadat vagy terméknév.
- **Tárolás:** `ios/BoopKit/Sources/BoopDesign/Resources/Photos.xcassets/rz-*.imageset` (JPEG, 21–84 KB).
- **Felhasználás:** csak hangulat. Nem hordoz adatot, és nem helyettesít mérést (izomtérképet, orvosi adatot nem
  ábrázol).
- **Sötét módban** a kép meleg, sötét fátyol alatt marad, így nem világít ki az esti felületből.
