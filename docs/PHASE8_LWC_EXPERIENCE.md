# Phase 8 — Modern LWC Experience sites

## Sites (org)

| Label | Network | URL prefix | Guest nickname |
|---|---|---|---|
| **TM Careers** | `0DBfj000005MiPJGA0` | `/tmcareers/s` | `TM_Careers` |
| **TM Employee Hub** | `0DBfj000005MhppGAC` | `/tmemployee/s` | `TM_Employee_Hub` (auth-only; no job browse) |

Template: **Build Your Own (LWR)**. Declarative `Recruitment_Applicant1` remains unchanged.

## Design system

- Static resource: `tmPortalStyles` (CSS variables + Fraunces / DM Sans)
- Theme classes: `tm-theme-careers` (teal accent) · `tm-theme-employee` (steel indigo)
- Shell: `c/tmShell` loads styles once; page LWCs compose inside it

## LWC pages

**Careers:** `tmCareersHome`, `tmJobBoard`, `tmJobDetail` (+ `tmApplyWizard`), `tmMyApplications`, `tmOfferReview`, `tmHelpCenter`

**Employee Hub:** `tmEmployeeHome`, `tmEmploymentTimeline`, `tmBenefitCenter`, `tmPerformanceHub`, `tmEmployeeProfile`, `tmHelpCenter` (theme=`employee`)

**Shared primitives:** `tmEmptyState`, `tmStatusChip`, `tmSkeleton`

## Apex

| Class | Role |
|---|---|
| `TM_CareersService` | Published jobs, apply, my applications |
| `TM_OfferPortalService` | Extended offers + Accept/Decline (elevated DML) |
| `TM_EmployeeHubService` | Dashboard, EH, benefits, performance, profile |
| `TM_KnowledgeService` | TM FAQ articles (soft-fail if Knowledge unavailable) |
| `TM_PortalServicesTest` | Portal service coverage |

## Permission sets

- `TM_Careers_Guest` — guest job browse
- `TM_Careers_Member` — applicant member (clone of Applicant Community)
- `TM_Employee_Community` — own EH / benefits / performance

Guest sharing: `TM_Careers_Guest_Published_Jobs` → guest `TM_Careers`.

## Builder wiring (required after deploy)

For each site in Experience Builder:

1. Create custom pages / routes: Careers — `/`, `/jobs`, `/jobs/:recordId` (or record page), `/my-applications`, `/offers/:recordId`, `/help`. Employee — `/`, `/employment`, `/benefits`, `/performance`, `/profile`, `/help`.
2. Drop the matching LWC full-width on each page (`recordId` expression `{!recordId}` on detail/offer pages).
3. Set theme / branding lightly; LWCs own the chrome via `tmShell`.
4. **Publish** the site.
5. Administration → Members: profiles + assign PS above. Careers: enable self-reg → Person Account RT `TM_Applicant` + `TM_Careers_Member`.
6. Run `sf apex run --file scripts/apex/post_deploy_phase8_sites.apex --target-org public-sector`.

## Deploy

```bash
sf project deploy start --source-dir force-app --test-level RunSpecifiedTests \
  --tests TM_TalentServicesTest,TM_PortalServicesTest --target-org public-sector
sf apex run --file scripts/apex/post_deploy_phase8_sites.apex --target-org public-sector
```
