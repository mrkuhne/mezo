# Boop chat 1b — photo sending: plan

> Executed inline (superpowers:executing-plans). Spec: `docs/superpowers/specs/2026-12-09-boop-chat-kepkuldes-design.md`.
> Issue `mezo-r36n9.313`, branch `feat/boop-chat-kep` (from main; the spike's views are carried over).

**Goal:** he can send up to four photos with a question; Boop answers from them, the photos stay in the conversation
and Boop remembers what was on them.

## Steps (each a commit; merged together)

1. **Contract** — `api/openapi.yml`: upload + get photo operations, `SendMessageRequest.photoIds` (maxItems 4),
   `MessageResponse.photoIds`; regenerate; sync `ios/BoopKit/Sources/BoopAPI/openapi.yaml`.
2. **Schema** — Liquibase `1.1.0/…_ai_message_photos.yml`: `ai_message.photo_ids jsonb null`, `photo_note text null`
   (rollback: drop both). Entity fields.
3. **Server photos** — `ChatPhotoService` (upload: owner + conversation check, size/type check, `ImageStore.put`;
   read: owner-scoped bytes + ETag), controller methods. IT: upload → get; foreign photo 404; 5th photo 400; delete
   conversation removes photos.
4. **Turn with photos** — `ConversationTurnService`/`ChatService`/`ChatStreamService` load bytes for `photoIds`
   (ownership-checked) and pass them to `CompanionLlm` (`request(..., images)`); the user row stores `photo_ids`;
   history line `[Kép: note]`. Fake LLM echoes „képet látok” when images arrive. IT: sync + stream answer with a
   photo; the stored row has ids; a later turn's history carries the note, not bytes.
5. **Photo note** — `PhotoNoteWriter.writeLater` after commit (pool + 15 s watchdog, like `FollowUpSuggester`), cheap
   vision call, stores `photo_note`. IT (non-transactional): note lands on the row.
6. **App kit** — `ChatAPI.uploadPhoto/photo`, `ChatPhoto` downscale (ImageIO, 2048 px, JPEG 0.8, no GPS),
   `ChatPhotoCache`, `ChatMessage.photoIds`, `ChatStore2.ask(text, photos:)` (upload → stream; offline refusal;
   upload failure → failed + retry re-uploads). Tests with stub transport.
7. **App screens** — spike views made real: sheet with `PhotosPicker` + camera, strip, bubble grid from the cache,
   viewer; preview states kept (DEBUG). Remove the spike's text-keyed photo map.
8. **Docs** — handbook page (`09-boop/boop-ful-beszelgetes.md`), `docs/features/boop-ios.md`, `companion.md`,
   `_funkciok.json`, release row, codemap, lint.

## Kész, ha…

- [ ] From the gallery and the camera (phone) up to 4 photos land in the strip; each removable; send works with photos alone.
- [ ] The answer refers to the photo's content (live, on the phone, one food photo and one screenshot).
- [ ] The photos show in his bubble after reopening the app and the next day (from the server), tap → full screen, zoom, paging.
- [ ] A later question about „the photo from before” is answered from the stored note (production row has `photo_note`).
- [ ] Offline: photos stay in the composer with the toast, nothing is lost; upload failure → *Újra* works.
- [ ] VoiceOver labels on the strip, grid and viewer; largest Dynamic Type keeps the composer usable; smallest iPhone width.
- [ ] Parity: text questions, modes, follow-ups, icons, reactions unchanged; „Étel rögzítése” still opens capture.
- [ ] Gates: backend focused ITs + `ArchitectureTest` (Testcontainers), BoopKit + Boop `xcodebuild test`, codemap, lint 0 errors (only other sessions' stale docs).
- [ ] Shipped: merged to main, deploy green, version live, app installed on the phone.

## Amire most adsz engedélyt

- Összefésülés a fő ágba, élesítés a szerveren, telepítés a telefonodra.
- **Adatbázis-változás élesben:** két új, üres oszlop a chat-üzeneteknél (a képek azonosítói és a róluk írt rövid
  leírás). Semmi meglévő adat nem változik; visszavonás: a két oszlop törlése.
- **Költség:** képenként egy kicsivel drágább válasz és egy olcsó leírás-hívás (képenként nagyjából pár forint).
- A képeid a szerveren tárolódnak, ugyanott, ahol az ételfotóid; a beszélgetés törlésével törlődnek.
- A te teendőd: a telefon legyen bedugva és feloldva a telepítéskor; az első próbát (egy ételfotó, egy képernyőkép) te küldöd.
