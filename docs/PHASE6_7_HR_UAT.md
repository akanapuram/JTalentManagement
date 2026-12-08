# Phase 6–7 — HR ops, UAT, cutover

## Phase 6 (declarative HR)

- Employment History related list on Person Account (HR console).
- Screen Flows: `TM_Benefit_Election`, `TM_Performance_Review_Checkin`.
- **Offer approval:** create Offer as **Pending Approval** → approver runs **Approve Offer** (`TM_Approve_Extend_Offer`) → Status = **Extended**. Requires permission set **TM Offer Approver** (custom permission `TM_Extend_Offers`). Validation blocks manual Extended without that permission.
- **Reports / dashboard (deployed):**
  - Folder **TM Talent Reports**: **TM Pipeline by Status**, **TM Offers by Status**, **TM Headcount Hires**
  - Dashboard **TM Talent Pipeline** — pipeline donut + offers donut + headcount bar
  - CRTs: `TM_Offers__c`, `TM_Employment_History__c`, `TM_Apps_with_Offers__c`, `TM_Accounts_with_EH__c`
  - CRT Metadata tip: use `$` field separators (`Offer__c$Status__c`) and reportType with `__c` suffix. Do **not** use `CustomEntity$Offer__c` / `CustomEntity$Employment_History__c` (Obsolete). Samples of failed CustomEntity reports remain under `destructive/ui_only_reports/`.
  - Person Account RTs **Applicant** / **Employee** (`TM_Applicant` / `TM_Employee`, IsPersonType) are deployed; hire conversion flips to Employee.
  - Layout **TM Person Account Layout** assigned to System Administrator, Standard User, SDO-Sales, SDO-Service for `TM_Applicant` / `TM_Employee`.
  - Experience Bundle pages + nav for Published Jobs / Apply / Review Offer / Help deployed — browser UAT still required.
  - UAT users: `scripts/apex/seed_uat_users.apex` (Recruiter / Approver / Interviewer). Extended-negative: `scripts/run_extended_negative_uat.sh`.
- Optional employee self-service: separate Experience audience + stricter permission set (not Applicant).
- Smoke Apex: `scripts/apex/security_uat_checks.apex` · Queue: `scripts/apex/add_queue_members.apex` · Scheduler/Knowledge/Territory: `scripts/apex/seed_scheduler_and_knowledge.apex`

## Phase 7 checklist

- [ ] Guest cannot open unpublished requisitions (Sharing Debugger / Experience).
- [x] Applicant PS has no Employment_History / Benefit / Performance CRUD (smoke Apex PASS).
- [x] Interviewer Manual share on Job Application (smoke + unit test PASS 2026-11-18). Optional: re-verify as interviewer login.
- [x] Offer cannot be set to Extended without `TM_Extend_Offers` (`run_extended_negative_uat.sh` + unit test PASS 2026-11-18).
- [x] Approve Offer → Extended → Accept creates Employment History + Application = Hired (smoke Apex PASS). Community user deactivation: verify with real portal user.
- [x] Duplicate Person Account matching rules reviewed — `Standard_PersonAccount_Match_Rule_v1_0` present, **Inactive** (activate in Setup if desired).
- [ ] Train HR on: publish requisition, Omni queue, Scheduler booking (Application Id in Description), offer Pending Approval → Approve Offer → candidate accept.
- [x] Run `sf apex run --file scripts/apex/security_uat_checks.apex --target-org public-sector` (PASS 2026-11-18; UAT users + territory + interviewer share).

## Org note — custom field materialization

This Public Sector trial sometimes creates Tooling `CustomField` rows that do not appear in Schema/FieldDefinition. Automation uses **schema-confirmed** fields only (required/core fields). Prefer adding optional fields via Setup UI if Metadata deploy ghosts again.
