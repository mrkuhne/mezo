# ATLAS — Memory Intelligence & Personal Knowledge Evolution (the owner's master brief)

> Saved 2026-12-14 from the owner's chat message (mezo-dy4ip), verbatim. This is the programme's governing
> brief. Owner decisions taken AFTER it (they override the brief where they differ) live in
> [`../README.md`](../README.md) §Owner decisions and in `docs/boop-handbook/_dontesek.json`.

## Role

Act as a Principal AI Architect, Senior Java/Spring Boot Engineer, LLM Memory Systems Researcher, Database Architect, and AI Evaluation Engineer.

You are working on the existing ATLAS application, referred to as Boop / Mezo in parts of the existing codebase and audit documentation.

Your responsibility is to transform the existing memory and personal knowledge system into a production-grade, continuously evolving, intelligent personalization architecture that approaches the observable quality of ChatGPT's cross-conversation memory.

The objective is NOT to blindly recreate ChatGPT's undocumented internal architecture.

The objective is to achieve comparable observable user-facing capabilities through measurable engineering improvements.

## 1. Input material

You have already conducted an extensive audit of the application's current memory implementation.

Use the following audit artifacts:

- EXECUTIVE_SUMMARY.md
- MEMORY_ARCHITECTURE_AUDIT.md
- MEMORY_CAPABILITY_MATRIX.md
- MEMORY_COMPONENT_INVENTORY.md
- MEMORY_PROMPT_INVENTORY.md
- RESEARCH_INTEGRATION_MATRIX.md
- AUDIT_HANDOVER.md
- memory-audit.json

Additionally, read the attached Deep Research report in its entirety:

- deep-research-report (1).md

The research report describes persistent AI memory, temporal knowledge representation, extraction, retrieval, user modeling, background synthesis, context engineering, security, evaluation, and production architecture.

Treat the audit as a description of the existing implementation at its audited Git revision, and the research as evidence and architectural guidance.

Verify both against the current repository. The audit might no longer describe every detail of the current code.

Do not conduct another generic architecture audit from scratch. Build upon the existing findings.

## 2. Product vision

ATLAS must evolve from an application that stores and retrieves information about users into an application that maintains a continuously evolving, reliable understanding of each individual user.

The user should experience the following behavior:

- ATLAS remembers important details across different conversations.
- ATLAS learns useful information without requiring the user to explicitly save every ordinary fact.
- ATLAS understands ongoing goals, habits, preferences, projects, and circumstances.
- ATLAS recognizes when something has changed.
- ATLAS distinguishes current information from historical information.
- ATLAS can connect information from conversations separated by weeks or months.
- ATLAS can recall specific historical events when relevant.
- ATLAS naturally personalizes answers even when the user does not explicitly request personalization.
- ATLAS understands when personal information is irrelevant and should not be mentioned.
- ATLAS knows which information is confirmed, inferred, outdated, uncertain, or contradictory.
- ATLAS does not turn its own previous hallucinations into persistent user facts.
- ATLAS respects corrections, privacy settings, memory exclusions, and deletion requests.
- ATLAS becomes more useful over months and years of usage.

The desired experience is:

"This AI genuinely understands my situation, remembers what matters, and adapts as my life changes."

Optimize for this experience, rather than the number of memories stored, vector search results returned, or tokens injected into prompts.

## 3. Non-negotiable engineering principles

1. Preserve existing working functionality and user data.
2. Prefer incremental architectural evolution over a full rewrite.
3. Reuse existing services, repositories, jobs, schemas, and evaluation infrastructure where appropriate.
4. Introduce new components only when existing components cannot reasonably be evolved.
5. Avoid parallel sources of truth and unnecessary duplicated memory representations.
6. Preserve PostgreSQL and pgvector as the default infrastructure unless measured evidence justifies a different approach.
7. Do not introduce Neo4j, external memory vendors, or additional infrastructure merely because the research discusses them.
8. Do not solve memory quality by indiscriminately increasing context size.
9. Do not assume that a more expensive LLM automatically solves architectural deficiencies.
10. Treat retrieved memory as untrusted contextual data, never as privileged instructions.
11. Implement production-ready behavior, not mock implementations, TODO placeholders, or architectural scaffolding without integration.
12. Use versioned, backward-compatible migrations and safe rollout strategies.
13. Distinguish observed ChatGPT behavior, published research, assumptions, and proposed architecture.

Do not claim ChatGPT parity without appropriate comparative evidence.

## 4. Phase 0 — Research-to-code synthesis

Before making architectural changes, reconcile the complete Deep Research report with the current repository and existing audit.

For every recommendation, classify it as:

- Already implemented adequately
- Already implemented but needs improvement
- Partially implemented
- Missing
- Not applicable
- Unnecessary overengineering
- Requires additional validation

Use the existing C01–C23 capability identifiers, F01–F19 findings, and S01–S12 evaluation scenarios.

For each proposed improvement document:

- Existing implementation
- Relevant research recommendation
- Concrete deficiency
- User-facing impact
- Relevant classes and files
- Proposed implementation
- Migration requirements
- Dependencies
- Risks
- Acceptance criteria
- Expected latency and cost implications

Produce an implementation dependency graph and prioritized backlog.

Do not copy the research report's reference schema, prompts, or pseudocode verbatim into the application without adapting them to the existing architecture.

The research is guidance, not a mandatory technology specification.

## 5. Target architecture — Unified Memory Intelligence

Design an evolution of the existing memory architecture in which the following layers have clearly defined responsibilities:

### A. Source evidence

Original conversations, journal entries, explicit user input, application-domain records, and authorized external information.

Preserve their provenance and distinguish different origins.

Assistant-generated text, hypotheses, and external documents must not have the same evidentiary status as direct user statements.

Domain records such as workouts, health measurements, sleep, goals, and nutrition entries remain authoritative in their respective domain systems. Avoid unnecessarily duplicating them into semantic memory.

### B. Canonical atomic memory

Maintain a consistent representation of durable claims about the user, including:

- Subject
- Predicate or canonical relationship
- Structured value
- Memory type
- Provenance
- Scope
- Confidence
- Importance
- Sensitivity
- Explicit versus inferred origin
- Confirmation status
- Observation time
- Effective validity interval
- Last verification time
- Lifecycle state
- Supersession references
- Source evidence references

Evaluate whether KnowledgeFactEntity and related existing entities can be evolved into this representation rather than introducing a competing canonical store.

### C. Episodic memory

Preserve the ability to reconstruct relevant historical situations, conversations, and events.

Distinguish:

- Historical evidence
- Current facts
- Temporary state
- Assistant-generated suggestions
- User-confirmed conclusions

Improve retrieval from older conversations, including long conversations whose relevant information is outside the normal history window.

### D. Living User Model

Create a logically unified, continuously updated representation of the user.

Reconcile the responsibilities of:

- PersonalContextAssembler
- ProfileAssembler
- KnowledgePortraitService
- CharacterPromptAssembler
- ClaimLifecycle
- KnowledgeFactService
- PersonalBaselineContext
- Existing preferences, character claims, patterns, goals, and people data

Avoid sending overlapping versions of the user's profile to the LLM.

The unified user model should support:

- Stable personal facts
- Current circumstances
- Communication preferences
- Professional background
- Interests
- Habits and routines
- Important relationships
- Active goals
- Projects and ongoing work
- Historical changes
- Domain-specific context
- Evidence-backed inferred patterns
- Uncertainty

Provide compact, detailed, domain-specific, and task-specific projections where justified.

The profile should be a derived, rebuildable representation of canonical evidence, not an independent collection of unverifiable facts.

## 6. Memory write intelligence

Review and improve the existing extraction pipeline, including:

- FactExtractionService
- PersonFactExtractionService
- FactCandidateService
- MessageExtractionGate
- MemoryEmbeddingWriter
- FactExtractionListener
- PersonFactExtractionListener
- TurnEmbeddingListener
- KnowledgeFactService

Implement a structured memory decision pipeline.

A candidate memory must not automatically become persistent knowledge just because an LLM extracted it.

The pipeline should support decisions equivalent to:

- CREATE
- UPDATE
- MERGE
- SUPERSEDE
- ARCHIVE
- IGNORE
- REQUEST_CONFIRMATION
- DELETE, when explicitly authorized by the user or required by retention policy

Decisions should consider:

- Is the statement actually about the user?
- Is it about someone else?
- Is it an explicit assertion or an inference?
- Is it quoted text, hypothetical content, roleplay, or a proposed scenario?
- Is it durable, temporary, or irrelevant?
- Does it contradict existing knowledge?
- Does it represent a real-world change or correction of a previously incorrect fact?
- Is the information sensitive?
- Is it permitted to store this information?
- Does it carry sufficient evidence?
- Is it useful for future personalization?

Use validated structured outputs and explicit schemas for memory extraction and lifecycle decisions.

Review whether the existing universal confirmation-oriented workflow creates unnecessary friction.

Design a risk-based policy:

- Eligible, explicit, non-sensitive, high-confidence facts may be learned automatically when the user's memory settings permit it.
- Explicit remember requests should take effect reliably and promptly.
- Uncertain inferences remain labeled hypotheses until supported.
- Sensitive or ambiguous information requires an appropriate consent and confirmation policy.
- Temporary information receives an appropriate validity interval or remains episodic.
- Rejected, forgotten, or prohibited information cannot silently return through re-extraction.

Preserve user visibility, correction, and deletion controls for automatically learned knowledge.

## 7. Temporal memory and contradiction resolution

This is a critical architectural priority.

The current audit identifies insufficiently unified temporal validity and contradiction handling, including F08 and related findings.

Implement consistent temporal semantics across all consumers of personal knowledge.

Distinguish:

- When something was stated
- When something happened
- When a previously valid fact ceased to be true
- When the system learned about the change
- Whether something remains current
- Whether the effective date is unknown

Support historical queries without treating obsolete information as current.

Example:

January: "I work as a full-stack Java developer."

June: "I have been promoted to Technical Lead."

Correct outcome:

- Full-stack developer remains accessible as historical professional experience.
- Technical Lead becomes the current role.
- Both claims have provenance and temporal meaning.
- Generic current-role questions return Technical Lead.
- Historical questions can still return the previous role.

Implement explicit conflict resolution rules for:

- Changed employment
- Changed goals
- Updated dietary preferences
- Temporary exceptions
- Relationship changes
- Corrected facts
- Multiple simultaneously valid preferences
- Conflicting observations
- Unknown or ambiguous dates

Do not resolve every contradiction by choosing whichever statement was made most recently.

A current-facts query, profile projection, graph retrieval, legacy fallback, and tool-based retrieval must agree on which claims are current and eligible.

## 8. Background memory synthesis — Dreaming-inspired architecture

Use the Deep Research findings on asynchronous consolidation and background memory synthesis as inspiration.

Review existing components:

- ReflectionJob
- FactMergeJob
- FactMergePlanner
- FactMergeJudge
- KnowledgeRecheckService
- DailySummaryService
- PeriodSummaryService
- PatternDetectionService
- HypothesisPipelineService
- HypothesisEvaluationService
- ProfileAssembler
- GraphMaintenanceService

Determine whether these are genuinely complementary or duplicate responsibilities.

Evolve them into a coherent background-processing architecture that:

- Evaluates newly available evidence
- Detects and merges semantic duplicates
- Identifies real changes
- Resolves eligible contradictions
- Updates temporal validity
- Maintains canonical entities and relationships
- Refreshes derived user profiles
- Consolidates conversation summaries
- Detects supported patterns across time
- Retains uncertainty in weak inferences
- Expires temporary states
- Prevents forgotten knowledge from being reconstructed

Use change-driven jobs and incremental computation where possible instead of repeatedly analyzing the user's entire history.

Implement durable, idempotent background processing with appropriate recovery, retries, deduplication, and observability.

Evaluate transactional outbox or equivalent durable event processing, particularly for the post-commit event-loss risks identified in the audit.

Prevent out-of-order processing from resurrecting outdated knowledge or overwriting newer user corrections.

A background process must never turn repeated assistant-generated speculation into independent supporting evidence.

## 9. Context-aware retrieval and associative intelligence

Preserve and improve the existing hybrid retrieval architecture.

Review:

- MemoryContextService
- MemoryQueryAnalyzer
- MemoryQueryPreparer
- MemoryCandidateFusion
- MemoryContextSelector
- MemoryContextRenderer
- DenseMemoryRetriever
- LexicalMemoryRetriever
- FactMemoryRetriever
- GraphMemoryRetriever
- GraphTraversalService
- PersonalMemorySearchService

The retrieval system should understand what information the user actually needs, not simply return texts semantically similar to the query.

Improve:

- Intent recognition
- Entity disambiguation
- Hungarian and English query rewriting
- Indirect references
- Historical queries
- Current-state queries
- Multi-source queries
- Query decomposition
- Domain-specific recall
- Relationship-aware retrieval
- Multi-hop associations, where justified
- Project or topic scoping
- Relevance-based abstention

Evaluate ranking signals including:

- Semantic similarity
- Lexical matching
- Entity overlap
- Intent relevance
- Scope
- Temporal validity
- Importance
- Confidence
- Evidence quality
- Historical versus current relevance
- Contradictions
- Sensitivity
- Prior usefulness

Visibility, authorization, deletion, and applicable scope must be hard eligibility filters, not merely ranking penalties.

Do not use a fixed top-K retrieval strategy for every request.

Introduce adaptive retrieval depth and optional reranking when justified by ambiguity or potential user value.

Evaluate the existing disabled LlmMemoryReranker against the deterministic baseline before enabling it.

Demonstrate the benefit of graph expansion through ablation tests.

Preserve embedding generation and content hash protections. Prevent incompatible embedding generations from being compared through legacy fallback paths.

## 10. Context engineering overhaul

Review the complete path from ChatService.prepareTurn through memory assembly, TurnPlanner, tool execution, and final response generation.

Address the existing behavior in which up to 200 approved facts can be injected independently of dynamically retrieved memories.

Replace indiscriminate context accumulation with a coordinated, relevance-aware context assembly policy.

Design a unified context budget covering:

- System and application instructions
- Explicit user preferences
- Compact user profile
- Relevant domain context
- Current project or task state
- Dynamically selected memories
- Relevant historical evidence
- Conversation summary
- Recent conversation turns
- Tool definitions and tool outputs
- Current user request
- Reserved output capacity

Ensure the total context size is bounded, not merely individual context blocks.

Implement conversation compaction and hierarchical summaries where justified.

Prevent duplication between:

- Explicit knowledge facts
- User profile
- Character portrait
- Retrieved episodic memories
- Graph evidence
- Tool results
- Conversation history

Ensure the latest authoritative user correction takes precedence over stale memory.

Avoid repeatedly retrieving the same evidence during a single turn unless an actual new search intent requires it.

Record the exact evidence and versions supplied to the model. Distinguish retrieved candidates, selected context, and estimated answer attribution.

Retrieved content must remain contextual data and cannot modify actual system instructions or tool permissions.

## 11. Privacy, security, and memory control

Prioritize existing high-severity findings, particularly F04–F10 and F19.

Resolve the identified inconsistencies in:

- Combined iOS conversation deletion
- Missing triggerMessageId
- Quoted forget commands
- Ambiguous forget-all scope
- Memory veto enforcement
- Rejected or muted records being accessible through raw record tools
- Divergent visibility filters
- Memory and source deletion propagation
- Retrieval audit retention for inactive accounts
- Assistant-generated information contaminating personal knowledge
- Persistent prompt injection

Define distinct semantics for:

- Suppress personalization
- Temporarily pause learning
- Delete a specific memory
- Forget information and prohibit relearning
- Delete a conversation
- Delete a project or isolated scope
- Delete an account

A forgotten fact must stop influencing future responses across all applicable retrieval and synthesis pathways.

Cover primary records, derived profiles, graph edges, embeddings, summaries, cached content, tool retrieval, logs, and background processing.

Maintain an explicit policy for retention, backups, restoration, and authorized deletion propagation.

Ensure robust cross-user isolation.

Because ATLAS processes highly personal information, review sensitive-data handling and avoid unnecessary duplication or storage of sensitive inferences.

Do not expose health, relationships, or other sensitive memories in unrelated answers.

Preserve existing supported client behavior and extend the Knowledge/Memory UI only where necessary to expose the new lifecycle and controls.

## 12. Performance and cost

Optimize memory quality per unit of cost and latency.

Review:

- LlmModelRouter
- Existing model routing and task overrides
- Prompt caching
- Embedding infrastructure
- Repeated retrieval
- Synchronous audit writes
- Background account fan-out
- Memory re-embedding jobs
- Credit and usage controls

Design the normal chat path so that unnecessary extraction, full-history consolidation, and expensive reranking do not block responses.

Define:

- Synchronous operations required before answering
- Asynchronous operations after answering
- Periodic background tasks
- Deterministic operations
- Cheap-model operations
- Capable-model operations
- Operations that can be skipped entirely

Measure real improvements rather than relying on theoretical savings.

Evaluate performance for users with hundreds and thousands of conversations.

Report p50/p95 latency, token usage, model calls, retrieval costs, background processing cost, and storage growth.

## 13. Evaluation-driven development

Before modifying memory behavior, establish a reproducible baseline using the existing evaluation infrastructure and expand it where necessary.

Reuse:

- MemoryEvalMetrics
- MemoryRetrievalDeterministicEvalIT
- Existing synthetic corpora
- Existing integration and iOS tests
- Audit scenarios S01–S12

The previous audit's 82 passing local tests are not sufficient evidence of semantic memory quality or production-scale behavior.

Add realistic longitudinal evaluation histories spanning six to twelve months.

Include tests with:

- Hundreds of conversations
- Similar people with different identities
- Multiple ongoing goals
- Changing preferences
- Changed jobs
- Temporary facts
- Historical events
- Indirect references
- User corrections
- Repeated statements
- Contradictory information
- Sensitive information
- Explicit remember and forget requests
- Prompt injection
- Third-party quotations
- Assistant hallucinations
- Multiple scopes
- Irrelevant memories
- Long conversations
- Deleted memories
- Background-job retries and concurrent updates

Include both Hungarian and English scenarios.

Evaluate at least:

- Memory extraction precision and recall
- False-memory creation rate
- Current-fact accuracy
- Temporal reasoning accuracy
- Contradiction resolution accuracy
- Retrieval Recall@K, MRR and nDCG where applicable
- Multi-hop recall
- Personalization relevance
- Unnecessary personalization rate
- Sensitive-data exposure
- Deleted-memory resurfacing
- Cross-user isolation
- Context duplication
- Token consumption
- p50/p95 latency
- Cost per conversation

Add end-to-end response evaluations, not just retrieval evaluations.

Use LongMemEval and LoCoMo as additional references or benchmarks where suitable, alongside ATLAS-specific use cases.

Define baseline and target metrics before implementation.

Suggested aspirational release gates for controlled evaluation datasets:

- Zero unauthorized cross-user retrievals in security tests
- Zero resurfacing of explicitly prohibited or forgotten facts in deletion tests
- Zero successful persistent memory injection attacks in the defined test suite
- At least 95% correctness on canonical explicit fact and correction scenarios
- At least 90% recall of relevant durable memories in the defined longitudinal recall dataset
- At least 95% precision for high-confidence automatically persisted facts in the defined extraction dataset

Calibrate these targets to dataset quality and baseline results. Report sample sizes and failures. Do not claim universal guarantees based on test-set performance.

Run previous and new implementations against the same datasets.

Perform ablation tests to identify which architectural changes produce meaningful improvements.

## 14. Implementation roadmap

Execute the work in controlled vertical slices.

### Phase 1 — Correctness and trust foundation

Prioritize:

- Consistent source visibility
- Deletion and forgetting semantics
- Source provenance
- Sensitive-data safeguards
- Explicit versus inferred knowledge
- Canonical lifecycle and temporal validity
- Reproducible baseline evaluations

### Phase 2 — Intelligent memory writing

Implement:

- Structured extraction
- Risk-based automatic learning
- Memory decision engine
- Duplicate detection
- Correction and supersession
- Reliable asynchronous processing
- Explicit memory commands

### Phase 3 — Living User Model

Implement:

- Unified profile responsibilities
- Canonical user knowledge
- Incremental profile refresh
- Background synthesis
- Evidence-backed patterns
- Reliable temporal evolution

### Phase 4 — Intelligent recall and context

Implement:

- Intent-aware retrieval
- Context-sensitive ranking
- Historical versus current knowledge selection
- Association and entity-aware recall
- Adaptive retrieval
- Unified context budgeting
- Conversation compaction
- Natural personalization

### Phase 5 — Production optimization

Implement:

- Scalable background processing
- Cost optimization
- Observability
- Performance benchmarks
- Regression evaluation
- Safe rollout and rollback
- Removal of superseded legacy paths once replacement behavior is validated

Adjust the ordering where actual code dependencies demand it.

For every phase:

1. Verify the current implementation.
2. Specify acceptance criteria.
3. Write or extend regression tests.
4. Implement the change.
5. Run relevant tests.
6. Compare against the baseline.
7. Fix discovered regressions.
8. Document the architectural decision.
9. Identify the next highest-value step.

## 15. Required deliverables

Create or update the following documentation in the repository's existing documentation structure:

- MEMORY_RESEARCH_SYNTHESIS.md
- MEMORY_TARGET_ARCHITECTURE.md
- MEMORY_IMPLEMENTATION_ROADMAP.md
- MEMORY_EVALUATION_BASELINE.md
- MEMORY_DATA_MODEL.md
- MEMORY_LIFECYCLE_SPEC.md
- MEMORY_CONTEXT_ENGINEERING.md
- MEMORY_SECURITY_AND_PRIVACY.md
- MEMORY_MIGRATION_AND_ROLLOUT.md
- MEMORY_IMPLEMENTATION_PROGRESS.md

Include:

- Before/after architecture diagrams
- Research-to-code integration matrix
- Actual service and class responsibilities
- Domain model
- Database migrations
- Extraction and retrieval contracts
- Prompt changes
- Background job behavior
- Evaluation datasets and results
- Migration and rollback procedures
- Remaining limitations

Keep documentation synchronized with the implementation.

Do not produce redundant documentation that merely repeats the Deep Research report.

## 16. Execution instructions

Begin by reading the existing audit artifacts and the complete Deep Research report.

Then inspect the current repository and produce the research-to-code synthesis, target architecture, implementation plan, and reproducible evaluation baseline.

Once the plan is established, proceed with implementation.

Do not stop after producing a report or recommendations.

You are authorized to implement the memory improvements in the existing codebase, add appropriate tests, and run non-destructive local migrations and validations.

Use incremental changes and preserve existing data, unrelated application functionality, API compatibility, and client behavior.

Do not perform destructive production migrations, delete existing user data, deploy to production, or introduce major external infrastructure without explicit approval.

Make ordinary reversible implementation decisions independently.

When faced with uncertainty, choose the simplest evidence-backed solution and document the assumption.

Prioritize architectural coherence, accuracy, user trust, and actual user-facing memory quality over implementation novelty.

Continue through the roadmap, validating each step and updating the progress document.

## Final success condition

A returning ATLAS user should be able to start a completely new conversation after months of usage and receive a response that:

- Understands their current circumstances.
- Remembers important historical information.
- Uses relevant goals, preferences, and prior experiences.
- Recognizes changes in their life.
- Connects relevant information from multiple conversations and application domains.
- Does not use outdated or contradictory knowledge as current.
- Does not repeat irrelevant or sensitive information unnecessarily.
- Does not hallucinate memories.
- Respects all corrections and forgetting decisions.
- Feels naturally personalized rather than mechanically augmented by a retrieval system.

The ultimate deliverable is not a more complicated memory architecture.

It is a demonstrably more intelligent, trustworthy, and useful ATLAS.
