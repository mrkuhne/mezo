-- mezo-r36n9.485.11 (Atlas 3.3): the old wording an already accepted correction / refinement kept on its proposal
-- (learned_fact.previous_text, written since 2.2) becomes a revision row. Insert-only and idempotent: nothing existing
-- changes, a proposal already copied is skipped. Only accepted proposals (accept / refine / auto) of a live fact that
-- still belongs to the same owner. changed_at: the proposal's own time (the accept time was never stored).
-- Rollback: delete from knowledge_fact_revision where source_candidate_id is not null and valid_from_before is null.
insert into knowledge_fact_revision (fact_id, created_by, text_before, change_kind, source_candidate_id, changed_at)
select lf.target_fact_id, lf.created_by, lf.previous_text,
       case lf.decision when 'CORRECT' then 'corrected' else 'refined' end, lf.id, lf.created_at
from learned_fact lf
join knowledge_fact kf on kf.id = lf.target_fact_id and kf.created_by = lf.created_by and kf.is_deleted = false
where lf.is_deleted = false
  and lf.previous_text is not null
  and btrim(lf.previous_text) <> ''
  and lf.decision in ('CORRECT', 'REFINE')
  and lf.user_decision in ('accept', 'refine', 'auto')
  and not exists (select 1 from knowledge_fact_revision r
                  where r.fact_id = lf.target_fact_id and r.source_candidate_id = lf.id);
