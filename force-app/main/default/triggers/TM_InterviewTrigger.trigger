trigger TM_InterviewTrigger on Interview__c (after insert) {
    if (Trigger.isAfter && Trigger.isInsert) {
        TM_InterviewSharingService.shareWithInterviewer(Trigger.new);
        TM_RecruitingIntegrity.advanceOnInterview(Trigger.new);
    }
}
