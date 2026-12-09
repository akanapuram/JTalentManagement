trigger TM_JobApplicationTrigger on Job_Application__c (before insert, before update) {
    TM_RecruitingIntegrity.preventDuplicateOpenApplications(
        Trigger.new, Trigger.isUpdate ? Trigger.oldMap : null
    );
}
