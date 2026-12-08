# Phase 3 — Service Cloud, Omni, Scheduler, Knowledge

## Deployed

- Lightning Console app: **Talent Management**
- Queue: **TM New Applications** (`Job_Application__c`) — wired to routing config
- Service Channel: **TM Job Applications** (`Job_Application__c`)
- Routing Config: **TM New Applications Routing** (Least Active, priority 1, weight 1, push timeout 60)
- List view: **TM New Applications** (Status = Submitted)
- Utility bar: History + **Omni-Channel** (`runtime_service_omnichannel:omniWidget`)

## Manual org steps (declarative)

### Omni-Channel (remaining)
1. Setup → Omni-Channel Settings → confirm Omni-Channel enabled (and Status-Based Capacity if prompted).
2. Setup → Queues → **TM New Applications** → add HR users / public groups as queue members (`scripts/apex/add_queue_members.apex` for current user).
3. Presence Configuration **TM HR Presence** is deployed (admin profile assigned, capacity 8). Assign additional HR profiles/users in Setup if needed.
4. Open **Talent Management** Console → Omni widget → go Online — Submitted apps owned by / routed to the queue should appear.

### Salesforce Scheduler
1. Work Type **Interview 60m** — present.
2. Operating Hours **TM Interview Hours** (Mon–Fri 09:00–17:00) — seeded via `scripts/apex/seed_scheduler_and_knowledge.apex`.
3. Service Resource for admin (`… (TM)`) — seeded by same script.
4. **Service Territory `TM Interview Territory`** + member linked to admin SR / OH — same seed script (idempotent).
5. When booking, put Job Application Id in Service Appointment **Description** so Flow `TM_ServiceAppointment_Create_Interview` creates `Interview__c`.

### Knowledge
1. Org already has Knowledge articles.
2. **Data category group `TM_Talent`** deployed (Applying / Interviews / Offers / Benefits) — assign articles in Knowledge UI if needed.
3. **TM FAQs published** (UrlNames `tm-how-to-apply`, `tm-interview-process`, `tm-review-offer`, `tm-benefit-elections`) — seed script above. Experience Help page (`/tm-help`) uses Top Articles (no LWC).
