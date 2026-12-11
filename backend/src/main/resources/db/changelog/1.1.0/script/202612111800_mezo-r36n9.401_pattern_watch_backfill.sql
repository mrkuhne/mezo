-- mezo-r36n9.401: the iPhone "Figyeljük" verdict used to move a pattern to `monitoring` without the
-- positive user_reply the nightly lifecycle needs before it may confirm (HypothesisLifecycle:
-- hit streak AND >= 1 positive reply). Give every tested reflection-owned row that is monitoring
-- today, and has no positive reply yet, the one reply it should have had. Channel
-- `decision_backfill` keeps these rows distinguishable (and the rollback exact).
insert into pattern_event (created_by, pattern_id, kind, occurred_at, payload)
select p.created_by, p.id, 'user_reply', now(),
       jsonb_build_object('n', null, 'p', null, 'r', null, 'hit', null, 'text', null,
                          'choice', 'watch', 'factId', null, 'channel', 'decision_backfill',
                          'verdict', null, 'surfaced', null, 'evidenceRefs', null,
                          'reinforcementCount', null)
from pattern p
where p.is_deleted = false
  and p.status = 'monitoring'
  and p.kind in ('reflection', 'ai_hypothesis')
  and p.test_plan is not null
  and not exists (
      select 1 from pattern_event e
      where e.pattern_id = p.id
        and e.is_deleted = false
        and e.kind = 'user_reply'
        and e.payload ->> 'choice' in ('watch', 'confirm'));
