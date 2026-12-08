# Declarative UX (Low-Code / No LWC)

Custom LWCs are intentionally **not** used. Portal and HR UX is Flows + List Views + standard Experience Cloud components + Apex only where sharing/conversion requires it.

## Open Positions (Portal)

1. Use Experience Cloud **Record List** or **List View** component.
2. Object: `Job_Requisition__c`
3. List view: **TM Published Jobs** (`Publishing_Status__c = Published`)
4. On Job Requisition detail, expose quick action **Apply for Job** (`TM_Apply_for_Job` Screen Flow).

Existing site to extend: `Recruitment_Applicant1` (`/recruitmentapplicant/s`).

## Apply / Offer

| Action | Declarative asset |
|---|---|
| Apply | Screen Flow `TM_Apply_for_Job` + Quick Action on Job Requisition |
| Approve / extend offer | Screen Flow `TM_Approve_Extend_Offer` + Quick Action **Approve Offer** (requires `TM_Offer_Approver`) |
| Review offer (candidate) | Screen Flow `TM_Review_Offer` + Quick Action on Offer |
| Benefit election | Screen Flow `TM_Benefit_Election` (HR) |
| Performance check-in | Screen Flow `TM_Performance_Review_Checkin` (manager) |

## HR Console

- App: **Talent Management** (Lightning Console)
- Tabs: Requisitions, Applications, Interviews, Offers, Employment History, Benefits, Performance
- Queue list view: **TM New Applications** (Submitted) for Omni / queue work

## Apex retained (no UI)

| Class | Why Apex (not Flow) |
|---|---|
| `TM_EmployeeConversionService` | Offer accept → Employment History + community user deactivation |
| `TM_EmploymentHistorySync` | Push title/salary summary to Account.Description |
| `TM_InterviewSharingService` | Explicit interviewer share on Job Application (role hierarchy is upward-only) |
