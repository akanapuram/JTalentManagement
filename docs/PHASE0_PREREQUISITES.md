# Phase 0 — Prerequisites, Licensing, and Guardrails

**Org:** `public-sector` (`00Dfj00000pK9zREAS`)  
**Instance:** https://trailsignup-9deedb54c436c2.my.salesforce.com  
**Verified:** 2026-11-17

## 1. Person Accounts

| Check | Result |
|---|---|
| Person Accounts enabled | **Yes** (Account.IsPersonAccount available) |
| Existing Person Account RTs | `PersonAccount`, `SDO_PersonAccounts` |
| Talent RTs to add | `Applicant`, `Employee` (custom) |

Person Accounts are already enabled in this Public Sector trial — no irreversible enablement request required.

## 2. License matrix

| Persona | License | Available | Used | Notes |
|---|---|---|---|---|
| HR / Recruiter | Salesforce + Service Cloud feature | SF 550 / SC 30 | 74 / 0 | Assign Service Cloud permission set for Omni |
| Interviewer | Salesforce Platform | 50 | 1 | Scheduler Service Resource |
| Applicant | Customer Community / Plus | CC 40, CCP 90 | 0 / 14 | Prefer CCP for Sharing Sets if needed |
| Knowledge | Present in org | Knowledge articles exist | — | Use existing Knowledge |
| Scheduler | Present | WorkType records exist | — | Add Interview work type |

## 3. DevOps baseline

- DX project: `Talent-Management` (sourceApiVersion 62.0)
- Default org alias: `public-sector`
- Deploy via `sf project deploy start --target-org public-sector`
- No Named Credentials required for MVP (resume = Salesforce Files)

## 4. Compliance / PII guardrails

| Topic | Approach |
|---|---|
| Resume storage | Salesforce Files on `Job_Application__c` |
| Compensation / offers | Private custom objects only (`Offer__c`, `Employment_History__c`) |
| Community exposure | Applicant FLS excludes Employee/HR fields; deactivate community user on hire |
| Guest access | Guest User Sharing Rules for Published requisitions only; Secure Guest User Access |
| Encryption | Do not store SSN/bank on Account in MVP; revisit Shield if required |
| Retention | Document retention with HR; delete/archive rejected applications per policy |

## Exit criteria status

- [x] Person Accounts available in environment
- [x] Licenses documented and sufficient for persona test users
- [x] Encryption/PII approach written down
- [x] DX project + target org configured
