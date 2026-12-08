@IsTest
private class TM_TalentServicesTest {
    private static Id personAccountRtId() {
        List<RecordType> rts = [
            SELECT Id FROM RecordType
            WHERE SObjectType = 'Account' AND IsPersonType = true AND IsActive = true
            LIMIT 1
        ];
        return rts.isEmpty() ? null : rts[0].Id;
    }

    @TestSetup
    static void setupData() {
        Account person = new Account(
            FirstName = 'Test',
            LastName = 'Applicant',
            PersonEmail = 'test.applicant@example.com'
        );
        Id rtId = personAccountRtId();
        if (rtId != null) {
            person.RecordTypeId = rtId;
        }
        insert person;

        Job_Requisition__c req = new Job_Requisition__c(
            Publishing_Status__c = 'Published'
        );
        insert req;

        insert new Job_Application__c(
            Applicant__c = person.Id,
            Job_Requisition__c = req.Id,
            Status__c = 'Submitted'
        );
    }

    @IsTest
    static void interviewSharing_createsInterview() {
        Job_Application__c app = [SELECT Id FROM Job_Application__c LIMIT 1];
        Test.startTest();
        insert new Interview__c(
            Job_Application__c = app.Id,
            Interviewer__c = UserInfo.getUserId()
        );
        Test.stopTest();
        System.assertEquals(1, [SELECT COUNT() FROM Interview__c WHERE Job_Application__c = :app.Id]);
    }

    @IsTest
    static void interviewSharing_sharesApplicationWithInterviewer() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User interviewer = new User(
            FirstName = 'Int',
            LastName = 'ShareTest',
            Alias = 'intsh',
            Email = 'int.share.' + System.currentTimeMillis() + '@example.com',
            Username = 'int.share.' + System.currentTimeMillis() + '@example.com',
            CommunityNickname = 'int_share_' + String.valueOf(System.currentTimeMillis()),
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert interviewer;

        Job_Application__c app = [SELECT Id FROM Job_Application__c LIMIT 1];
        Test.startTest();
        insert new Interview__c(
            Job_Application__c = app.Id,
            Interviewer__c = interviewer.Id
        );
        Test.stopTest();

        System.assertEquals(1, [
            SELECT COUNT() FROM Job_Application__Share
            WHERE ParentId = :app.Id
              AND UserOrGroupId = :interviewer.Id
              AND RowCause = 'Manual'
        ]);
    }

    @IsTest
    static void offerExtended_blockedWithoutCustomPermission() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        PermissionSet recruiterPs = [
            SELECT Id FROM PermissionSet WHERE Name = 'TM_HR_Recruiter' LIMIT 1
        ];
        User recruiter;
        // Isolate setup DML (User + PSA) to avoid MIXED_DML with Offer__c
        System.runAs(new User(Id = UserInfo.getUserId())) {
            recruiter = new User(
                FirstName = 'Rec',
                LastName = 'NoExtend',
                Alias = 'recne',
                Email = 'rec.noextend.' + System.currentTimeMillis() + '@example.com',
                Username = 'rec.noextend.' + System.currentTimeMillis() + '@example.com',
                CommunityNickname = 'rec_noextend_' + String.valueOf(System.currentTimeMillis()),
                ProfileId = p.Id,
                TimeZoneSidKey = 'America/Los_Angeles',
                LocaleSidKey = 'en_US',
                EmailEncodingKey = 'UTF-8',
                LanguageLocaleKey = 'en_US'
            );
            insert recruiter;
            insert new PermissionSetAssignment(
                AssigneeId = recruiter.Id,
                PermissionSetId = recruiterPs.Id
            );
        }

        Job_Application__c app = [SELECT Id FROM Job_Application__c LIMIT 1];
        Offer__c offer = new Offer__c(
            Job_Application__c = app.Id,
            Proposed_Title__c = 'Blocked',
            Proposed_Compensation__c = 100000,
            Start_Date__c = Date.today().addDays(7),
            Status__c = 'Pending Approval'
        );
        insert offer;

        System.runAs(recruiter) {
            Boolean blocked = false;
            try {
                offer.Status__c = 'Extended';
                update offer;
            } catch (DmlException e) {
                blocked = true;
                System.assert(
                    e.getMessage().contains('Extended') || e.getMessage().contains('approver'),
                    e.getMessage()
                );
            }
            System.assert(blocked, 'Recruiter without TM_Extend_Offers must be blocked from Extended');
        }
    }

    @IsTest
    static void offerAccepted_convertsEmployeeAndHistory() {
        Job_Application__c app = [SELECT Id, Applicant__c FROM Job_Application__c LIMIT 1];
        Offer__c offer = new Offer__c(
            Job_Application__c = app.Id,
            Proposed_Title__c = 'Software Engineer',
            Proposed_Compensation__c = 120000,
            Start_Date__c = Date.today().addDays(14),
            Status__c = 'Extended'
        );
        insert offer;

        Test.startTest();
        offer.Status__c = 'Accepted';
        update offer;
        Test.stopTest();

        System.assertEquals(1, [
            SELECT COUNT() FROM Employment_History__c
            WHERE Employee__c = :app.Applicant__c AND Change_Reason__c = 'Hire'
        ]);
        System.assertEquals('Hired', [SELECT Status__c FROM Job_Application__c WHERE Id = :app.Id].Status__c);
        Account employee = [SELECT Description FROM Account WHERE Id = :app.Applicant__c];
        System.assert(employee.Description != null && employee.Description.contains('Employee'));
    }

    @IsTest
    static void employmentHistory_syncsSummaryFields() {
        Account employee = [SELECT Id FROM Account WHERE LastName = 'Applicant' LIMIT 1];
        Test.startTest();
        insert new Employment_History__c(
            Employee__c = employee.Id,
            Effective_Date__c = Date.today(),
            Job_Title__c = 'Senior Engineer',
            Salary__c = 140000,
            Change_Reason__c = 'Promotion'
        );
        Test.stopTest();

        Account updated = [SELECT Description FROM Account WHERE Id = :employee.Id];
        System.assert(updated.Description.contains('Senior Engineer'));
    }
}
