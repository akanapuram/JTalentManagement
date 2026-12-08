# Talent Management (Public Sector org)

Low-code Salesforce Talent Management build against org alias **`public-sector`**.

## Principles

- **Declarative first:** Flows, List Views, Quick Actions, Experience Builder standard components.
- **No custom LWCs** (removed `tmOpenPositions`).
- **Apex only** for conversion, employment sync, and interviewer sharing.

## Deploy

```bash
sf config set target-org public-sector
sf project deploy start --source-dir force-app --test-level RunSpecifiedTests --tests TM_TalentServicesTest
```

## Docs

- [Phase 0 prerequisites](docs/PHASE0_PREREQUISITES.md)
- [Declarative UX](docs/DECLARATIVE_UX.md)
- [Service Cloud / Omni / Scheduler](docs/PHASE3_SERVICE_CLOUD.md)
- [Experience Cloud](docs/PHASE5_EXPERIENCE_CLOUD.md)
- [HR + UAT](docs/PHASE6_7_HR_UAT.md)
