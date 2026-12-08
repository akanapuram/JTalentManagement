/**
 * Syncs current employment title into Account.Description (schema-safe summary).
 * Employment_History__c remains source of truth for salary/title.
 */
public with sharing class TM_EmploymentHistorySync {
    public static void syncCurrentToAccount(List<Employment_History__c> records) {
        if (records == null || records.isEmpty()) {
            return;
        }
        Map<Id, Employment_History__c> latestByEmployee = new Map<Id, Employment_History__c>();
        for (Employment_History__c history : records) {
            if (history.Employee__c != null) {
                latestByEmployee.put(history.Employee__c, history);
            }
        }
        if (latestByEmployee.isEmpty()) {
            return;
        }

        List<Account> updates = new List<Account>();
        for (Id employeeId : latestByEmployee.keySet()) {
            Employment_History__c history = latestByEmployee.get(employeeId);
            updates.add(new Account(
                Id = employeeId,
                Description = 'Employee | ' + history.Job_Title__c + ' | ' + String.valueOf(history.Salary__c)
            ));
        }
        update updates;
    }
}
