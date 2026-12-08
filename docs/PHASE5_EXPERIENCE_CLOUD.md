# Phase 5 — Experience Cloud (declarative)

Prefer standard Experience Builder components + Screen Flows. Exception: Published Jobs list uses custom LWC `tmRecruitmentJobBoard` (name filter).

## Site

Prefer existing Public Sector site **Recruitment Applicant** (`Recruitment_Applicant1`, `/recruitmentapplicant/s`).

Network Id: `0DBfj000005E9LnGAK` · ExperienceBundle: `Recruitment_Applicant1` (source under `force-app/main/default/experiences/`).

## Guest access (deployed)

| Asset | Purpose |
|---|---|
| Guest sharing rule `TM_Guest_Published_Jobs` | Read share when `Publishing_Status__c = Published` → guest nickname `Recruitment_Applicant` |
| Permission set `TM_Guest_Job_Browse` | Object/field read on Job Requisition (no Budget / Hiring Manager / Confidential) |
| Post-deploy Apex | `scripts/apex/post_deploy_guest_and_approver.apex` assigns PS to site guest |

After deploy:

```bash
sf apex run --file scripts/apex/post_deploy_guest_and_approver.apex --target-org public-sector
```

## Pages (Experience Bundle — deployed)

Digital Experiences → Recruitment Applicant → Builder (verify / tweak after deploy):

| Page / route | Components |
|---|---|
| Home | Welcome CTA → **Published Jobs** (PSA job search removed) |
| Job Requisition list (`/job-requisition…`, keyPrefix `a9O`) | **`c:tmRecruitmentJobBoard`** — live filter by job name |
| Job Requisition detail/related | record detail + Flow **`TM_Apply_for_Job`** |
| Offer list/detail/related (`/offer…`, keyPrefix `a9P`) | record detail + Flow **`TM_Review_Offer`** |
| My Job Applications (`/tm-applications`) | Record List → Job Application → **TM My Applications** |
| Help (`/tm-help`) | Top Articles (TM FAQs UrlNames `tm-how-to-apply`, `tm-interview-process`, `tm-review-offer`, `tm-benefit-elections`) |

Nav menu **Default Navigation**: Published Jobs · My Applications · Help.

**Deploy tip:** Custom object Experience pages must ship **list + detail + related list** together. List views must not include `sfdcHiddenRegion` / SEO.

Publish the site in Builder if the live site still shows the previous navigation.

## Self-registration

1. Workspace → Administration → Login & Registration.
2. Enable self-reg → **Person Account**.
3. Assign permission set **TM_Applicant_Community**.
4. Profile: community member profile for the site (not Guest).
5. Prefer Person Account record types **Applicant** (`TM_Applicant`) and **Employee** (`TM_Employee`) — both deployed with `IsPersonType=true`. Do not use inactive business placeholders.
6. On offer accept, `TM_EmployeeConversionService` flips the Person Account to **Employee** (`TM_Employee`).

## Audiences

- **Guest:** Published Jobs list only (guest sharing rule + `TM_Guest_Job_Browse`).
- **Authenticated Applicant:** Apply Flow, My Job Applications, Review Offer (`TM_Applicant_Community`).
- Never expose Employment History / Benefits / Performance objects to community profiles.

## UAT checks

- [ ] Incognito guest can see Published requisitions only.
- [ ] Guest cannot open Draft / In Review / Closed requisitions (Sharing Debugger).
- [ ] Authenticated applicant can Apply; Review Offer when Status = Extended.
- [ ] Applicant cannot read Employment_History__c / Benefit_Election__c / Performance_Review__c.
