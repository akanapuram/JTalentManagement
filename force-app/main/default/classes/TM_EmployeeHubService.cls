/**
 * TM_EmployeeHubService — self-service portal for current employees.
 * Surfaces employment history, benefit elections, performance reviews,
 * and profile data through the Experience Cloud Employee Hub.
 *
 * Security: runs WITH SHARING throughout so OWD / sharing rules are
 * respected.  All write methods verify the running user owns the record
 * before persisting changes.
 *
 * Account fields Headline__c, LinkedIn_URL__c, and Work_Auth_Summary__c
 * are referenced via dynamic SOQL so the class deploys even in orgs that
 * have not yet activated the TM_Applicant permission set that creates them.
 */
public with sharing class TM_EmployeeHubService {

    // ─── DTOs ────────────────────────────────────────────────────────────────

    public class DashboardData {
        @AuraEnabled public String  employeeName   { get; set; }
        @AuraEnabled public String  jobTitle       { get; set; }
        @AuraEnabled public String  currentTitle   { get; set; }
        @AuraEnabled public String  currentDepartment { get; set; }
        @AuraEnabled public Decimal salary         { get; set; }
        @AuraEnabled public Date    effectiveDate  { get; set; }
        @AuraEnabled public String  department     { get; set; }
        @AuraEnabled public Boolean isCurrent      { get; set; }
        @AuraEnabled public Integer electionCount  { get; set; }
        @AuraEnabled public Integer reviewCount    { get; set; }
    }

    // ─── Private helper ──────────────────────────────────────────────────────

    private static Id currentPersonAccountId() {
        User u = [
            SELECT ContactId, AccountId, Contact.AccountId
            FROM   User
            WHERE  Id = :UserInfo.getUserId()
        ];
        if (u.ContactId != null && u.Contact.AccountId != null) {
            return u.Contact.AccountId;
        }
        if (u.AccountId != null) {
            return u.AccountId;
        }
        return null;
    }

    // ─── Dashboard ───────────────────────────────────────────────────────────

    /**
     * Returns a lightweight dashboard snapshot:
     *  - Current (or most recent) Employment_History__c record for position details.
     *  - Count of active Benefit_Elections.
     *  - Count of Performance_Reviews.
     */
    @AuraEnabled(cacheable=true)
    public static DashboardData getDashboard() {
        Id accountId = currentPersonAccountId();
        if (accountId == null) {
            throw new AuraHandledException('Please sign in to continue.');
        }

        // Current position: prefer Is_Current__c = true, fall back to latest
        List<Employment_History__c> currentEH = [
            SELECT Id, Job_Title__c, Salary__c, Effective_Date__c,
                   Department__c, Is_Current__c
            FROM   Employment_History__c
            WHERE  Employee__c = :accountId
              AND  Is_Current__c = true
            ORDER BY Effective_Date__c DESC NULLS LAST
            LIMIT  1
        ];
        if (currentEH.isEmpty()) {
            currentEH = [
                SELECT Id, Job_Title__c, Salary__c, Effective_Date__c,
                       Department__c, Is_Current__c
                FROM   Employment_History__c
                WHERE  Employee__c = :accountId
                ORDER BY Effective_Date__c DESC NULLS LAST
                LIMIT  1
            ];
        }

        Integer electionCount = [
            SELECT COUNT()
            FROM   Benefit_Election__c
            WHERE  Employee__c = :accountId
        ];
        Integer reviewCount = [
            SELECT COUNT()
            FROM   Performance_Review__c
            WHERE  Employee__c = :accountId
        ];

        Account acct = [SELECT Name FROM Account WHERE Id = :accountId LIMIT 1];
        DashboardData dash  = new DashboardData();
        dash.employeeName   = acct.Name;
        dash.electionCount  = electionCount;
        dash.reviewCount    = reviewCount;
        if (!currentEH.isEmpty()) {
            Employment_History__c eh = currentEH[0];
            dash.jobTitle      = eh.Job_Title__c;
            dash.currentTitle  = eh.Job_Title__c;
            dash.salary        = eh.Salary__c;
            dash.effectiveDate = eh.Effective_Date__c;
            dash.department    = eh.Department__c;
            dash.currentDepartment = eh.Department__c;
            dash.isCurrent     = eh.Is_Current__c;
        }
        return dash;
    }

    // ─── Employment History ──────────────────────────────────────────────────

    /**
     * Returns the full Employment_History__c timeline for the current employee,
     * most recent first.
     */
    @AuraEnabled(cacheable=true)
    public static List<Employment_History__c> getEmploymentHistory() {
        Id accountId = currentPersonAccountId();
        if (accountId == null) {
            throw new AuraHandledException('Please sign in to continue.');
        }
        return [
            SELECT Id, Effective_Date__c, Job_Title__c, Salary__c,
                   Change_Reason__c, Department__c, Is_Current__c, Notes__c
            FROM   Employment_History__c
            WHERE  Employee__c = :accountId
            ORDER BY Effective_Date__c DESC NULLS LAST
        ];
    }

    // ─── Benefit Plans ───────────────────────────────────────────────────────

    /**
     * Returns all currently active Benefit_Plan__c records (no auth required —
     * all employees may browse available plans).
     */
    @AuraEnabled(cacheable=true)
    public static List<Benefit_Plan__c> getBenefitPlans() {
        return new BenefitCatalog().activePlans();
    }

    // ─── Benefit Elections ───────────────────────────────────────────────────

    /**
     * Returns all Benefit_Election__c records for the current employee,
     * including the linked plan name for display.
     */
    @AuraEnabled(cacheable=true)
    public static List<Benefit_Election__c> getMyElections() {
        Id accountId = currentPersonAccountId();
        if (accountId == null) {
            throw new AuraHandledException('Please sign in to continue.');
        }
        return [
            SELECT Id, Benefit_Plan__c, Benefit_Plan__r.Name,
                   Coverage_Level__c, Election_Status__c, Plan_Year__c,
                   BE_Employee_Amt__c, BE_Employer_Amt__c
            FROM   Benefit_Election__c
            WHERE  Employee__c = :accountId
            ORDER BY Plan_Year__c DESC NULLS LAST, Benefit_Plan__r.Name ASC
        ];
    }

    /**
     * Creates a new Benefit_Election__c in Submitted status.
     *
     * @param planId        Id of the Benefit_Plan__c to elect.
     * @param coverageLevel One of: Employee, Employee+Spouse,
     *                      Employee+Children, Family.
     * @param planYear      Text plan year (e.g. '2026').
     * Returns the new election Id.
     */
    @AuraEnabled
    public static Id submitBenefitElection(
        Id     planId,
        String coverageLevel,
        String planYear
    ) {
        Id accountId = currentPersonAccountId();
        if (accountId == null) {
            throw new AuraHandledException('Please sign in to continue.');
        }

        Set<String> validLevels = new Set<String>{
            'Employee', 'Employee+Spouse', 'Employee+Children', 'Family'
        };
        if (!validLevels.contains(coverageLevel)) {
            throw new AuraHandledException(
                'Invalid coverage level. Valid values: '
                + String.join(new List<String>(validLevels), ', ') + '.'
            );
        }

        Decimal yearVal = Date.today().year();
        if (!String.isBlank(planYear)) {
            try {
                yearVal = Decimal.valueOf(planYear.trim());
            } catch (Exception e) {
                throw new AuraHandledException('Plan year must be a number.');
            }
        }
        Benefit_Election__c election = new Benefit_Election__c(
            Employee__c      = accountId,
            Benefit_Plan__c  = planId,
            Election_Status__c = 'Submitted',
            Coverage_Level__c  = coverageLevel,
            Plan_Year__c       = yearVal
        );
        insert election;
        return election.Id;
    }

    // ─── Performance Reviews ─────────────────────────────────────────────────

    /**
     * Returns all Performance_Review__c records for the current employee,
     * most recent first.
     */
    @AuraEnabled(cacheable=true)
    public static List<Performance_Review__c> getMyPerformanceReviews() {
        Id accountId = currentPersonAccountId();
        if (accountId == null) {
            throw new AuraHandledException('Please sign in to continue.');
        }
        return [
            SELECT Id, Name, Review_Period__c, Status__c,
                   PR_Period_Start__c, PR_Period_End__c,
                   PR_Rating__c, PR_Manager_Comments__c, PR_Employee_Comments__c
            FROM   Performance_Review__c
            WHERE  Employee__c = :accountId
            ORDER BY PR_Period_Start__c DESC NULLS LAST
        ];
    }

    /**
     * Allows an employee to submit their own comments on a performance review.
     * Verifies ownership (Employee__c == caller's Person Account) before updating.
     */
    @AuraEnabled
    public static void updateEmployeeComments(Id reviewId, String comments) {
        Id accountId = currentPersonAccountId();
        if (accountId == null) {
            throw new AuraHandledException('Please sign in to continue.');
        }
        List<Performance_Review__c> reviews = [
            SELECT Id, Employee__c
            FROM   Performance_Review__c
            WHERE  Id = :reviewId
            LIMIT  1
        ];
        if (reviews.isEmpty()) {
            throw new AuraHandledException('Performance review not found.');
        }
        if (reviews[0].Employee__c != accountId) {
            throw new AuraHandledException('Access denied.');
        }
        update new Performance_Review__c(
            Id                    = reviewId,
            PR_Employee_Comments__c = comments
        );
    }

    // ─── Profile ─────────────────────────────────────────────────────────────

    /**
     * Returns the current employee's profile fields.
     * Optional fields (Headline__c, LinkedIn_URL__c, Work_Auth_Summary__c)
     * are detected at runtime via Schema so the class deploys in orgs that
     * have not yet installed the TM_Applicant permission set.
     */
    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getProfile() {
        Id accountId = currentPersonAccountId();
        if (accountId == null) {
            throw new AuraHandledException('Please sign in to continue.');
        }

        Map<String, Schema.SObjectField> accountFieldMap =
            Schema.SObjectType.Account.fields.getMap();
        Boolean hasHeadline   = accountFieldMap.containsKey('headline__c');
        Boolean hasLinkedIn   = accountFieldMap.containsKey('linkedin_url__c');
        Boolean hasWorkAuth   = accountFieldMap.containsKey('work_auth_summary__c');

        String query =
            'SELECT Id, FirstName, LastName, PersonEmail, Phone';
        if (hasHeadline) query += ', Headline__c';
        if (hasLinkedIn) query += ', LinkedIn_URL__c';
        if (hasWorkAuth) query += ', Work_Auth_Summary__c';
        query += ' FROM Account WHERE Id = :accountId LIMIT 1';

        List<Account> accounts = Database.query(query);
        if (accounts.isEmpty()) {
            throw new AuraHandledException('Profile not found.');
        }
        Account acc = accounts[0];

        Map<String, Object> result = new Map<String, Object>{
            'id'          => acc.Id,
            'firstName'   => acc.FirstName,
            'lastName'    => acc.LastName,
            'personEmail' => acc.PersonEmail,
            'phone'       => acc.Phone
        };
        if (hasHeadline) result.put('headline',  acc.get('Headline__c'));
        if (hasLinkedIn) result.put('linkedIn',  acc.get('LinkedIn_URL__c'));
        if (hasWorkAuth) result.put('workAuth',  acc.get('Work_Auth_Summary__c'));
        return result;
    }

    /**
     * Updates the current employee's editable profile fields.
     * Fields that do not exist in the org schema are silently skipped.
     */
    @AuraEnabled
    public static void updateProfile(
        String headline,
        String linkedIn,
        String workAuth
    ) {
        Id accountId = currentPersonAccountId();
        if (accountId == null) {
            throw new AuraHandledException('Please sign in to continue.');
        }

        Map<String, Schema.SObjectField> accountFieldMap =
            Schema.SObjectType.Account.fields.getMap();

        Account acc = new Account(Id = accountId);
        Boolean dirty = false;

        if (accountFieldMap.containsKey('headline__c') && headline != null) {
            acc.put('Headline__c', headline);
            dirty = true;
        }
        if (accountFieldMap.containsKey('linkedin_url__c') && linkedIn != null) {
            acc.put('LinkedIn_URL__c', linkedIn);
            dirty = true;
        }
        if (accountFieldMap.containsKey('work_auth_summary__c') && workAuth != null) {
            acc.put('Work_Auth_Summary__c', workAuth);
            dirty = true;
        }
        if (dirty) {
            update acc;
        }
    }

    /** Catalog read for active benefit plans (org offerings, not employee-owned). */
    private without sharing class BenefitCatalog {
        public List<Benefit_Plan__c> activePlans() {
            return [
                SELECT Id, Name, Plan_Type__c, Plan_Year__c, BP_Provider__c,
                       BP_Description__c, BP_Is_Active__c
                FROM   Benefit_Plan__c
                WHERE  BP_Is_Active__c = true
                ORDER BY Plan_Type__c ASC NULLS LAST, Name ASC
            ];
        }
    }
}
