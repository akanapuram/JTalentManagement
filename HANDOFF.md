# Handoff — Talent Management Build

**Date:** 2026-11-23 (revised — pivot: Recruitment Applicant job search LWC)  
**Org alias:** `public-sector` (`00Dfj00000pK9zREAS`)  
**Username:** `trailsignup.9deedb54c436c2@salesforce.com`  
**Project:** `/Users/akanapuram/Documents/Salesforce Projects/Talent-Management`

## Latest update — 2026-12-09 (README + Apply UX hardening, admin-only scope)
- **README.md rewritten.** It now covers the current architecture, the LWCs on Recruitment Applicant, deploy/test commands and the smoke test.
- **`TM_CareersService.hasOpenApplication(jobId)`** (cacheable, lookup-only; never creates a Person Account). The job detail shows "You've already applied → View application status" instead of Start. The duplicate check is shared with `submitApplication`.
- **`tmRecruitmentJobDetail` fixes:**
  - The cover letter now refills after Review → Edit (synced in `renderedCallback`; `value=` binding alone didn't repopulate the textarea).
  - The file-read error is no longer wiped.
  - Focus moves to the step heading, the error alert and the success heading.
  - Edit buttons are labelled (Edit resume / cover letter / citizenship).
  - Redundant radiogroup role removed.
  - Short-cover-letter tip added (non-blocking).
  - Success state adds a "Browse more jobs" link.
- **Tests** (`TM_PortalServicesTest`): happy-path submit + resume File, duplicate blocked, `hasOpenApplication`, admin sees own app in `getMyApplications` (replaced the outdated "throws for admin" test). **36/36 pass**; `TM_CareersService` 78%.
- **Smoke test (admin via site switcher, 2026-12-09): PASS.**
  - Wizard on Data Analyst I → JA-0041 (Submitted / Career Site / US citizen Yes / Resume_Test.pdf).
  - Reload shows already applied; the application is listed in `/tm-applications`.
  - .txt and >2 MB files are rejected.
  - JA-0041 is kept as UAT evidence.
- Scope was **admin user only**: guest, community users, profiles and permission sets were not touched.
- Admin site login for testing: `/servlet/networks/switch?networkId=0DBfj000005E9Ln&startURL=/s/job-opening?recordId=<id>`

## Realistic data set — 2026-12-09
- **Removed UAT residue:** 8 test person accounts (6 duplicate "UAT Candidate" hired into 6 jobs, Neg UAT, Share Inline) and their 8 apps, 7 offers, 1 interview, 6 employment records.
  - Backup CSVs are in the MeshMesh workspace (`data_backup/`); records are in the Recycle Bin for 15 days.
  - ⚠️ `security_uat_checks.apex` / `run_extended_negative_uat.sh` recreate test records on every run; delete them afterwards.
- **`scripts/apex/seed_realistic_pipeline.apex`** (idempotent):
  - Enriched 9 requisitions (budget, close date).
  - Added 3 requisitions: Grants Management Specialist (Draft), Senior PM – IT Modernization (In Review), Communications Specialist (Closed, filled).
  - Added 16 candidates and 17 applications. Interviews, offers and hires went through the real triggers and conversion.
  - Resulting statuses: Submitted 7, Screening 3, Interview 4, Offer 3 (1 Pending Approval, 2 Extended), Hired 2 (Employment History + TM_Employee), Rejected 1, Withdrawn 2.
  - Applicants use the `PersonAccount` record type (fallback): `TM_Applicant` isn't available to the admin profile.
- **`scripts/seed_resumes.py <org>`** attaches a resume PDF to every application without one and links it to the applicant. All 22 applications now have a resume.
- **Average Weighted Score fix:** it now equals Σ(score×weight) / Σ(weight of *scored* interviews).
  - New `Interview__c.Effective_Weight__c` (formula, BlankAsBlank) and `Job_Application__c.Scored_Weight_Total__c` (roll-up).
  - Scheduled interviews no longer drag the average down.
  - These new fields have no FLS assigned (they're used only by the formula).
- **Audit:** 22 applications, 0 issues (resumes on app and applicant, statuses consistent with children, hires complete, every live requisition has applications).

## Recruiting data architecture & integrity — 2026-12-09
**Graph:**
- `Job_Requisition__c` 1─* `Job_Application__c`: Lookup, required, delete Restrict.
- `Account (Person)` 1─* `Job_Application__c`: Lookup, required, delete Restrict.
- `Job_Application__c` 1─* `Interview__c` / `Offer__c`: Master-Detail (cascade delete, sharing ControlledByParent, not reparentable).
- `Account` 1─* `Employment_History__c`: MD, created on Offer Accepted.
- **Files:** the resume ContentVersion's FirstPublishLocation = application, and it's also linked to the applicant Person Account (AllUsers).

**Integrity layer** `TM_RecruitingIntegrity` (without sharing, bulk-safe, trigger-driven, so every entry point is covered):
- One open application per applicant + requisition (also covers the `TM_Apply_for_Job` flow, which had no check).
- No offers on Hired/Rejected/Withdrawn applications; max one active offer (Pending Approval/Extended/Accepted) per application.
- Forward-only status roll-forward: Interview insert → app `Interview`; active Offer insert → app `Offer`. `Hired` is still set by `TM_EmployeeConversionService`.
- Resume files also linked to the applicant Person Account (`TM_CareersService` + `scripts/apex/backfill_resume_links.apex`, already run).

**Validation rules:**
- `TM_Applicant_Must_Be_Person_Account`
- `TM_No_New_Apps_On_Closed_Req`
- `TM_Score_Required_When_Complete` (Interview)

**Other changes:**
- Applicant relationship label "Applicants" → "Job Applications".
- Files related list added to `PersonAccount-TM Person Account Layout`.
- Tests: `TM_RecruitingIntegrityTest` (9). All 45 tests pass; integrity class 95%.

**Audit (2026-12-09):** no orphans, duplicates or status/offer mismatches.
- Note: 6 Hired applications have no interview records (UAT data).
- Replacement fields (Dept_Name__c, App_Source__c, …) don't exist in the schema (ghosts) and aren't used.

## Internal record pages — 2026-12-09 (Requisition / Application / Interview / Offer)
- **Layouts:** sectioned (Overview, Compensation/Scoring, Materials/Feedback/Terms, System Information).
  - AutoNumber Name and formulas/rollups are Readonly; the org's Required fields are kept.
  - Related lists have useful columns, and Files is added (the resume is visible on Applications).
  - Offer actions on the layout: Approve Offer, Review Offer.
- **Compact layouts** `TM_<Object>_Highlights` are assigned on the object (record header fields).
- **Paths** `TM_<Object>_Path` (master record type) with key fields + guidance:
  - Requisition → Publishing_Status__c
  - Application → Status__c
  - Interview → Outcome__c
  - Offer → Status__c
- **Lightning record pages** `TM_<Object>_Record_Page`: highlights, path, Details/Related tabs, sidebar lists.
  - Requisition sidebar: Applications.
  - Application sidebar: Interviews + Offers.
  - Interview and Offer sidebar: related lists.
  - Activated as **org default (desktop)** on the object View override, and as app default in Talent Management.
  - Note: admin works in the standard **Talent Recruitment Management** app; the custom Talent Management app isn't visible to the admin profile.
  - `force:relatedListSingleContainer` needs `parentFieldApiName=<Obj>.Id` + `relatedListApiName=<Rel>__r` here (`childRelationshipName` is rejected).
- `Job_Application__c.Job_Requisition__c` relationshipLabel fixed: "Job Requisitions" → "Job Applications".
- After deploying FlexiPages, reload the console tab (record pages are cached).

## Apply wizard step navigation — 2026-12-09
- Step indicator in `tmRecruitmentJobDetail` is clickable. Resume / Cover letter / Citizenship are open at any time and show ✓ when complete; **Review is locked until all three are complete**.
- Continue always advances. Continue on Citizenship (or clicking Review) with something missing goes to the first incomplete step with an error. The progress bar reflects steps completed.
- Verified as admin on Policy Advisor (not submitted).

## Home page redesign — 2026-12-09
- `tmRecruitmentHome` rebuilt with these sections:
  - Job search card under the banner (shows the live open-position count; submits to `/job-board?q=`)
  - 3 live featured openings (`getPublishedJobs`)
  - "Track my applications" strip (signed-in only)
  - How hiring works (4 steps)
  - About + stats
  - Leadership cards with an accessible "Read background" disclosure (replaces flip cards)
- **Update:** the "Find your next role" search card moved from Home to **Published Jobs** (`tmRecruitmentJobBoard`): live filter as you type, a Search jobs button, the total count, "Showing X of Y jobs" and Clear search. Home now starts at Featured openings.
- `tmRecruitmentJobBoard` reads `?q=` to prefill its filter. Clear button selector fixed (`.tm-rjb__input`).
- The banner (OmniStudio flexcard) and site header are unchanged. No Experience publish was needed.
- Verified as admin: renders desktop and mobile, search → filtered board, toggle sets aria-expanded.

## Goal
Phases 0–7 delivered the declarative TA Talent Management stack (Person Account lifecycle, recruiting + HR objects, Service Console, Flows, Experience Cloud).

**Active pivot (2026-11-23):** Enhance declarative **Recruitment Applicant** (`Recruitment_Applicant1`, `/recruitmentapplicant/s`) — move job posting search off Home onto the **Published Jobs** tab via custom LWC `tmRecruitmentJobBoard` (live filter by job name). Phase 8 TM Careers / Employee Hub LWCs remain in repo; do not gut either stack.

**Phase 8 (paused / continue after this pivot):** Create **two new Digital Experience sites** that are **functional replicas** of the plan’s applicant and employee portals — rebuilt **entirely as advanced custom LWCs** with a modern, designer-quality UI. The existing declarative sites stay as-is for comparison / fallback; do **not** gut `Recruitment_Applicant1`.

| Existing (declarative — keep) | New (LWC-first — build) |
|---|---|
| `Recruitment_Applicant1` → `/recruitmentapplicant/s` | **TM Careers** → `/tmcareers/s` |
| Employee self-service (planned audience only; no dedicated site yet) | **TM Employee Hub** → `/tmemployee/s` |

---

## Done (Phases 0–7 — do not regress)

### Phase 0
- Person Accounts already enabled; licenses documented in `docs/PHASE0_PREREQUISITES.md`
- DX project + default org configured

### Phase 1 — Data model (deployed)
Objects: `Job_Requisition__c`, `Job_Application__c`, `Interview__c`, `Offer__c`, `Employment_History__c`, `Benefit_Plan__c`, `Benefit_Election__c`, `Performance_Review__c`

**Schema caveat:** This org creates Tooling `CustomField` ghosts that Metadata retrieve returns but Schema/SOQL ignore. Source of truth = FieldDefinition. Ghost metadata quarantined under `destructive/ghost_fields/` (forceignored). Use **schema-confirmed** API names only.

Confirmed working field examples (not exhaustive):
- `Job_Requisition__c`: Publishing_Status, Published, **Job_Title**, **Salary_Range**, Department, Location, Employment_Type, Hiring_Manager, Budget, Close_Date, Description, Is_Confidential
  - `Name` = auto-number / position code (`JR-####`); portal boards display/search **`Job_Title__c`**
  - Job detail (`/job-opening`) shows description + salary range + hiring manager + position code
- `Job_Application__c`: Applicant, Job_Requisition, Status, Source, Submitted_Date, Resume_Notes, Interview_Count, Sum/Average weighted formulas
- `Offer__c`: Job_Application, Proposed_Title/Department/Compensation, Start_Date, Status, Expiration_Date, Decision_Date, Terms
- `Employment_History__c`: Employee, Effective_Date, Job_Title, Salary, Change_Reason, Department, Is_Current, Notes
- `Interview__c`: Job_Application, Interviewer, Scheduled_Start, Outcome, Score, Weight, Weighted_Score (formula), Feedback, Service_Appointment_Id

Layouts + **TM Published Jobs** list view updated to schema fields. **TM My Applications** list view (`Mine` scope) for portal.

**Person Account RTs (deployed under `PersonAccount`):**
- `TM_Applicant` (label Applicant, IsPersonType=true)
- `TM_Employee` (label Employee, IsPersonType=true)
- Inactive business placeholders `Account.Applicant` / `Account.Employee` remain — do not reuse
- Hire conversion flips to `TM_Employee` when present

**Person Account layout:** `PersonAccount-TM Person Account Layout` (Employment History + Job Applications related lists).  
**Assigned** to System Administrator, Standard User, SDO-Sales, SDO-Service for `TM_Applicant` + `TM_Employee` (minimal profile deploy via `deploy_scratch/` / `force-app-scratch/` — forceignored from normal pushes).

### Phase 2 — Security (deployed)
- Private OWD on custom objects (MD children ControlledByParent)
- Sharing rule: published requisitions → all internal users (`Publishing_Status__c = Published`)
- **Guest sharing rule:** `TM_Guest_Published_Jobs` → guest nickname `Recruitment_Applicant`
- Permission sets: `TM_HR_Recruiter`, `TM_Interviewer`, `TM_Applicant_Community`, **`TM_Guest_Job_Browse`**, **`TM_Offer_Approver`**
- Queue: `TM_New_Applications` (admin added as queue member for Omni UAT)
- Apex interviewer share: `TM_InterviewSharingService` + trigger (shares to `Interviewer__c`, else CreatedBy)
- Custom permission: `TM_Extend_Offers` (gates Status = Extended)

### Phase 3 — Service Cloud / Omni (mostly deployed)
- Console app **Talent Management** + utility bar (**History + Omni-Channel**)
- List views: **TM Published Jobs**, **TM New Applications**
- Work Type **Interview 60m** seeded
- **Deployed Omni:** Service Channel `TM_Job_Applications`, Routing Config `TM_New_Applications_Routing`
- **Presence:** `TM_HR_Presence` (capacity 8, admin profile assigned). Remaining: go Online in Console — `docs/PHASE3_SERVICE_CLOUD.md`
- Scheduler booking: Application Id in SA Description; Flow sets Scheduled_Start / SA Id / Interviewer
- **Scheduler seed (Apex):** Operating Hours `TM Interview Hours` (Mon–Fri 09–17); admin Service Resource `Anurag Kanapuram (TM)`; **Service Territory `TM Interview Territory`** + STM linked — `scripts/apex/seed_scheduler_and_knowledge.apex`
- **Knowledge FAQs (published):** `tm-how-to-apply`, `tm-interview-process`, `tm-review-offer`, `tm-benefit-elections`
- **Knowledge data category group:** `TM_Talent` (Applying / Interviews / Offers / Benefits) — assign articles in Knowledge UI if filters need categories

### Phase 4 — Automation (deployed)
Flows:
- `TM_Apply_for_Job` (Screen)
- `TM_Review_Offer` (Screen)
- **`TM_Approve_Extend_Offer` (Screen)** — approver sets Status = Extended
- `TM_Benefit_Election` (Screen)
- `TM_Performance_Review_Checkin` (Screen)
- `TM_ServiceAppointment_Create_Interview` (record-triggered; populates Interviewer, Scheduled_Start, Service_Appointment_Id)
- `TM_Sync_Requisition_Published` (Active — sets `Published__c` from Publishing_Status via ISPICKVAL)

Apex:
- `TM_EmployeeConversionService` (Offer Accepted → Employment History + Hired + deactivate community user; **flips to PersonAccount.TM_Employee**)
- `TM_EmploymentHistorySync` (push title/salary into Account.Description)
- Triggers on Interview, Offer, Employment History

Quick Actions: Apply on Requisition, Review Offer on Offer, **Approve Offer on Offer**

Validation: `TM_Extended_Requires_Permission` — only users with `TM_Extend_Offers` may set Extended

### Phase 5–7
- Portal = Experience Bundle + Flows — `docs/PHASE5_EXPERIENCE_CLOUD.md`, `docs/DECLARATIVE_UX.md`
- **Experience Bundle `Recruitment_Applicant1` retrieved + deployed** with TM pages:
  - Home → welcome CTA → **`/job-board`** (**PSA search removed**; absolute `/recruitmentapplicant/s/job-board` link)
  - Nav **Published Jobs** → public custom page **`/job-board`** hosting **`c:tmRecruitmentJobBoard`** (live title filter; full-width)
  - Job links → public **`/job-opening?recordId=`** (`c:tmRecruitmentJobDetail`) — avoid root `/job-requisition/...` (Service Not Available)
  - Object list `list-a9O` also hosts the job board LWC (guest object-list URLs remain auth-gated unless flipped Public in Builder)
  - Object pages: Job Requisition detail/related — detail embeds **`TM_Apply_for_Job`** (resolves `Applicant__c` via Contact.AccountId → User.AccountId; guests → Sign In screen — stops `REQUIRED_FIELD_MISSING: Applicant__c` fault emails)
  - **Apply via All Sites:** internal users have no Contact/Account; `TM_CareersService` find/creates a Person Account by email so Apply works in site preview
  - **Apply wizard:** Resume (file) → Cover letter (long text) → US Citizen (Yes/No) → Review; stores `Cover_Letter__c`, `US_Citizen__c`, resume File on `Job_Application__c`
  - Object pages: Offer list/detail/related (`…-a9P`) — detail embeds **`TM_Review_Offer`**
  - Custom **Help** (`/tm-help`) — Top Articles / TM FAQs
  - Custom **My Job Applications** (`/tm-applications`) — `TM_My_Applications` list view
  - Nav: Published Jobs · My Applications · Help (PSA Applications hidden)
- Guest sharing + `TM_Guest_Job_Browse` assigned to Recruitment Applicant site guest (`TM_CareersService` Apex class access added for LWC)
- Offer approval gate + `TM_Offer_Approver` assigned to admin for UAT
- Reports: folder **TM Talent Reports**
  - **TM Pipeline by Status** (CustomEntity$Job_Application__c)
  - **TM Offers by Status** (CRT `TM_Offers__c` — Metadata fields use `$` separator, e.g. `Offer__c$Status__c`)
  - **TM Headcount Hires** (CRT `TM_Employment_History__c`, Change Reason = Hire)
- Dashboard: **TM Talent Pipeline** — pipeline donut + offers donut + headcount bar
- HR/UAT checklist: `docs/PHASE6_7_HR_UAT.md`
- Smoke Apex: `scripts/apex/security_uat_checks.apex` — **PASS** (incl. UAT users, recruiter lacks Extend, approver has Extend, interviewer Manual share, territory/FAQs)
- **Extended-without-permission:** `scripts/run_extended_negative_uat.sh` — **PASS** (multi-txn strip → negative → restore). Also covered by unit test `offerExtended_blockedWithoutCustomPermission`
- **UAT users seeded** (`scripts/apex/seed_uat_users.apex`, password `TM_Uat_Pass_2026!`):
  - Recruiter (no Extend): `tm.recruiter.uat.00dfj00000pk9zreas@example.com` + `TM_HR_Recruiter` + queue
  - Approver (hiring-manager stand-in): `tm.approver.uat.00dfj00000pk9zreas@example.com` + `TM_Offer_Approver` + `TM_HR_Recruiter` + queue + `TM_Offer_Approvers` group
  - Interviewer: `tm.interviewer.uat.00dfj00000pk9zreas@example.com` + `TM_Interviewer`
- Queue membership: all `TM_HR_Recruiter` assignees via `scripts/apex/add_queue_members.apex`
- Duplicate matching rules reviewed: `Standard_PersonAccount_Match_Rule_v1_0` exists but is **Inactive** (activate in Setup if desired)

### Tests
`TM_TalentServicesTest` — **passing** (re-run 2026-11-18, **6/6** incl. interviewer share + Extended blocked without CP)

---

## Phase 8 — Modern LWC Experience replicas (IN PROGRESS)

### Intent
Rebuild the **Recruitment Applicant** and **Recruitment Employee** experiences as two **new** Digital Experience sites. Feature parity with the declarative plan; presentation and interaction model are **100% advanced LWC** (no Record Lists, no embedded Screen Flows as primary UX, no standard objectHome as the product surface).

Treat this as a **product design + engineering** engagement: experienced web designer bar for hierarchy, motion, typography, empty states, and responsive layout — not a skin over list views.

### Sites created (org)

| Site label | Network Id | URL prefix | Guest nickname | Status |
|---|---|---|---|---|
| **TM Careers** | `0DBfj000005MiPJGA0` | `/tmcareers/s` | `TM_Careers` | UnderConstruction — wire LWCs in Builder + Publish |
| **TM Employee Hub** | `0DBfj000005MhppGAC` | `/tmemployee/s` | `TM_Employee_Hub` | UnderConstruction — wire LWCs in Builder + Publish |

Source of truth for implementation details: `docs/PHASE8_LWC_EXPERIENCE.md`.

**Do not replace** `Recruitment_Applicant1`. Both stacks coexist until Phase 8 UAT signs off.

### Design system (designer brief)

Build a shared LWC design language under `c/tmDesignTokens` (CSS custom properties + utility classes) used by both sites with **audience-specific accent themes**.

**Direction — “Public Sector Modern” (not SLDS-default, not purple-gradient AI kit):**
- **Palette:** Deep slate ink (`#0F1C2E`) + cool mist backgrounds (`#F0F4F8` → soft blue-gray gradient mesh). Accent: **ocean teal** `#0D9488` (Careers) / **steel indigo** `#334E68` (Employee Hub). Success/warn/error as muted semantic tones, not neon.
- **Typography:** Distinctive pairing — display: **Fraunces** or **Source Serif 4** for hero headlines only; UI: **DM Sans** or **IBM Plex Sans** for body/controls. Load via Experience static resource or Salesforce Fonts where allowed. Avoid Salesforce Sans as the hero voice.
- **Layout:** Full-bleed hero on Careers home (edge-to-edge atmospheric photography or abstract architectural still — real visual, not flat purple wash). One composition per viewport: brand, one headline, one supporting line, one CTA group. No card grids in the hero. Interior pages: generous whitespace, 12-col max-width ~1120px, sticky slim nav.
- **Components:** Prefer bordered sections / list rows over heavy card chrome. Cards only when they wrap a primary interaction (apply, accept offer, elect benefits). Soft elevation (1 layer max). 8px spacing scale.
- **Motion (2–3 intentional):** (1) hero fade/slide-in on Careers home, (2) staggered job-row entrance, (3) status-chip / toast micro-transition. Respect `prefers-reduced-motion`.
- **Responsive:** Mobile-first; bottom sheet for apply / offer decision on small screens; filter drawer on Careers.
- **Accessibility:** WCAG 2.2 AA contrast, focus rings, skip link, live regions for async updates, semantic headings.

Document tokens + usage in `docs/PHASE8_LWC_EXPERIENCE.md` when implementation starts.

### Feature parity maps

#### A. TM Careers ≡ Recruitment Applicant replica

| Declarative capability | LWC replacement |
|---|---|
| Home Published Jobs list (`TM_Published_Jobs`) | `tmCareersHome` + `tmJobBoard` (filterable, searchable job feed) |
| Job Requisition detail + `TM_Apply_for_Job` Flow | `tmJobDetail` + `tmApplyWizard` (multi-step LWC; Apex service writes `Job_Application__c`) |
| My Applications list | `tmMyApplications` (status timeline / chips) |
| Offer detail + `TM_Review_Offer` Flow | `tmOfferReview` (accept / decline with confirmation) |
| Help / Knowledge FAQs | `tmHelpCenter` (article cards; Knowledge SOQL or ConnectApi) |
| Guest browse published only | Same guest sharing rule pattern; **new** guest user nickname for TM Careers + PS assign |
| Nav: Published Jobs · My Applications · Help | LWC theme nav / Experience nav wired to custom routes |

#### B. TM Employee Hub ≡ Recruitment Employee replica

Employee portal was planned as separate audience + stricter PS (see `docs/PHASE6_7_HR_UAT.md`). Build it as a first-class LWC site:

| Capability | LWC surface |
|---|---|
| Home / dashboard | `tmEmployeeHome` — current role, tenure, next actions |
| Employment history (own) | `tmEmploymentTimeline` — read-only career timeline from `Employment_History__c` |
| Benefits | `tmBenefitCenter` + `tmBenefitElection` — plans + election (parity with `TM_Benefit_Election`; LWC owns UX, Apex/Flow-invocable for DML if preferred) |
| Performance | `tmPerformanceHub` — own reviews / check-in status (parity with `TM_Performance_Review_Checkin` visibility for the employee) |
| Profile / contact | `tmEmployeeProfile` — Person Account self-service fields already on Applicant PS pattern |
| Help | Reuse `tmHelpCenter` with Benefits / Performance article filter |
| Auth | Authenticated employees only; **no guest**; block Applicant RT users |

### LWC inventory (build these)

**Shared**
- `tmDesignTokens` — CSS vars, typography, spacing (static resource optional)
- `tmShell` — site chrome: logo, nav, user menu, skip link
- `tmEmptyState`, `tmStatusChip`, `tmToastHost`, `tmSkeleton`
- `tmKnowledgeList` — FAQ / article feed

**Careers**
- `tmCareersApp` (root page host) · `tmCareersHome` · `tmJobBoard` · `tmJobCard` · `tmJobDetail`
- `tmApplyWizard` · `tmMyApplications` · `tmApplicationDetail` · `tmOfferReview` · `tmHelpCenter`

**Employee Hub**
- `tmEmployeeApp` · `tmEmployeeHome` · `tmEmploymentTimeline`
- `tmBenefitCenter` · `tmBenefitElection` · `tmPerformanceHub` · `tmEmployeeProfile`

Expose all via `lightningCommunity__Page` / `lightningCommunity__Default` targets (and `lightning__RecordPage` only if needed for Builder flexibility).

### Apex / services (LWC-backed)

Prefer thin `@AuraEnabled(cacheable=true)` read services + DML services that **reuse existing domain logic**:

| Class | Role |
|---|---|
| `TM_CareersService` | Published jobs, job detail, my applications, submit application (same fields as `TM_Apply_for_Job`) |
| `TM_OfferPortalService` | Load Extended offer for current user; accept/reject → call into existing conversion path (`TM_EmployeeConversionService`) |
| `TM_EmployeeHubService` | Own employment history, benefit plans/elections, performance reviews |
| `TM_KnowledgeService` | Published TM FAQ articles by UrlName / data category |

Keep sharing / FLS enforcement server-side. Do not “trust” the client for Published filters.

**Tests:** Extend `TM_TalentServicesTest` or add `TM_CareersServiceTest` / `TM_EmployeeHubServiceTest` — guest cannot see unpublished; applicant cannot read EH/Benefits/Perf; employee can read own EH/elections.

### Security & site wiring

1. **Permission sets (new):**
   - `TM_Careers_Guest` — clone pattern of `TM_Guest_Job_Browse` for Careers guest user
   - `TM_Careers_Member` — clone/extend `TM_Applicant_Community` (jobs, own apps, own offers; **zero** EH / Benefit / Performance)
   - `TM_Employee_Community` — **new** — read own `Employment_History__c`, `Benefit_Election__c`, `Benefit_Plan__c`, `Performance_Review__c`; **no** recruiter objects beyond what an employee needs; **no** guest
2. **Guest sharing:** New guest sharing rule (or clone) targeting Careers guest nickname when `Publishing_Status__c = Published`. Do not rely on Recruitment Applicant guest alone.
3. **Networks:** Create both Experience Cloud sites (Build Your Own / LWR preferred if org supports LWR; else Aura template with LWC pages). Retrieve Experience Bundles into `force-app/main/default/experiences/`.
4. **Self-reg (Careers only):** Person Account RT `TM_Applicant` + `TM_Careers_Member`.
5. **Employee membership:** Provision via hire conversion / HR — users with `TM_Employee` RT + `TM_Employee_Community`. After offer accept, deactivate Careers user (existing conversion) and provision Employee Hub access as a follow-on (document in Phase 8 cutover).
6. **Post-deploy Apex:** Extend or add `scripts/apex/post_deploy_phase8_sites.apex` to assign guest/member PS to each site’s users.

### Experience pages / routes

**TM Careers (`/tmcareers/s`)**
| Route | LWC |
|---|---|
| `/` Home | `tmCareersHome` |
| `/jobs` | `tmJobBoard` |
| `/jobs/:recordId` | `tmJobDetail` |
| `/my-applications` | `tmMyApplications` |
| `/offers/:recordId` | `tmOfferReview` |
| `/help` | `tmHelpCenter` |

**TM Employee Hub (`/tmemployee/s`)**
| Route | LWC |
|---|---|
| `/` Home | `tmEmployeeHome` |
| `/employment` | `tmEmploymentTimeline` |
| `/benefits` | `tmBenefitCenter` |
| `/performance` | `tmPerformanceHub` |
| `/profile` | `tmEmployeeProfile` |
| `/help` | `tmHelpCenter` |

Use Experience Builder custom pages that each host a single full-width LWC (flexible layout, no stacked standard Record Lists).

### Implementation order

1. Design tokens + shell + empty/skeleton primitives.
2. Apex services + unit tests (security first).
3. Careers: job board → detail → apply wizard → my applications → offer review → help.
4. Create/publish **TM Careers** site; guest + member wiring; browser UAT vs declarative site.
5. Employee Hub LWCs + `TM_Employee_Community`.
6. Create/publish **TM Employee Hub** site; provision test employee user; UAT benefits/employment/performance.
7. Docs: `docs/PHASE8_LWC_EXPERIENCE.md` (architecture, tokens, routes, UAT). Update this HANDOFF Done section when complete.
8. Optional: marketing redirect from old site after stakeholder sign-off (do not delete declarative site in Phase 8).

### Phase 8 remaining (manual Builder)

1. Experience Builder → **TM Careers** (`/tmcareers/s`): add pages and drop LWCs (`tmCareersHome`, `tmJobBoard`, `tmJobDetail`+`recordId`, `tmMyApplications`, `tmOfferReview`+`recordId`, `tmHelpCenter`). Publish.
2. Experience Builder → **TM Employee Hub** (`/tmemployee/s`): pages for home / employment / benefits / performance / profile / help with matching LWCs. Publish.
3. Members: Careers → `TM_Careers_Member` + self-reg `TM_Applicant`; Employee Hub → `TM_Employee_Community`.
4. Guest PS already assigned (`TM_Careers_Guest`). Re-run `scripts/apex/post_deploy_phase8_sites.apex` if needed.
5. Browser UAT per checklist below + `docs/PHASE8_LWC_EXPERIENCE.md`.

### Phase 8 UAT checklist

**Careers**
- [ ] Guest (incognito) sees only Published jobs on `/tmcareers/s`
- [ ] Guest blocked from Draft / unpublished (Sharing Debugger)
- [ ] Authenticated applicant applies via `tmApplyWizard`; application appears in My Applications
- [ ] Extended offer accept/reject via `tmOfferReview`; accept still runs conversion + Careers user deactivation
- [ ] Applicant cannot query Employment / Benefits / Performance
- [ ] UI: hero + job board feel modern; keyboard + reduced-motion OK

**Employee Hub**
- [ ] Unauthenticated users cannot browse Employee Hub
- [ ] Employee sees own employment timeline, can elect benefits, sees own performance records
- [ ] Applicant community user cannot access Employee Hub pages meaningfully (PS / sharing)
- [ ] UI matches design tokens; responsive on phone / desktop

### Manual leftovers from Phases 5–7 (still valid)

1. **Declarative Experience UAT:** Incognito → `/recruitmentapplicant/s` (baseline comparison).
2. **Omni go-online:** Talent Management Console → Omni Online (`TM HR Presence`).
3. **Self-reg (declarative site):** Administration → Login & Registration → Person Account RT **Applicant** + `TM_Applicant_Community`.
4. **Community accept UAT** on declarative path (and again on Careers LWC path).
5. **HR walkthrough / training.**
6. **Optional:** Map TM FAQs to `TM_Talent` categories; activate Person Account matching rule.

---

## Commands

```bash
cd "/Users/akanapuram/Documents/Salesforce Projects/Talent-Management"
sf org display --target-org public-sector
sf project deploy start --source-dir force-app --test-level RunSpecifiedTests --tests TM_TalentServicesTest
# After Phase 8 Apex/LWC exist, prefer:
# sf project deploy start --source-dir force-app --test-level RunSpecifiedTests \
#   --tests TM_TalentServicesTest,TM_CareersServiceTest,TM_EmployeeHubServiceTest

# Person Account layout assign — use force-app-scratch (deploy_scratch is forceignored)
mkdir -p force-app-scratch/profiles && cp deploy_scratch/profiles/*.xml force-app-scratch/profiles/
sf project deploy start --source-dir force-app-scratch --target-org public-sector

sf apex run --file scripts/apex/post_deploy_guest_and_approver.apex --target-org public-sector
# Phase 8: sf apex run --file scripts/apex/post_deploy_phase8_sites.apex --target-org public-sector

sf apex run --file scripts/apex/seed_uat_users.apex --target-org public-sector
sf apex run --file scripts/apex/add_queue_members.apex --target-org public-sector
sf apex run --file scripts/apex/seed_scheduler_and_knowledge.apex --target-org public-sector
sf apex run --file scripts/apex/security_uat_checks.apex --target-org public-sector
bash scripts/run_extended_negative_uat.sh public-sector
sf apex run --file scripts/apex/handoff_probe.apex --target-org public-sector
sf apex run test --class-names TM_TalentServicesTest --result-format human --wait 20
```

## Hard rules for next agent

- **Phase 8 explicitly requires custom LWCs** for TM Careers + TM Employee Hub. This overrides the old “no LWC” rule **for those two sites only**.
- Do **not** rip out or “replace in place” `Recruitment_Applicant1` / declarative Flows — keep them for baseline UAT.
- Prefer LWR Experience template if available; otherwise Aura + full-page LWCs.
- Apex OK for portal services, conversion, sharing, sync — reuse `TM_EmployeeConversionService` on offer accept.
- UI bar: treat as product design work (tokens, motion, a11y, empty states) — not default SLDS record pages.
- Do not edit the Cursor plan file; use this HANDOFF + `docs/` (add `docs/PHASE8_LWC_EXPERIENCE.md`).
- Placeholder customers only in examples (CUSTOMER_1).
- MD-child **CustomEntity$** Offer/Employment History reports return Obsolete — use CRT report types with **`$` field separators** (`Offer__c$Status__c`) and reportType `TM_Offers__c` / `TM_Employment_History__c` (note `__c` suffix). Old CustomEntity samples remain under `destructive/ui_only_reports/`.
- Never redeploy files under `destructive/ghost_fields/` — they are Metadata ghosts, not Schema fields.
- Experience object pages for a custom object need **list + detail + related list** routes together (`list|detail|relatedlist-<keyPrefix>`) **on declarative sites**. Phase 8 LWC sites use custom routes + LWCs instead.
- Do not redeploy empty MatchingRules or full Admin profile retrieves (forceignored).
- Schema-confirmed API names only; never invent fields.
