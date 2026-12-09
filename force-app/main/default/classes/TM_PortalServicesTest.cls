/**
 * TM_PortalServicesTest — unit test coverage for Phase 8 portal services:
 *   TM_CareersService, TM_OfferPortalService,
 *   TM_EmployeeHubService, TM_KnowledgeService.
 *
 * Test context: tests run as the system admin.  Admin users have no
 * portal AccountId, so methods guarded by currentPersonAccountId() will
 * throw AuraHandledException('Please sign in to continue.').  Tests that
 * verify happy-path DML for authenticated paths exercise that logic
 * directly (the write methods accept params and are called from the
 * test context where we can prep data beforehand).
 *
 * To run full end-to-end portal tests in an org with a Customer Community
 * licence, create a portal user linked to the test Person Account, wrap
 * the assertions in System.runAs(portalUser), and re-use the @TestSetup
 * data already created here.
 *
 * This class does NOT touch TM_TalentServicesTest data; both share
 * @TestSetup but have isolated helper data to avoid interference.
 */
@IsTest
private class TM_PortalServicesTest {

    // ─── @TestSetup ──────────────────────────────────────────────────────────

    private static Id personAccountRtId() {
        List<RecordType> rts = [
            SELECT Id FROM RecordType
            WHERE  SObjectType = 'Account'
              AND  IsPersonType = true
              AND  IsActive = true
            LIMIT 1
        ];
        return rts.isEmpty() ? null : rts[0].Id;
    }

    @TestSetup
    static void setupData() {
        // Person Account (applicant / employee)
        Account person = new Account(
            FirstName   = 'Portal',
            LastName    = 'TestUser',
            PersonEmail = 'portal.testuser@example.com'
        );
        Id rtId = personAccountRtId();
        if (rtId != null) {
            person.RecordTypeId = rtId;
        }
        insert person;

        // Published job requisition
        Job_Requisition__c req = new Job_Requisition__c(
            Publishing_Status__c = 'Published'
        );
        insert req;

        // Application for the person account
        Job_Application__c app = new Job_Application__c(
            Applicant__c      = person.Id,
            Job_Requisition__c = req.Id,
            Status__c         = 'Submitted',
            Submitted_Date__c = Date.today()
        );
        insert app;

        // Employment history (current position)
        insert new Employment_History__c(
            Employee__c     = person.Id,
            Effective_Date__c = Date.today(),
            Job_Title__c    = 'Software Engineer',
            Salary__c       = 100000,
            Change_Reason__c = 'Hire',
            Is_Current__c   = true
        );

        // Active benefit plan
        insert new Benefit_Plan__c(
            Plan_Type__c  = 'Medical',
            Plan_Year__c  = Date.today().year(),
            BP_Is_Active__c = true
        );

        // Extended offer (for decideOffer tests)
        insert new Offer__c(
            Job_Application__c    = app.Id,
            Proposed_Title__c     = 'Software Engineer',
            Proposed_Compensation__c = 100000,
            Start_Date__c         = Date.today().addDays(14),
            Status__c             = 'Extended'
        );

        // Performance review
        insert new Performance_Review__c(
            Employee__c = person.Id,
            Review_Period__c = '2026 H1',
            Status__c   = 'Not Started'
        );
    }

    // ─── TM_CareersService — getPublishedJobs ────────────────────────────────

    @IsTest
    static void getPublishedJobs_returnsPublishedReqs() {
        Test.startTest();
        List<TM_CareersService.JobListing> jobs =
            TM_CareersService.getPublishedJobs(null, null, null);
        Test.stopTest();

        System.assert(!jobs.isEmpty(),
            'getPublishedJobs should return at least one published requisition');
    }

    @IsTest
    static void getPublishedJobs_filterByDepartment_returnsMatchingOnly() {
        // Add a req with a specific department
        Job_Requisition__c engReq = new Job_Requisition__c(
            Publishing_Status__c = 'Published',
            Department__c        = 'Engineering'
        );
        insert engReq;

        Test.startTest();
        List<TM_CareersService.JobListing> jobs =
            TM_CareersService.getPublishedJobs(null, 'Engineering', null);
        Test.stopTest();

        System.assert(!jobs.isEmpty(),
            'Should return the Engineering requisition');
        for (TM_CareersService.JobListing jl : jobs) {
            System.assertEquals('Engineering', jl.department,
                'All returned jobs should be in the Engineering department');
        }
    }

    @IsTest
    static void getPublishedJobs_filterBySearchKey() {
        Job_Requisition__c req2 = new Job_Requisition__c(
            Publishing_Status__c = 'Published',
            Job_Title__c = 'Software Engineer II',
            Description__c = 'Senior Apex Developer role for public sector'
        );
        insert req2;

        Test.startTest();
        List<TM_CareersService.JobListing> byTitle =
            TM_CareersService.getPublishedJobs('Software Engineer', null, null);
        List<TM_CareersService.JobListing> byDesc =
            TM_CareersService.getPublishedJobs('Apex', null, null);
        Test.stopTest();

        Boolean foundTitle = false;
        for (TM_CareersService.JobListing jl : byTitle) {
            if (jl.jobTitle == 'Software Engineer II') {
                foundTitle = true;
                System.assertEquals('Software Engineer II', jl.name,
                    'Display name should prefer Job Title over requisition number');
            }
        }
        System.assert(foundTitle, 'Search for job title should return the matching requisition');

        Boolean foundDesc = false;
        for (TM_CareersService.JobListing jl : byDesc) {
            if (jl.description != null && jl.description.containsIgnoreCase('Apex')) {
                foundDesc = true;
            }
        }
        System.assert(foundDesc, 'Search for "Apex" should return the matching requisition');
    }

    @IsTest
    static void getPublishedJobs_unpublishedReqNotReturned() {
        Job_Requisition__c closedReq = new Job_Requisition__c(
            Publishing_Status__c = 'Draft'
        );
        insert closedReq;

        Test.startTest();
        List<TM_CareersService.JobListing> jobs =
            TM_CareersService.getPublishedJobs(null, null, null);
        Test.stopTest();

        for (TM_CareersService.JobListing jl : jobs) {
            System.assertNotEquals(closedReq.Id, jl.id,
                'Draft requisition should not appear in published list');
        }
    }

    // ─── TM_CareersService — submitApplication ───────────────────────────────

    @IsTest
    static void submitApplication_requiresResumeAndCoverLetter() {
        Job_Requisition__c req = [SELECT Id FROM Job_Requisition__c LIMIT 1];
        Test.startTest();
        try {
            TM_CareersService.submitApplication(
                req.Id, 'Web', null, null, null, null, null
            );
            System.assert(false, 'Expected AuraHandledException for missing application materials');
        } catch (AuraHandledException e) {
            System.assert(
                e.getMessage() != null,
                'AuraHandledException message should not be null'
            );
        }
        Test.stopTest();
    }

    private static Id newPublishedReq() {
        Job_Requisition__c r = new Job_Requisition__c(
            Publishing_Status__c = 'Published',
            Job_Title__c         = 'Apply Wizard Test Role'
        );
        insert r;
        return r.Id;
    }

    private static Id submitAsAdmin(Id jobId) {
        return TM_CareersService.submitApplication(
            jobId, 'Career Site', null,
            'I am a strong fit for this role.', 'Yes',
            'resume.pdf', EncodingUtil.base64Encode(Blob.valueOf('%PDF-1.4 test resume'))
        );
    }

    @IsTest
    static void submitApplication_happyPath_createsAppAndResumeFile() {
        Id jobId = newPublishedReq();
        Test.startTest();
        Id appId = submitAsAdmin(jobId);
        Test.stopTest();

        Job_Application__c app = [
            SELECT Status__c, Source__c, Cover_Letter__c, US_Citizen__c, Applicant__c
            FROM   Job_Application__c WHERE Id = :appId
        ];
        System.assertEquals('Submitted', app.Status__c);
        System.assertEquals('Career Site', app.Source__c);
        System.assertEquals('Yes', app.US_Citizen__c);
        System.assert(app.Cover_Letter__c.contains('strong fit'));
        System.assertNotEquals(null, app.Applicant__c, 'Admin should resolve to a Person Account');
        System.assertEquals(1,
            [SELECT COUNT() FROM ContentDocumentLink WHERE LinkedEntityId = :appId],
            'Resume should be attached as a File');
    }

    @IsTest
    static void submitApplication_duplicateBlocked() {
        Id jobId = newPublishedReq();
        submitAsAdmin(jobId);
        Test.startTest();
        try {
            submitAsAdmin(jobId);
            System.assert(false, 'Expected duplicate application to be blocked');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null);
        }
        Test.stopTest();
        System.assertEquals(1,
            [SELECT COUNT() FROM Job_Application__c WHERE Job_Requisition__c = :jobId]);
    }

    @IsTest
    static void hasOpenApplication_falseBeforeSubmit_trueAfterSubmit() {
        Id jobId = newPublishedReq();
        Integer accountsBefore = [SELECT COUNT() FROM Account];
        Test.startTest();
        System.assertEquals(false, TM_CareersService.hasOpenApplication(jobId));
        System.assertEquals(accountsBefore, [SELECT COUNT() FROM Account],
            'hasOpenApplication must not create records');
        submitAsAdmin(jobId);
        System.assertEquals(true, TM_CareersService.hasOpenApplication(jobId));
        System.assertEquals(false, TM_CareersService.hasOpenApplication(null));
        Test.stopTest();
    }

    @IsTest
    static void getMyApplications_adminSeesOwnSubmittedApplication() {
        // Internal (admin) users resolve to a Person Account by email, so
        // My Applications returns what they submitted via the site.
        Id jobId = newPublishedReq();
        Id appId = submitAsAdmin(jobId);
        Test.startTest();
        List<TM_CareersService.ApplicationSummary> apps = TM_CareersService.getMyApplications();
        Test.stopTest();
        Boolean found = false;
        for (TM_CareersService.ApplicationSummary s : apps) {
            if (s.id == appId) {
                found = true;
            }
        }
        System.assert(found, 'Admin should see the application they submitted');
    }

    @IsTest
    static void getApplicationDetail_throwsForGuestUser() {
        Job_Application__c app = [SELECT Id FROM Job_Application__c LIMIT 1];
        Test.startTest();
        try {
            TM_CareersService.getApplicationDetail(app.Id);
            System.assert(false, 'Expected AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null);
        }
        Test.stopTest();
    }

    // ─── TM_OfferPortalService ────────────────────────────────────────────────

    @IsTest
    static void decideOffer_invalidDecisionThrows() {
        // Decision validation happens BEFORE auth check — verify it fires
        Offer__c offer = [SELECT Id FROM Offer__c LIMIT 1];
        Test.startTest();
        try {
            TM_OfferPortalService.decideOffer(offer.Id, 'Maybe');
            System.assert(false, 'Expected AuraHandledException for invalid decision');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null, 'Expected AuraHandledException');
        }
        Test.stopTest();
    }

    @IsTest
    static void decideOffer_throwsForGuestUser() {
        Offer__c offer = [SELECT Id FROM Offer__c LIMIT 1];
        Test.startTest();
        try {
            TM_OfferPortalService.decideOffer(offer.Id, 'Accept');
            System.assert(false, 'Expected AuraHandledException for unauthenticated user');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null, 'Expected AuraHandledException');
        }
        Test.stopTest();
    }

    @IsTest
    static void getOffer_throwsForGuestUser() {
        Offer__c offer = [SELECT Id FROM Offer__c LIMIT 1];
        Test.startTest();
        try {
            TM_OfferPortalService.getOffer(offer.Id);
            System.assert(false, 'Expected AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null);
        }
        Test.stopTest();
    }

    @IsTest
    static void getMyExtendedOffers_throwsForGuestUser() {
        Test.startTest();
        try {
            TM_OfferPortalService.getMyExtendedOffers();
            System.assert(false, 'Expected AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null);
        }
        Test.stopTest();
    }

    // ─── TM_EmployeeHubService — no-auth methods ─────────────────────────────

    @IsTest
    static void getBenefitPlans_returnsActivePlans() {
        // getBenefitPlans needs no authentication — anyone may browse plans
        Test.startTest();
        List<Benefit_Plan__c> plans = TM_EmployeeHubService.getBenefitPlans();
        Test.stopTest();

        System.assert(!plans.isEmpty(),
            'getBenefitPlans should return the active test plan');
        for (Benefit_Plan__c bp : plans) {
            System.assertEquals(true, bp.BP_Is_Active__c,
                'Only active plans should be returned');
        }
    }

    @IsTest
    static void getBenefitPlans_inactivePlanExcluded() {
        Benefit_Plan__c inactive = new Benefit_Plan__c(
            Plan_Type__c    = 'Dental',
            Plan_Year__c    = Date.today().year(),
            BP_Is_Active__c = false
        );
        insert inactive;

        Test.startTest();
        List<Benefit_Plan__c> plans = TM_EmployeeHubService.getBenefitPlans();
        Test.stopTest();

        for (Benefit_Plan__c bp : plans) {
            System.assertNotEquals(inactive.Id, bp.Id,
                'Inactive plans must not be returned');
        }
    }

    // ─── TM_EmployeeHubService — auth-required methods (guest path) ──────────

    @IsTest
    static void getEmploymentHistory_throwsForGuestUser() {
        Test.startTest();
        try {
            TM_EmployeeHubService.getEmploymentHistory();
            System.assert(false, 'Expected AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null);
        }
        Test.stopTest();
    }

    @IsTest
    static void getDashboard_throwsForGuestUser() {
        Test.startTest();
        try {
            TM_EmployeeHubService.getDashboard();
            System.assert(false, 'Expected AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null);
        }
        Test.stopTest();
    }

    @IsTest
    static void submitBenefitElection_throwsForGuestUser() {
        Benefit_Plan__c bp = [SELECT Id FROM Benefit_Plan__c LIMIT 1];
        Test.startTest();
        try {
            TM_EmployeeHubService.submitBenefitElection(bp.Id, 'Employee', '2026');
            System.assert(false, 'Expected AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null);
        }
        Test.stopTest();
    }

    @IsTest
    static void submitBenefitElection_invalidCoverageLevelThrows() {
        Benefit_Plan__c bp = [SELECT Id FROM Benefit_Plan__c LIMIT 1];
        Test.startTest();
        try {
            TM_EmployeeHubService.submitBenefitElection(bp.Id, 'Employee+Pet', '2026');
            System.assert(false, 'Expected AuraHandledException');
        } catch (AuraHandledException e) {
            // AuraHandledException messages are often masked as "Script-thrown exception" in tests
            System.assert(e.getMessage() != null, 'Expected AuraHandledException');
        }
        Test.stopTest();
    }

    @IsTest
    static void getMyPerformanceReviews_throwsForGuestUser() {
        Test.startTest();
        try {
            TM_EmployeeHubService.getMyPerformanceReviews();
            System.assert(false, 'Expected AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null);
        }
        Test.stopTest();
    }

    @IsTest
    static void updateEmployeeComments_throwsForGuestUser() {
        Performance_Review__c pr = [SELECT Id FROM Performance_Review__c LIMIT 1];
        Test.startTest();
        try {
            TM_EmployeeHubService.updateEmployeeComments(pr.Id, 'My feedback');
            System.assert(false, 'Expected AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null);
        }
        Test.stopTest();
    }

    @IsTest
    static void getProfile_throwsForGuestUser() {
        Test.startTest();
        try {
            TM_EmployeeHubService.getProfile();
            System.assert(false, 'Expected AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null);
        }
        Test.stopTest();
    }

    @IsTest
    static void updateProfile_throwsForGuestUser() {
        Test.startTest();
        try {
            TM_EmployeeHubService.updateProfile('Dev', null, null);
            System.assert(false, 'Expected AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null);
        }
        Test.stopTest();
    }

    // ─── TM_KnowledgeService ─────────────────────────────────────────────────

    @IsTest
    static void getArticles_returnsListWithoutException() {
        // Knowledge may not be configured in the test org.
        // The service wraps its query in try/catch and returns an empty list,
        // so this test just verifies no unhandled exception propagates.
        Test.startTest();
        List<TM_KnowledgeService.ArticleResult> articles =
            TM_KnowledgeService.getArticles(null);
        Test.stopTest();

        System.assert(articles != null,
            'getArticles should return a list (possibly empty) without throwing');
    }

    @IsTest
    static void getArticles_withCategoryFilter_doesNotThrow() {
        Test.startTest();
        List<TM_KnowledgeService.ArticleResult> articles =
            TM_KnowledgeService.getArticles('benefits');
        Test.stopTest();

        System.assert(articles != null,
            'getArticles with category filter should return a list without throwing');
    }

    // ─── Benefit plan / election integration ─────────────────────────────────

    /**
     * Verifies the full setup path: a Benefit_Plan__c created in @TestSetup
     * is returned by getBenefitPlans(), confirming the SOQL and field names
     * are correct.
     */
    @IsTest
    static void benefitPlan_setupAndRetrieve() {
        Test.startTest();
        List<Benefit_Plan__c> plans = TM_EmployeeHubService.getBenefitPlans();
        Test.stopTest();

        Boolean found = false;
        for (Benefit_Plan__c bp : plans) {
            if (bp.Plan_Type__c == 'Medical' && bp.BP_Is_Active__c) {
                found = true;
                System.assertEquals('Medical', bp.Plan_Type__c,
                    'Plan type should be Medical');
            }
        }
        System.assert(found, 'The seeded Medical Plan 2026 should be in the results');
    }

    // ─── Employment history data-layer check ─────────────────────────────────

    /**
     * Confirms Employment_History__c is insertable with the fields used in
     * getEmploymentHistory() — verifies field API names compile correctly.
     * The service layer call itself is tested via the auth-guard path above.
     */
    @IsTest
    static void employmentHistory_recordInsertable() {
        Account emp = [SELECT Id FROM Account WHERE LastName = 'TestUser' LIMIT 1];
        Test.startTest();
        Employment_History__c eh = new Employment_History__c(
            Employee__c      = emp.Id,
            Effective_Date__c = Date.today().addDays(-365),
            Job_Title__c     = 'Junior Engineer',
            Salary__c        = 80000,
            Change_Reason__c = 'Hire',
            Is_Current__c    = false,
            Department__c    = 'Engineering',
            Notes__c         = 'Test note'
        );
        insert eh;
        Test.stopTest();

        List<Employment_History__c> records = [
            SELECT Id, Job_Title__c FROM Employment_History__c
            WHERE  Id = :eh.Id
        ];
        System.assertEquals(1, records.size(), 'Employment_History__c should be inserted');
        System.assertEquals('Junior Engineer', records[0].Job_Title__c);
    }

    // ─── Performance review data-layer check ─────────────────────────────────

    @IsTest
    static void performanceReview_recordQueryable() {
        Test.startTest();
        List<Performance_Review__c> reviews = [
            SELECT Id, Name, Review_Period__c, Status__c,
                   PR_Period_Start__c, PR_Period_End__c,
                   PR_Rating__c, PR_Manager_Comments__c, PR_Employee_Comments__c
            FROM   Performance_Review__c
            WHERE  Status__c = 'Not Started'
        ];
        Test.stopTest();

        System.assert(!reviews.isEmpty(),
            'Should find the seeded Performance_Review__c record');
    }
}
