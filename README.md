# Talent Management (Public Sector org)

Salesforce Talent Management build for a public-sector agency: **Job Requisitions → Applications → Interviews → Offers → Employment**, modelled on Person Accounts.

| | |
|---|---|
| Org alias | `public-sector` (`00Dfj00000pK9zREAS`) |
| Active portal | **Recruitment Applicant** → `/recruitmentapplicant/s` |
| Paused portals | TM Careers (`/tmcareers/s`), TM Employee Hub (`/tmemployee/s`) (Phase 8) |
| Detailed status | [`HANDOFF.md`](HANDOFF.md) |

## Approach

- **Declarative where it fits.** Flows, list views, quick actions, reports and the Service Console handle internal HR work.
- **Custom LWCs for the applicant experience.** Job board, job detail and the apply wizard on the Recruitment Applicant site are custom LWCs backed by Apex services.
- **Apex for logic that has to run on the server.** Portal read/submit services, offer → employment conversion, employment sync and interviewer sharing.
- **Use API names confirmed in the schema.** See *Known caveats* below.

## Architecture

### Data model
| Object | Purpose |
|---|---|
| `Job_Requisition__c` | Position. `Name` = auto-number position code (`JR-####`); `Job_Title__c` is the display title. Published when `Publishing_Status__c = Published` (synced to `Published__c`). |
| `Job_Application__c` | Applicant (Person Account) × requisition. Stores `Status__c`, `Source__c`, `Submitted_Date__c`, `Cover_Letter__c`, `US_Citizen__c`; resume attached as a File. |
| `Interview__c` | Scheduled interview with weighted scoring. |
| `Offer__c` | Offer lifecycle (Draft → Extended → Accepted/Declined). |
| `Employment_History__c` | Hire and job-change history. |
| `Benefit_Plan__c`, `Benefit_Election__c`, `Performance_Review__c` | HR / employee self-service. |

Person Account record types: `TM_Applicant`, `TM_Employee` (accepting an offer flips the applicant to employee).

### Apex
| Class | Role |
|---|---|
| `TM_CareersService` | Published jobs, job detail, my applications, `hasOpenApplication`, `submitApplication` (validates materials, blocks duplicate open applications, attaches resume) |
| `TM_OfferPortalService` | Portal offer review / decision |
| `TM_EmployeeHubService`, `TM_KnowledgeService`, `TM_PortalUserContext` | Phase 8 portal services |
| `TM_EmployeeConversionService` | Offer Accepted → Employment History + Hired + record-type flip |
| `TM_EmploymentHistorySync` | Pushes title/salary onto the Account |
| `TM_InterviewSharingService` | Shares interviews to the interviewer |
| `TM_RecruitingIntegrity` | Trigger-level integrity: one open application per applicant+requisition, one active offer per application, no offers on closed applications, forward-only status roll-forward, resume linked to the applicant |
| Triggers | `TM_JobApplicationTrigger`, `TM_InterviewTrigger`, `TM_OfferTrigger`, `TM_EmploymentHistoryTrigger` |

### Flows
`TM_Apply_for_Job` (screen; object-page embed), `TM_Review_Offer`, `TM_Approve_Extend_Offer`, `TM_Benefit_Election`, `TM_Performance_Review_Checkin`, `TM_ServiceAppointment_Create_Interview` (record-triggered), `TM_Sync_Requisition_Published`.

### Internal HR surface
Talent Management console app (Omni-Channel, History), list views (TM Published Jobs, TM New Applications), queue `TM_New_Applications`, reports in **TM Talent Reports**, dashboard **TM Talent Pipeline**.

## Recruitment Applicant site

| Route | Content |
|---|---|
| `/` Home | `tmRecruitmentHome`: welcome + CTA to the job board |
| `/job-board` (nav: **Published Jobs**) | `tmRecruitmentJobBoard`: live search by job title |
| `/job-opening?recordId=<JobReqId>` | `tmRecruitmentJobDetail`: title, salary, hiring manager, position code, description + apply wizard |
| `/tm-applications` (nav: **My Applications**) | `TM_My_Applications` list view |
| `/tm-help` (nav: **Help**) | TM FAQs (Knowledge) |

Link job rows to `/job-opening?recordId=`, not the standard `/job-requisition/...` object route.

### Apply wizard (`tmRecruitmentJobDetail`)
1. **Resume**: drag and drop or browse; PDF/DOC/DOCX, ≤ 2 MB.
2. **Cover letter**: required.
3. **US citizen**: Yes / No.
4. **Review**: edit any step, then submit.

On submit, `TM_CareersService.submitApplication` creates the `Job_Application__c` (Status *Submitted*, Source *Career Site*) and attaches the resume. If the user has already applied to the job, the page shows an "already applied" state instead of the wizard.

**Testing as admin:** internal users have no community Contact, so the service finds (or creates) a Person Account matched on the user's email. Open the site through *All Sites → Recruitment Applicant* (or the site URL while logged in) and apply as normal.

### Phase 8 (paused)
`tmCareersHome`, `tmJobBoard`, `tmJobDetail`, `tmApplyWizard`, `tmMyApplications`, `tmOfferReview`, `tmHelpCenter`, `tmEmployee*`, `tmBenefitCenter`, `tmPerformanceHub`, shared `tmShell` / `tmStatusChip` / `tmSkeleton` / `tmEmptyState`. They are in source but not wired to a live site. See `docs/PHASE8_LWC_EXPERIENCE.md`. Leave `Recruitment_Applicant1` in place.

## Deploy and test

```bash
sf config set target-org public-sector

# Targeted deploy (preferred)
sf project deploy start \
  --source-dir force-app/main/default/classes/TM_CareersService.cls \
  --source-dir force-app/main/default/classes/TM_PortalServicesTest.cls \
  --source-dir force-app/main/default/lwc/tmRecruitmentJobDetail \
  --test-level RunSpecifiedTests --tests TM_PortalServicesTest --tests TM_TalentServicesTest

# Run tests
sf apex run test --class-names TM_PortalServicesTest --class-names TM_TalentServicesTest \
  --result-format human --wait 20

# Only after nav / theme / page changes in the Experience bundle
sf community publish --name "Recruitment Applicant"
```

Seed and UAT scripts live in `scripts/apex/` (`seed_job_titles`, `seed_job_posting_details`, `seed_uat_users`, `seed_scheduler_and_knowledge`, `security_uat_checks`, …). Run them with `sf apex run --file <script>`.

Don't run a full-org retrieve (it's a shared SDO org). If you need parity, retrieve only TM metadata.

## Smoke test (admin)
1. `/job-board` → search a title → open a job.
2. Start application → upload resume → cover letter → citizenship → review → submit.
3. Check that the success state appears; reloading the job shows "already applied".
4. `/tm-applications` lists the new application; the record has a resume File, cover letter and citizenship.

## Known caveats
- **Ghost fields:** this org returns Tooling `CustomField`s that Schema/SOQL ignore. Quarantined in `destructive/ghost_fields/` (forceignored); never redeploy.
- **Reports on MD children:** use custom report types (`TM_Offers__c`, `TM_Employment_History__c`) with `$` field separators.
- Profiles / matching rules / full admin profile retrieves are forceignored.
- Guest and community-user apply paths are not part of the current admin-only build.

## Docs
- [`HANDOFF.md`](HANDOFF.md): current state and next steps
- [Phase 0 prerequisites](docs/PHASE0_PREREQUISITES.md) · [Declarative UX](docs/DECLARATIVE_UX.md) · [Service Cloud / Omni](docs/PHASE3_SERVICE_CLOUD.md) · [Experience Cloud](docs/PHASE5_EXPERIENCE_CLOUD.md) · [HR + UAT](docs/PHASE6_7_HR_UAT.md) · [Phase 8 LWC](docs/PHASE8_LWC_EXPERIENCE.md)
