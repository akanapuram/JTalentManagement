/**
 * Hire conversion using schema-confirmed fields only.
 * Employment_History__c is the compensation/title source of truth.
 * Deactivates Applicant community users on accept.
 * Flips Person Account RT to Employee when an IsPersonType Employee RT exists.
 */
public without sharing class TM_EmployeeConversionService {
    public static void convertOnOfferAccepted(List<Offer__c> offers) {
        if (offers == null || offers.isEmpty()) {
            return;
        }

        Set<Id> applicationIds = new Set<Id>();
        for (Offer__c offer : offers) {
            if (offer.Status__c == 'Accepted' && offer.Job_Application__c != null) {
                applicationIds.add(offer.Job_Application__c);
            }
        }
        if (applicationIds.isEmpty()) {
            return;
        }

        Map<Id, Job_Application__c> applications = new Map<Id, Job_Application__c>([
            SELECT Id, Applicant__c, Status__c
            FROM Job_Application__c
            WHERE Id IN :applicationIds
        ]);

        Id employeePersonRtId = employeePersonRecordTypeId();

        List<Job_Application__c> appsToUpdate = new List<Job_Application__c>();
        List<Employment_History__c> histories = new List<Employment_History__c>();
        Set<Id> personAccountIds = new Set<Id>();
        List<Account> accountsToUpdate = new List<Account>();

        for (Offer__c offer : offers) {
            if (offer.Status__c != 'Accepted') {
                continue;
            }
            Job_Application__c app = applications.get(offer.Job_Application__c);
            if (app == null || app.Applicant__c == null) {
                continue;
            }
            personAccountIds.add(app.Applicant__c);
            appsToUpdate.add(new Job_Application__c(Id = app.Id, Status__c = 'Hired'));

            Account accountUpdate = new Account(
                Id = app.Applicant__c,
                Description = 'Employee | ' + offer.Proposed_Title__c + ' | Start ' + String.valueOf(offer.Start_Date__c)
            );
            if (employeePersonRtId != null) {
                accountUpdate.RecordTypeId = employeePersonRtId;
            }
            accountsToUpdate.add(accountUpdate);

            histories.add(new Employment_History__c(
                Employee__c = app.Applicant__c,
                Effective_Date__c = offer.Start_Date__c,
                Job_Title__c = offer.Proposed_Title__c,
                Salary__c = offer.Proposed_Compensation__c,
                Change_Reason__c = 'Hire'
            ));
        }

        if (!appsToUpdate.isEmpty()) {
            update appsToUpdate;
        }
        if (!accountsToUpdate.isEmpty()) {
            update accountsToUpdate;
        }
        if (!histories.isEmpty()) {
            insert histories;
        }

        deactivateCommunityUsers(personAccountIds);
        closeCompetingApplications(personAccountIds, applicationIds);
    }

    /**
     * Prefer Person Account Employee RTs: TM_Employee, then DeveloperName/Name Employee.
     * Returns null when only business (non-person) placeholder RTs exist.
     */
    @TestVisible
    private static Id employeePersonRecordTypeId() {
        List<RecordType> preferred = [
            SELECT Id
            FROM RecordType
            WHERE SObjectType = 'Account'
              AND IsPersonType = true
              AND IsActive = true
              AND DeveloperName = 'TM_Employee'
            LIMIT 1
        ];
        if (!preferred.isEmpty()) {
            return preferred[0].Id;
        }
        List<RecordType> rts = [
            SELECT Id, DeveloperName, Name
            FROM RecordType
            WHERE SObjectType = 'Account'
              AND IsPersonType = true
              AND IsActive = true
              AND (DeveloperName = 'Employee' OR Name = 'Employee')
            LIMIT 1
        ];
        return rts.isEmpty() ? null : rts[0].Id;
    }

    private static void closeCompetingApplications(Set<Id> applicantIds, Set<Id> hiredApplicationIds) {
        List<Job_Application__c> openApps = [
            SELECT Id, Status__c
            FROM Job_Application__c
            WHERE Applicant__c IN :applicantIds
              AND Id NOT IN :hiredApplicationIds
              AND Status__c NOT IN ('Hired', 'Rejected', 'Withdrawn')
        ];
        for (Job_Application__c app : openApps) {
            app.Status__c = 'Withdrawn';
        }
        if (!openApps.isEmpty()) {
            update openApps;
        }
    }

    @TestVisible
    private static void deactivateCommunityUsers(Set<Id> accountIds) {
        if (accountIds.isEmpty()) {
            return;
        }
        List<User> communityUsers = [
            SELECT Id, IsActive
            FROM User
            WHERE AccountId IN :accountIds
              AND IsActive = true
              AND UserType IN ('CspLitePortal', 'PowerCustomerSuccess', 'CustomerSuccess')
        ];
        for (User communityUser : communityUsers) {
            communityUser.IsActive = false;
        }
        if (!communityUsers.isEmpty()) {
            update communityUsers;
        }
    }
}
