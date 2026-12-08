trigger TM_EmploymentHistoryTrigger on Employment_History__c (after insert, after update) {
    TM_EmploymentHistorySync.syncCurrentToAccount(Trigger.new);
}
