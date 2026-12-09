// Links existing application files to each applicant's Person Account (idempotent).
Set<Id> appIds = new Map<Id, Job_Application__c>([SELECT Id FROM Job_Application__c]).keySet();
TM_RecruitingIntegrity.linkFilesToApplicants(appIds);
System.debug('Backfill complete for ' + appIds.size() + ' applications');
