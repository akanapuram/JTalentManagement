/**
 * Shares parent Job Application with the Interviewer__c user (fallback: CreatedBy)
 * when Interview is inserted. Interview detail access follows ControlledByParent.
 */
public with sharing class TM_InterviewSharingService {
    public static void shareWithInterviewer(List<Interview__c> interviews) {
        if (interviews == null || interviews.isEmpty()) {
            return;
        }

        List<Job_Application__Share> applicationShares = new List<Job_Application__Share>();
        Set<String> dedupe = new Set<String>();

        for (Interview__c interview : interviews) {
            if (interview.Job_Application__c == null) {
                continue;
            }
            Id shareTo = interview.Interviewer__c != null
                ? interview.Interviewer__c
                : interview.CreatedById;
            if (shareTo == null) {
                continue;
            }
            String key = String.valueOf(interview.Job_Application__c) + ':' + String.valueOf(shareTo);
            if (dedupe.contains(key)) {
                continue;
            }
            dedupe.add(key);

            Job_Application__Share aShare = new Job_Application__Share();
            aShare.ParentId = interview.Job_Application__c;
            aShare.UserOrGroupId = shareTo;
            aShare.AccessLevel = 'Edit';
            aShare.RowCause = Schema.Job_Application__Share.RowCause.Manual;
            applicationShares.add(aShare);
        }

        if (!applicationShares.isEmpty()) {
            Database.insert(applicationShares, false);
        }
    }
}
