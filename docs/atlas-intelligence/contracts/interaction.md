# Interaction contexts contract (W7)

## Contract name
`AtlasInteraction` — what the owner tapped (a chart, a discovery, a workout, a review scene) and what they want to do
with it, turned into a destination, a suggested first message and the evidence.

## Schema version
`1`. Changes are additive only (README §4).

## Where it is served
- `POST /api/atlas/interactions` — `createAtlasInteraction`.
- `GET /api/atlas/interactions/{interactionId}` — `getAtlasInteraction`.
- Chat marker: the first user message of the conversation may begin with `[atlas-interaction:<uuid>]`. The server then
  gives the answering turn a short guidance paragraph (what was tapped, the intent, the period). An unknown, expired or
  foreign id, or a marker that is not at the start of the message, is ignored without any error. Strip the marker before
  showing the message.

## Types
`AtlasInteractionRequest`, `AtlasInteractionOrigin`, `AtlasInteraction`, `AtlasInteractionDestination`,
`AtlasInteractionOpener` (title, suggestedMessage, optional deterministic `view` as an `AtlasResponse`).
Origin `surface`: dashboard, chart, discovery, experiment, review, twin, workout, habit, chat. Origin `objectKind`: metric,
discovery, experiment, review_scene, twin_node, workout, habit, day, import, action_plan. `intent`: discuss, analyze,
compare, explain_source, celebrate, plan_next. Destination `kind`: chat, view, review, experiment, discovery, twin_node.
Request fields are validated by pattern; responses use plain strings and may gain values.

Object rules: `metric` needs `metric` (a metric key; unknown is 404), optional `from`/`to` (default: the last 14 days);
`day` needs `from` (not in the future); `review_scene` needs `sceneId`, `from`, `to` (and `reviewKind`, default custom);
`workout`, `habit`, `discovery`, `experiment`, `twin_node` (a knowledge fact, a person or a discovery), `import` (a
confirmed import) and `action_plan` need `objectId` of an object the owner has; a missing or foreign object is 404.

Destination: `explain_source` on a discovery, experiment, twin node or review scene goes to that object's own place
(`discovery`, `experiment`, `twin_node`, `review`); `analyze` or `compare` on a metric, day, workout or habit goes to `view`;
everything else opens `chat`. The interaction lives 24 hours (`expiresAt`).

## Example responses
- [chart-to-analysis](../../../api/fixtures/atlas/interaction/chart-to-analysis.json)
- [discovery-to-chat](../../../api/fixtures/atlas/interaction/discovery-to-chat.json)
- [workout-finished-celebrate](../../../api/fixtures/atlas/interaction/workout-finished-celebrate.json)
- [review-scene-explain](../../../api/fixtures/atlas/interaction/review-scene-explain.json)

## Mock fixtures
The files above in `api/fixtures/atlas/interaction/`, real service output deserialised strictly by `AtlasReviewFixturesTest`.

## Loading state
Creating an interaction does one small read and no model call; show the tapped element as pressed and open the
destination when the response arrives.

## Error state
`SystemMessageList` for every non-2xx: 400 `VALIDATION_INVALID_VALUE` (a missing or future date, a bad range), 404
`ATLAS_INTERACTION_OBJECT_NOT_FOUND` (the tapped object does not exist for this owner or the metric is unknown), 404
`ATLAS_INTERACTION_NOT_FOUND` (an interaction that is missing, foreign or expired), 401 without a session. A failed
create falls back to opening a plain chat.

## Empty state
There is no empty interaction: the response always carries an opener, a destination and one context reference.

## Permission state
Per owner only; a foreign object answers exactly like a missing one. The suggested message and the view are built from
the owner's own data by code.

## Offline / fallback state
Without a connection, build the suggested message locally from what was tapped and open a plain chat; do not send the
marker, because the interaction does not exist on the server.

## Compatibility rules
Additive only. Unknown destination kinds open chat. Unknown intents or surfaces are rejected on request but a client
must not fail on unknown values in a response.

## Security requirements
Request fields are patterns and ids; the object is looked up under the session's owner. The stored title may come from
the owner's own text (a fact, a workout label) and reaches the model only fenced as untrusted content. The marker is
only honoured at the start of the message and only for the owner who created it.

## UX integration suggestion
Make any chart point, insight, workout summary or review scene tappable with a small, labelled choice of intents.
After a create, either open the destination or open the chat with `suggestedMessage` prefilled (and the marker on send);
show `opener.view` above the composer as context when present.

## Event catalogue
The atlas event log (`AtlasEventService`, read by clients through `GET /api/atlas/events`) carries eight types. An
event row has `type`, `objectKind`, `objectId`, `occurredAt`, a small `payload` and a dedupe key; a tap on an event
should create an interaction whose origin is the object named by the event.

| Type | Recorded when | objectKind | Suggested origin and intent |
|---|---|---|---|
| `workout_finished` | a workout is finished | `workout` | `workout` / `workout`, intent `celebrate` or `analyze` |
| `checkin_saved` | a check-in is saved | `check_in`, no object id (the date is in the payload) | `dashboard` / `day`, intent `discuss` |
| `discovery_new` | a new discovery is found | `discovery` | `discovery` / `discovery`, intent `discuss` or `explain_source` |
| `experiment_started` | an experiment starts | `experiment` | `experiment` / `experiment`, intent `plan_next` |
| `experiment_closed` | an experiment is closed | `experiment` | `experiment` / `experiment`, intent `analyze` |
| `review_ready` | a completed week, month or year review was built | `review` | `review` / `review_scene` (scene `opening_summary`, the period from the payload), intent `discuss` |
| `import_confirmed` | an import is confirmed | `import` | `chat` / `import`, intent `discuss` |
| `plan_executed` | a proposed plan was carried out | `action` (the plan card's id) | `chat` / `action_plan`, intent `discuss` |

## Changed after the final review (2026-12-13)

- **Data-use switch:** an interaction on a workout (`training`), habit (`habits`), fact (`memory`) or person (`people`) whose
  domain is switched off answers the same 404 as a missing object, and nothing is stored.
- **Turn guidance:** every free-text value (`title`, `metric`, `sceneId`) is fenced and the untrusted-content rule sentence
  is part of the guidance.
