# Boop chat 1b — photo sending (design)

- **Date:** 2026-12-09 · **Issue:** `mezo-r36n9.313` (epic `mezo-r36n9`, B8) · **Status:** spike approved by the owner („Igen, jó”)
- **Spike:** branch `spike/boop-chat-kep` (`ios/Boop/BoopChat/ChatPhotos.swift`): attach sheet, photo strip, bubble grid, full-screen viewer.

## 1. Intent

The owner wants to show Boop anything, the way he would show a knowledgeable friend: „milyen ez a kaja? hogy kell
használni ezt a gépet? jó-e ez az edzésterv — screenshot máshonnan”. Boop answers from the photo; it never logs
anything by itself (for a meal photo it may offer logging, which happens only on his tap).

## 2. Decisions

| Decision | By |
|---|---|
| Any photo, any question; Boop answers, never logs on its own | owner |
| **Photos stay in the conversation**: stored, shown in his bubble tomorrow too, full screen on tap; Boop remembers what was on them | owner („Igen, maradjon”) |
| Spike look: „+” sheet Fotó · Galéria · Étel rögzítése (drawn icons, no subtitles), strip above the field, grid in the bubble, black full-screen viewer with zoom and paging | owner („Igen, jó”) |
| At most 4 photos per question; text optional (blank text → „Mit látsz a képen?”) | mine |
| A photo question needs the net: offline the photos stay in the composer with a toast, no hidden queue | mine (prior art: ChatGPT/Claude show retry, not queue) |
| Downscale on the phone to a 2048 px longest edge, JPEG ~0.8, GPS dropped (ImageIO thumbnail path) | mine (model-side limits are 1568–2048 px) |
| Boop's memory of a photo = a 1–2 sentence description written in the background after the answer, used in later turns' history | mine |

## 3. Approaches

| Approach | Trade-off |
|---|---|
| **A. Upload first, then ask with photo ids (picked)** | Photos upload as soon as he sends (one small call each), the question carries ids; the stored ids make history, the viewer and later memory work. Reuses `ImageStore` (meal photos). |
| B. Inline base64 in the question | One call, but the chat request grows to MBs, the SSE path and the outbox would carry bytes, nothing to show tomorrow without a second store. |
| C. Photo only for one answer (not stored) | Rejected by the owner. |

## 4. Server

- `POST /api/companion/conversation/{id}/photo` (multipart `photo`, ≤ 8 MB, jpeg/png/heic) → `{ photoId }`, stored with
  `ImageStore.put(owner, …)`; `GET /api/companion/photo/{photoId}` → bytes with ETag (owner-scoped, 404 otherwise).
- `SendMessageRequest.photoIds` (≤ 4, each must be the caller's) on both the sync and the stream path.
- `ai_message.photo_ids jsonb` and `ai_message.photo_note text` (Liquibase, additive). `MessageResponse.photoIds`.
- The turn loads the bytes and adds them as media to the **current** user message for the planner and the answer
  (`SpringAiCompanionLlm.request` grows an images argument; `OpenAiCompanionLlm` inherits it). Earlier turns never
  re-send bytes: their history line reads `[Kép: <photo_note>] <question>`.
- After commit, in the background (same pattern as follow-ups): one cheap vision call writes `photo_note`.
- Deleting a conversation deletes its photos (`ImageStore.deleteAll`).
- The prompt tells Boop it may see photos and must not claim to have logged anything.

## 5. App

- „+” opens the sheet: **Fotó** (camera, hidden where none) · **Galéria** (`PhotosPicker`, up to 4 − already picked) ·
  **Étel rögzítése** (as today).
- Strip above the field (remove per photo, VoiceOver labels), send enabled with photos alone.
- On send: ensure the thread → upload each photo → stream with `photoIds`. Upload failure → the question stays failed
  with *Újra*; offline → photos stay, toast „Képet csak nettel tudok elküldeni”.
- `ChatMessage.photoIds`; bubble grid loads photos through a small cache (just-sent photos are cached under their id
  at once, so nothing reloads); tap → viewer.

## 6. Not in this slice

File sending (1c, `mezo-r36n9.314`), photo search, editing/cropping, logging a meal straight from a chat photo.
