@IsTest
private class TM_RecruitingIntegrityTest {

    private static Id personRt() {
        List<RecordType> rts = [
            SELECT Id FROM RecordType
            WHERE SObjectType = 'Account' AND IsPersonType = true AND IsActive = true LIMIT 1
        ];
        return rts.isEmpty() ? null : rts[0].Id;
    }

    private static Account person(String last) {
        Account a = new Account(FirstName = 'Int', LastName = last, PersonEmail = last + '@example.com');
        Id rt = personRt();
        if (rt != null) a.RecordTypeId = rt;
        insert a;
        return a;
    }

    private static Job_Requisition__c req(String status) {
        Job_Requisition__c r = new Job_Requisition__c(Publishing_Status__c = status, Job_Title__c = 'Integrity Role');
        insert r;
        return r;
    }

    private static Job_Application__c app(Id applicant, Id reqId) {
        Job_Application__c a = new Job_Application__c(
            Applicant__c = applicant, Job_Requisition__c = reqId,
            Status__c = 'Submitted', Submitted_Date__c = Date.today()
        );
        insert a;
        return a;
    }

    private static Offer__c offer(Id appId, String status) {
        return new Offer__c(
            Job_Application__c = appId, Proposed_Title__c = 'Analyst',
            Proposed_Compensation__c = 90000, Start_Date__c = Date.today().addDays(30),
            Status__c = status
        );
    }

    @IsTest
    static void duplicateOpenApplication_blocked_butAllowedAfterClose() {
        Account p = person('Dup');
        Job_Requisition__c r = req('Published');
        Job_Application__c first = app(p.Id, r.Id);

        Database.SaveResult dup = Database.insert(new Job_Application__c(
            Applicant__c = p.Id, Job_Requisition__c = r.Id, Status__c = 'Submitted'), false);
        System.assert(!dup.isSuccess(), 'Second open application must be blocked');

        first.Status__c = 'Withdrawn';
        update first;
        Database.SaveResult again = Database.insert(new Job_Application__c(
            Applicant__c = p.Id, Job_Requisition__c = r.Id, Status__c = 'Submitted'), false);
        System.assert(again.isSuccess(), 'Re-applying after withdrawal is allowed');

        Database.SaveResult reopen = Database.update(new Job_Application__c(Id = first.Id, Status__c = 'Screening'), false);
        System.assert(!reopen.isSuccess(), 'Re-opening a closed application that duplicates an open one is blocked');
    }

    @IsTest
    static void duplicateWithinSameBatch_blocked() {
        Account p = person('Batch');
        Job_Requisition__c r = req('Published');
        List<Database.SaveResult> res = Database.insert(new List<Job_Application__c>{
            new Job_Application__c(Applicant__c = p.Id, Job_Requisition__c = r.Id, Status__c = 'Submitted'),
            new Job_Application__c(Applicant__c = p.Id, Job_Requisition__c = r.Id, Status__c = 'Submitted')
        }, false);
        System.assert(res[0].isSuccess());
        System.assert(!res[1].isSuccess());
    }

    @IsTest
    static void closedRequisition_rejectsNewApplications() {
        Account p = person('Closed');
        Job_Requisition__c r = req('Closed');
        Database.SaveResult sr = Database.insert(new Job_Application__c(
            Applicant__c = p.Id, Job_Requisition__c = r.Id, Status__c = 'Submitted'), false);
        System.assert(!sr.isSuccess());
    }

    @IsTest
    static void businessAccountApplicant_rejected() {
        Account biz = new Account(Name = 'Acme Biz');
        insert biz;
        Job_Requisition__c r = req('Published');
        Database.SaveResult sr = Database.insert(new Job_Application__c(
            Applicant__c = biz.Id, Job_Requisition__c = r.Id, Status__c = 'Submitted'), false);
        System.assert(!sr.isSuccess());
    }

    @IsTest
    static void interviewInsert_advancesApplication_forwardOnly() {
        Account p = person('Adv');
        Job_Application__c a = app(p.Id, req('Published').Id);
        insert new Interview__c(Job_Application__c = a.Id, Scheduled_Start__c = System.now().addDays(2));
        System.assertEquals('Interview', [SELECT Status__c FROM Job_Application__c WHERE Id = :a.Id].Status__c);

        insert offer(a.Id, 'Pending Approval');
        System.assertEquals('Offer', [SELECT Status__c FROM Job_Application__c WHERE Id = :a.Id].Status__c);

        // A later interview must not move the application back to Interview
        insert new Interview__c(Job_Application__c = a.Id, Scheduled_Start__c = System.now().addDays(3));
        System.assertEquals('Offer', [SELECT Status__c FROM Job_Application__c WHERE Id = :a.Id].Status__c);
    }

    @IsTest
    static void secondActiveOffer_blocked_afterDeclineAllowed() {
        Account p = person('Offer');
        Job_Application__c a = app(p.Id, req('Published').Id);
        Offer__c o1 = offer(a.Id, 'Pending Approval');
        insert o1;

        Database.SaveResult second = Database.insert(offer(a.Id, 'Pending Approval'), false);
        System.assert(!second.isSuccess(), 'Only one active offer per application');

        o1.Status__c = 'Declined';
        update o1;
        Database.SaveResult third = Database.insert(offer(a.Id, 'Pending Approval'), false);
        System.assert(third.isSuccess(), 'New offer allowed once the previous one is declined');
    }

    @IsTest
    static void offerOnClosedApplication_blocked() {
        Account p = person('Rej');
        Job_Application__c a = app(p.Id, req('Published').Id);
        a.Status__c = 'Rejected';
        update a;
        Database.SaveResult sr = Database.insert(offer(a.Id, 'Pending Approval'), false);
        System.assert(!sr.isSuccess());
    }

    @IsTest
    static void completedInterview_requiresScore() {
        Account p = person('Score');
        Job_Application__c a = app(p.Id, req('Published').Id);
        Database.SaveResult sr = Database.insert(new Interview__c(
            Job_Application__c = a.Id, Outcome__c = 'Completed'), false);
        System.assert(!sr.isSuccess());
        Database.SaveResult ok = Database.insert(new Interview__c(
            Job_Application__c = a.Id, Outcome__c = 'Completed', Score__c = 4, Weight__c = 1), false);
        System.assert(ok.isSuccess());
    }

    @IsTest
    static void filesLinkedToApplicant_idempotent() {
        Account p = person('File');
        Job_Application__c a = app(p.Id, req('Published').Id);
        insert new ContentVersion(
            Title = 'cv.pdf', PathOnClient = 'cv.pdf',
            VersionData = Blob.valueOf('%PDF test'), FirstPublishLocationId = a.Id
        );
        Test.startTest();
        TM_RecruitingIntegrity.linkFilesToApplicants(new Set<Id>{ a.Id });
        TM_RecruitingIntegrity.linkFilesToApplicants(new Set<Id>{ a.Id });
        Test.stopTest();
        System.assertEquals(1, [SELECT COUNT() FROM ContentDocumentLink WHERE LinkedEntityId = :p.Id],
            'Resume is linked once to the applicant Person Account');
    }
}
