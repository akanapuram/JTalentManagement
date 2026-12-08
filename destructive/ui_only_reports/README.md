# Obsolete CustomEntity samples (do not deploy)

These reports use `CustomEntity$Offer__c` / `CustomEntity$Employment_History__c` and fail with **Report is Obsolete** in this org (MD-child custom objects).

**Working replacements** (in `force-app`):

- `TM_Talent_Reports/TM_Offers_by_Status` → reportType `TM_Offers__c`, fields like `Offer__c$Status__c`
- `TM_Talent_Reports/TM_Headcount_Hires` → reportType `TM_Employment_History__c`, fields like `Employment_History__c$Change_Reason__c`

Keep this folder as a reference of what *not* to redeploy.
