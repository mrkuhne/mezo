<!-- Raw recon report of a researcher sub-agent (sonnet), 2026-12-19, mezo-r36n9.421.18. Model output: claims are tagged by strength; the verified ones are marked in ../01-felfedezo.md. -->

## Recon report: prior art (onboarding for habit, journal and AI-coach apps)

**Read this first.** I opened about 14 pages. Many pages failed, were thin or are undated. Teardown sites (screensdesign, Reteno) rarely show a recording date. Treat every flow below as a snapshot of unknown year unless I give one. Tags: [primary] vendor source or published experiment, [teardown] third-party walkthrough, [claim] opinion or vendor claim without data.

**Not verified, not opened or no usable source found:**
- Day One, Daylio, Stoic, Fabulous, Streaks, Tiimo, Structured and Opal: no onboarding teardown found.
- Pi, Claude mobile and ChatGPT first-run: the only ChatGPT evidence is a search snippet about Settings > Customize ChatGPT, and I found no first-run teardown.
- How We Feel: I only saw its App Store listing, which claims data stays on the device by default (not opened in full).
- Airbnb, Revolut, Notion, Arc Search, Copilot Money: not researched.
- Replika's help page returned 403. Its flow (sign-up, avatar, name, "Meet") comes only from a search snippet, and a separate teardown snippet reports about 90 screens and an "Unlock Pro" prompt mid-flow. Neither source was opened.

### Per-app

**Duolingo** (screensdesign recording, undated; the First Round interview is from about 2020 to 2021)
- **Promise:** it gives the user a course before any account. [teardown] The flow runs about 20 steps, in this order:
  1. Welcome, then language choice, then a "building your course" animation.
  2. Discovery source, then a tracking-consent warm-up, then prior knowledge.
  3. Learning goal, then commitment level.
  4. A Pro carousel and paywall.
  5. A notification warm-up, then a widget promo and tutorial.
  6. A daily goal and a starting point.
  7. First lesson, then "streak ignition" and a streak goal.
  8. Profile creation (age, name, email, password), then add a friend.
- **Account creation:** it comes at step 19, after the first lesson and the streak. [teardown]
- **Delayed sign-up evidence:**
  - Moving sign-up back a few steps gave about a 20% DAU increase, and that first test predates the interviewee's time there. [primary: First Round interview]
  - Optional "Later" soft walls prime users for the hard wall. Without them, hard walls "perform significantly worse". Replacing a prominent "Discard my progress" button with "Later" helped, but no figure is given. [primary]
  - Tuning the walls added 8.2% DAU about three years later. [primary]
- **Commitment device:** the user picks their own streak length, which increased retention. Changing the button text from "continue" to "commit to my goal" increased commitment and retention. Streaks tied to XP confused users, so one lesson a day replaced them. [primary: Lenny's episode summary]
- **Days 2 to 7:** the first week is where retention is most fragile. Duolingo ran 600+ streak experiments. [primary]
- **Notification priming:** the warm-up screen comes after the paywall, before the system dialog. The mascot appears in a speech bubble. [teardown]
- **Mascot:** Duo's widget gets "panicked" until the streak is filled. [primary: Duolingo blog snippet, not opened]
- **Not found:** haptics and sound details, accessibility.

**Finch** (Reteno and screensdesign galleries, undated)
- **Length:** a "30+ step" flow. [teardown]
- **Opening sequence:** an egg hatches, then you choose pronouns, name the bird and pick a personality trait. The bird asks for the user's name in a chat bubble. [teardown]
- **Goals:** a loading screen generates "personalised" goals, then a starter plan of simple daily goals follows. [teardown, from a search snippet only]
- **Not confirmed** (the opened pages did not show them):
  - where sign-up and the paywall sit
  - when notifications are requested
  - the exact question count
- **Critique:** a Pratt design critique (Feb 2026, search snippet only) says the long flow after naming risks abandonment. A Slate review (Sept 2026, search snippet only) says the reviewer was "feeding the app" more than caring for themselves. [claim]

**Rosebud (AI journal)** (screensdesign recording, undated)
- **Length:** 20 steps. [teardown]
- **Order:**
  1. Sign-up first (Apple, Google or email).
  2. Goals (five, skippable), then a theme.
  3. A quiz that includes struggles such as depression, ADHD and loneliness.
  4. Feature cards for AI, privacy and insights.
  5. A first guided entry via prompts instead of a blank page.
  6. An AI-written reflection, about 1 minute 46 seconds into the recording.
  7. A notification ask with no warm-up screen, which the teardown calls abrupt.
  8. A soft paywall with a 7-day trial, then persona creation (AI personality and model).
- **Critique:** the onboarding is very long, and the teardown suggests moving less critical questions later. [teardown]
- **Memory:** a Bustle-style review says it keeps everything in memory, which the reviewer contrasts with ChatGPT. [teardown, search snippet]

**WHOOP Coach and Oura Advisor** (help pages)
- **WHOOP "My Memory":** I could not open it (403). From a search snippet: memory has seven categories (Goals, Identity, Lifestyle, Preferences, Events, Health History, Mood). Every entry can be viewed, edited or removed, and memory can be switched off. [primary, unverified]
- **Oura Advisor (opened, official)**
  - It is opt-in. Without completing setup it collects nothing.
  - The user picks a tone and the check-in cadence.
  - It states what data it reads: scores, activities, tags, profile and chats.
  - It saves "memories" that can be viewed and deleted in Settings.
  - It carries a "not a medical device, may give unexpected responses" disclaimer. [primary]
- **Not found:** how the AI introduces itself and how it asks for a name.

**Replika**
- No opened source (see the caveat above), so I cannot confirm the naming flow or length.

**Headspace** (oldest sources, so flag as outdated)
- **Appcues teardown (screens dated 23 Nov 2018):** three questions (meditation experience then session length, motivation from four options, and when to meditate tied to existing routines), then a recap and a start button. [teardown, outdated]
- **Irrational Labs trial redesign (undated):**
  - A short quiz that recommends a course doubled course starts, from about 31% to about 63%. Asking the questions first, before recommending the same course, added 7.6 percentage points. [primary]
  - A "when, where and how will you meditate" plan raised app opens by 7.5% and unique open days by 4%. [primary]
  - Active meditation days did not rise significantly. [primary]
  - Causes it names: returning users could not find their course, and the matching over-weighted sleep courses.
- **Calm:** the screensdesign page describes a goal question and an early paywall, with permissions asked "abruptly" before any value. Both are search snippets, not opened. [teardown, unverified]

### Evidence on specific questions

- **Delayed sign-up:** see Duolingo above. It is a DAU result, and I found no primary day-N retention figure for it. [primary]
- **Notification timing:** I found no independent data.
  - Plotline (20 Apr 2026): iOS opt-in about 54%, Android about 85%, and priming gives "2 to 3x" higher opt-in. It names no source and gives no in-context versus launch numbers. [claim]
  - Leanplum (search snippet) cites a "182%" lift from priming. [claim]
  - What all the vendor sources agree on:
    - Ask after a value moment.
    - The iOS system prompt is effectively one-shot.
    - Provisional (quiet) notifications are an alternative.
    - Measure the soft ask and the system prompt as two separate steps.
- **First action in session one:** Headspace's quiz-then-course start is the only hard number I opened (31% to 63% course starts). It did not lift meditation days, so starting an action does not guarantee a habit. [primary]
- **Conversational versus forms:** there is no independent controlled test.
  - A Perspective AI vendor survey reports a 41% activation lift. [claim]
  - A Tandem case shows completion going from 11% to 64%, against a product tour rather than a form. [claim]
  - An Everlove A/B test (via RevenueCat) cut a 28-step flow to 19 steps and raised completion from 78.1% to 86.7%, but trial starts among paywall viewers fell. [primary]
  - Chameleon (2025) reports 74% completion for 4-step tours against 16% for tours of 7 or more steps. [claim]
- **Mascot effect:** no quantitative evidence found. Duolingo's mascot-in-widget and Finch's pet-as-conversation-partner are qualitative. [teardown]

### Patterns and why they work

1. **Value before account.** Duolingo's first lesson comes before sign-up and its 20% DAU result supports it. The "Later" soft wall is the transferable idea. [primary]
2. **One setup at a time, with a visible reward.** Finch's hatch-name-trait sequence turns setup into the first interaction. Rosebud's guided prompt avoids a blank page. [teardown]
3. **Questions that make the result feel personal.** Headspace's quiz doubled starts. But the same matching logic over-weighted sleep courses, so personalisation must be real. [primary]
4. **Implementation-intention prompt.** "When, where, how" raised opens by 7.5%. A "commit to my goal" button and a self-chosen streak length raised commitment and retention. [primary]
5. **Opt-in, inspectable memory.** Oura and WHOOP state what the AI reads, let the user view and delete memories, and allow switching it off. This is the best-sourced model for expectations about memory and privacy. [primary]
6. **Permission ask after a value moment, with a warm-up screen.** Vendors agree, but the numbers are weak. [claim]

### What is commonly done badly

- **Length:** Rosebud (20 steps), Duolingo (about 20) and Finch (30+) are long. Critics flag drop-off risk, but nobody I read published the actual drop-off. [teardown]
- **Permission asked cold:** Rosebud's notification ask had no warm-up. Calm asks for permissions before any value (snippet only).
- **Guilt notifications:** a September 2025 qualitative study (Castro and Valença, via deceptive.design) flags Duolingo's excessive notifications and emotionally charged visuals as manipulative. [primary, but small and qualitative]
- **Fake personalisation:** Headspace's recommender over-served sleep courses. [primary]
- **Reward loops without a real benefit:** Slate's Finch critique ("feeding the app") and screensdesign's warning about manipulative pet and reward currencies. [claim]
- **AI that rushes to solutions:** a Bustle-style review says Rosebud skips empathy and jumps to fixes. [claim, snippet]
- **Companion over-promising:** I found no opened source, so I cannot report this.

### URLs used

Opened:
- https://review.firstround.com/the-tenets-of-a-b-testing-from-duolingos-master-growth-hacker : Duolingo delayed sign-up, 20% and 8.2% DAU.
- https://screensdesign.com/apps/duolingo-language-lessons/?via=growthgems : Duolingo 20-step flow order.
- https://userguiding.com/blog/duolingo-onboarding-ux : Duolingo 7-step mobile flow and optional account.
- https://www.lennysnewsletter.com/p/duolingo-streaks : streak lessons (episode summary, thin).
- https://screensdesign.com/articles/finch-app-onboarding-design/ : Finch pet, naming and conversational prompt.
- https://gallery.reteno.com/flows/app-screens-finch : Finch is a 30+ step flow.
- https://screensdesign.com/showcase/rosebud-ai-journal-diary : Rosebud 20 steps, order and critique.
- https://support.ouraring.com/hc/en-us/articles/39512345699219/ : Oura Advisor setup, memory and disclaimers.
- https://irrationallabs.com/case-studies/headspace-doubled-course-starts/ : Headspace quiz experiment.
- https://goodux.appcues.com/blog/headspaces-mindful-onboarding-sequence : Headspace 2018 three questions and recap.
- https://www.plotline.so/blog/how-to-improve-push-notification-opt-in-rates : opt-in figures (vendor, 2026).
- https://deceptive.design/articles/teaching-or-manipulating-on-the-adoption-of-bright-and-deceptive-patterns-by-duolingo : the 2025 manipulative-patterns study.

Failed to open (403 or redirect loop), snippet only:
- https://www.whoop.com/us/en/thelocker/my-memory-whoop/ : WHOOP My Memory.
- https://help.replika.com/hc/en-us/articles/115001095892-How-do-I-begin-Replika : Replika flow.
- https://taplytics.com/blog/duolingo-ab-test-onboarding : Duolingo delayed sign-up.

Search snippets, not opened:
- https://screensdesign.com/articles/calm-onboarding-design/ : Calm.
- https://getperspective.ai/blog/state-of-ai-onboarding-2026-saas-conversion-41-percent-activation-lift : conversational onboarding survey.
- https://www.revenuecat.com/blog/growth/everlove-onboarding-experiment : Everlove A/B test.
- https://ixd.prattsi.org/2026/02/design-critique-finch-self-care-pet-ios-app/ : Finch critique.
- https://slate.com/technology/2026/09/finch-app-self-care-wellness-review.html : Finch review.

### Recommendation

The best-supported patterns for a coach with a name and a character are four:
- a value-first first session with a skippable sign-up wall
- a short quiz whose answers visibly change the first output
- a self-chosen commitment with a "when, where, how" prompt
- an Oura-style opt-in memory screen that says what the AI reads and lets the user see and delete it

Ask for notifications after the first completed action, with a warm-up screen. Keep it short, because no source shows that a long flow earns its length. Conversational setup is plausible, but no independent evidence supports it, so test it before committing.
