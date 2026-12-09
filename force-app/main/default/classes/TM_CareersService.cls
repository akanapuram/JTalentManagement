/**
 * TM_CareersService — public-facing careers portal service.
 * Exposes job listings and application submission to Experience Cloud / LWC.
 *
 * Security model:
 *  - All reads run with sharing (OWD/sharing rules enforced).
 *  - submitApplication runs with sharing; a without-sharing inner inserter is
 *    NOT used here because applicants own their own applications and are
 *    expected to have insert access.  If FLS/CRUD blocks this in a given org,
 *    wrap the insert in a without-sharing inner class following the
 *    TM_OfferPortalService pattern.
 */
public with sharing class TM_CareersService {

    // ─── DTOs ────────────────────────────────────────────────────────────────

    public class JobListing {
        @AuraEnabled public Id     id             { get; set; }
        /** Display title: Job_Title__c when set, otherwise requisition number. */
        @AuraEnabled public String name           { get; set; }
        @AuraEnabled public String jobTitle       { get; set; }
        @AuraEnabled public String requisitionNumber { get; set; }
        @AuraEnabled public String department     { get; set; }
        @AuraEnabled public String location       { get; set; }
        @AuraEnabled public String employmentType { get; set; }
        @AuraEnabled public String description    { get; set; }
        @AuraEnabled public String salaryRange    { get; set; }
        @AuraEnabled public String hiringManagerName { get; set; }
        @AuraEnabled public Date   closeDate      { get; set; }
        @AuraEnabled public String publishingStatus { get; set; }
    }

    public class ApplicationSummary {
        @AuraEnabled public Id     id            { get; set; }
        @AuraEnabled public Id     jobId         { get; set; }
        @AuraEnabled public String jobName       { get; set; }
        @AuraEnabled public String status        { get; set; }
        @AuraEnabled public Date   submittedDate { get; set; }
        @AuraEnabled public String source        { get; set; }
    }

    public class ApplicationDetail {
        @AuraEnabled public Id     id            { get; set; }
        @AuraEnabled public String jobName       { get; set; }
        @AuraEnabled public String status        { get; set; }
        @AuraEnabled public Date   submittedDate { get; set; }
        @AuraEnabled public String source        { get; set; }
        @AuraEnabled public String resumeNotes   { get; set; }
    }

    // ─── Private helpers ─────────────────────────────────────────────────────

    /**
     * Resolves the current running user's Person Account Id.
     * Paths:
     *  1) Experience community user → Contact.AccountId / User.AccountId
     *  2) Internal user on the site (All Sites / Workspaces) → find/create
     *     a TM Applicant Person Account keyed by email so Apply works in preview
     * Returns null for guest / unauthenticated users.
     */
    private static Id currentPersonAccountId() {
        User u = [
            SELECT ContactId, AccountId, Contact.AccountId, Email, FirstName, LastName, UserType
            FROM   User
            WHERE  Id = :UserInfo.getUserId()
        ];
        if (u.ContactId != null && u.Contact.AccountId != null) {
            return u.Contact.AccountId;
        }
        if (u.AccountId != null) {
            return u.AccountId;
        }
        if (u.UserType == 'Standard') {
            return findOrCreateInternalApplicantAccount(u);
        }
        return null;
    }

    /**
     * Lookup-only variant of currentPersonAccountId(): never creates records,
     * safe for cacheable reads. Returns null when no applicant account exists.
     */
    private static Id existingPersonAccountId() {
        User u = [
            SELECT ContactId, AccountId, Contact.AccountId, Email, UserType
            FROM   User
            WHERE  Id = :UserInfo.getUserId()
        ];
        if (u.ContactId != null && u.Contact.AccountId != null) {
            return u.Contact.AccountId;
        }
        if (u.AccountId != null) {
            return u.AccountId;
        }
        if (u.UserType == 'Standard') {
            String emailKey = String.isNotBlank(u.Email)
                ? u.Email
                : ('tm-internal+' + String.valueOf(u.Id) + '@example.com');
            List<Account> existing = [
                SELECT Id FROM Account
                WHERE  IsPersonAccount = true AND PersonEmail = :emailKey
                LIMIT  1
            ];
            return existing.isEmpty() ? null : existing[0].Id;
        }
        return null;
    }

    private static Boolean hasOpenApplicationFor(Id accountId, Id jobId) {
        return [
            SELECT COUNT()
            FROM   Job_Application__c
            WHERE  Applicant__c = :accountId
              AND  Job_Requisition__c = :jobId
              AND  Status__c NOT IN ('Hired', 'Rejected', 'Withdrawn')
        ] > 0;
    }

    /** Person Account used when an internal user applies via Experience preview. */
    private static Id findOrCreateInternalApplicantAccount(User u) {
        String emailKey = String.isNotBlank(u.Email)
            ? u.Email
            : ('tm-internal+' + String.valueOf(u.Id) + '@example.com');
        List<Account> existing = [
            SELECT Id
            FROM   Account
            WHERE  IsPersonAccount = true
            AND    PersonEmail = :emailKey
            LIMIT  1
        ];
        if (!existing.isEmpty()) {
            return existing[0].Id;
        }

        Id rtId;
        Map<String, Schema.RecordTypeInfo> rts =
            Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName();
        if (rts.containsKey('TM_Applicant') && rts.get('TM_Applicant').isAvailable()) {
            rtId = rts.get('TM_Applicant').getRecordTypeId();
        } else if (rts.containsKey('PersonAccount') && rts.get('PersonAccount').isAvailable()) {
            rtId = rts.get('PersonAccount').getRecordTypeId();
        }

        Account pa = new Account(
            RecordTypeId = rtId,
            FirstName    = String.isNotBlank(u.FirstName) ? u.FirstName : 'Internal',
            LastName     = String.isNotBlank(u.LastName) ? u.LastName : 'Applicant',
            PersonEmail  = emailKey
        );
        insert pa;
        return pa.Id;
    }

    private static Boolean isPublished(Job_Requisition__c r) {
        return r.Publishing_Status__c == 'Published' || r.Published__c == true;
    }

    private static JobListing toJobListing(Job_Requisition__c r) {
        JobListing jl    = new JobListing();
        jl.id            = r.Id;
        jl.requisitionNumber = r.Name;
        jl.jobTitle      = r.Job_Title__c;
        jl.name          = String.isNotBlank(r.Job_Title__c) ? r.Job_Title__c : r.Name;
        jl.department    = r.Department__c;
        jl.location      = r.Location__c;
        jl.employmentType = r.Employment_Type__c;
        jl.description   = r.Description__c;
        jl.salaryRange   = r.Salary_Range__c;
        jl.hiringManagerName = r.Hiring_Manager__r != null ? r.Hiring_Manager__r.Name : null;
        jl.closeDate     = r.Close_Date__c;
        jl.publishingStatus = r.Publishing_Status__c;
        return jl;
    }

    // ─── Published Jobs ──────────────────────────────────────────────────────

    /**
     * Returns up to 100 published jobs.
     * Optional in-memory filters: free-text searchKey, department, location.
     */
    @AuraEnabled(cacheable=true)
    public static List<JobListing> getPublishedJobs(
        String searchKey,
        String department,
        String location
    ) {
        // Build dynamic SOQL so optional equality filters hit the index
        String query =
            'SELECT Id, Name, Job_Title__c, Department__c, Location__c, Employment_Type__c, '
          + 'Description__c, Salary_Range__c, Hiring_Manager__c, Hiring_Manager__r.Name, '
          + 'Close_Date__c, Publishing_Status__c, Published__c '
          + 'FROM Job_Requisition__c '
          + 'WHERE (Publishing_Status__c = \'Published\' OR Published__c = true)';

        if (String.isNotBlank(department)) {
            query += ' AND Department__c = :department';
        }
        if (String.isNotBlank(location)) {
            query += ' AND Location__c = :location';
        }
        query += ' ORDER BY Close_Date__c ASC NULLS LAST, Job_Title__c ASC NULLS LAST, Name ASC LIMIT 500';

        List<Job_Requisition__c> reqs = Database.query(query);

        // Apply free-text search in memory (title-first; avoids SOQL LIKE on multiple fields)
        List<JobListing> results = new List<JobListing>();
        String lowerSearch = String.isNotBlank(searchKey) ? searchKey.toLowerCase().trim() : null;

        for (Job_Requisition__c r : reqs) {
            if (lowerSearch != null) {
                String title = r.Job_Title__c != null ? r.Job_Title__c.toLowerCase() : '';
                String combined = title
                    + ' ' + String.valueOf(r.Name).toLowerCase()
                    + ' ' + (r.Description__c  != null ? r.Description__c.toLowerCase()  : '')
                    + ' ' + (r.Department__c    != null ? r.Department__c.toLowerCase()   : '')
                    + ' ' + (r.Location__c      != null ? r.Location__c.toLowerCase()     : '');
                if (!title.contains(lowerSearch) && !combined.contains(lowerSearch)) {
                    continue;
                }
            }
            results.add(toJobListing(r));
            if (results.size() == 100) {
                break;
            }
        }
        return results;
    }

    /**
     * Returns a single published job.  Throws AuraHandledException if
     * the requisition is not found or not published.
     */
    @AuraEnabled(cacheable=true)
    public static JobListing getJobDetail(Id jobId) {
        List<Job_Requisition__c> reqs = [
            SELECT Id, Name, Job_Title__c, Department__c, Location__c, Employment_Type__c,
                   Description__c, Salary_Range__c, Hiring_Manager__c, Hiring_Manager__r.Name,
                   Close_Date__c, Publishing_Status__c, Published__c
            FROM   Job_Requisition__c
            WHERE  Id = :jobId
            LIMIT  1
        ];
        if (reqs.isEmpty()) {
            throw new AuraHandledException('Job requisition not found.');
        }
        if (!isPublished(reqs[0])) {
            throw new AuraHandledException('This position is not currently published.');
        }
        return toJobListing(reqs[0]);
    }

    /**
     * True when the current user already has an open (not Hired/Rejected/
     * Withdrawn) application for the job. Read-only; never creates records.
     */
    @AuraEnabled(cacheable=true)
    public static Boolean hasOpenApplication(Id jobId) {
        if (jobId == null) {
            return false;
        }
        Id accountId = existingPersonAccountId();
        if (accountId == null) {
            return false;
        }
        return hasOpenApplicationFor(accountId, jobId);
    }

    // ─── My Applications ─────────────────────────────────────────────────────

    /**
     * Returns all applications for the current applicant.
     * Throws if the user is not authenticated (no Person Account).
     */
    @AuraEnabled(cacheable=true)
    public static List<ApplicationSummary> getMyApplications() {
        Id accountId = currentPersonAccountId();
        if (accountId == null) {
            throw new AuraHandledException('Please sign in to continue.');
        }
        List<Job_Application__c> apps = [
            SELECT Id, Job_Requisition__c, Job_Requisition__r.Name, Status__c,
                   Submitted_Date__c, Source__c
            FROM   Job_Application__c
            WHERE  Applicant__c = :accountId
            ORDER BY Submitted_Date__c DESC NULLS LAST
        ];
        List<ApplicationSummary> results = new List<ApplicationSummary>();
        for (Job_Application__c a : apps) {
            ApplicationSummary s = new ApplicationSummary();
            s.id            = a.Id;
            s.jobId         = a.Job_Requisition__c;
            s.jobName       = a.Job_Requisition__r.Name;
            s.status        = a.Status__c;
            s.submittedDate = a.Submitted_Date__c;
            s.source        = a.Source__c;
            results.add(s);
        }
        return results;
    }

    /**
     * Returns a single application; verifies the caller owns it.
     */
    @AuraEnabled(cacheable=true)
    public static ApplicationDetail getApplicationDetail(Id applicationId) {
        Id accountId = currentPersonAccountId();
        if (accountId == null) {
            throw new AuraHandledException('Please sign in to continue.');
        }
        List<Job_Application__c> apps = [
            SELECT Id, Applicant__c, Job_Requisition__r.Name,
                   Status__c, Submitted_Date__c, Source__c, Resume_Notes__c
            FROM   Job_Application__c
            WHERE  Id = :applicationId
            LIMIT  1
        ];
        if (apps.isEmpty()) {
            throw new AuraHandledException('Application not found.');
        }
        if (apps[0].Applicant__c != accountId) {
            throw new AuraHandledException('Access denied.');
        }
        Job_Application__c a = apps[0];
        ApplicationDetail d = new ApplicationDetail();
        d.id            = a.Id;
        d.jobName       = a.Job_Requisition__r.Name;
        d.status        = a.Status__c;
        d.submittedDate = a.Submitted_Date__c;
        d.source        = a.Source__c;
        d.resumeNotes   = a.Resume_Notes__c;
        return d;
    }

    /**
     * Submits a new job application.
     * - Requires an authenticated applicant (Person Account).
     * - Prevents duplicate open applications for the same job.
     * - Validates the job is published before inserting.
     * - Optionally attaches a resume file (base64) to the application.
     * Returns the new application Id.
     */
    @AuraEnabled
    public static Id submitApplication(
        Id jobId,
        String source,
        String resumeNotes,
        String coverLetter,
        String usCitizen,
        String resumeFileName,
        String resumeBase64
    ) {
        Id accountId = currentPersonAccountId();
        if (accountId == null) {
            throw new AuraHandledException(
                'Please sign in with an applicant account linked to a Person Account to apply.'
            );
        }

        if (String.isBlank(coverLetter)) {
            throw new AuraHandledException('Please provide a cover letter.');
        }
        if (usCitizen != 'Yes' && usCitizen != 'No') {
            throw new AuraHandledException('Please indicate whether you are a US citizen.');
        }
        if (String.isBlank(resumeFileName) || String.isBlank(resumeBase64)) {
            throw new AuraHandledException('Please attach your resume.');
        }

        // Block duplicate open applications
        if (hasOpenApplicationFor(accountId, jobId)) {
            throw new AuraHandledException(
                'You already have an open application for this position.'
            );
        }

        // Confirm job is published
        List<Job_Requisition__c> reqs = [
            SELECT Id, Publishing_Status__c, Published__c
            FROM   Job_Requisition__c
            WHERE  Id = :jobId
            LIMIT  1
        ];
        if (reqs.isEmpty() || !isPublished(reqs[0])) {
            throw new AuraHandledException(
                'This position is not currently accepting applications.'
            );
        }

        Job_Application__c app = new Job_Application__c(
            Job_Requisition__c = jobId,
            Applicant__c       = accountId,
            Status__c          = 'Submitted',
            Submitted_Date__c  = Date.today(),
            Source__c          = source,
            Resume_Notes__c    = resumeNotes,
            Cover_Letter__c    = coverLetter,
            US_Citizen__c      = usCitizen
        );
        insert app;

        attachResume(app.Id, resumeFileName, resumeBase64);
        // Keep the resume on the candidate's Person Account as well
        TM_RecruitingIntegrity.linkFilesToApplicants(new Set<Id>{ app.Id });
        return app.Id;
    }

    private static void attachResume(Id applicationId, String fileName, String base64Data) {
        Blob body;
        try {
            body = EncodingUtil.base64Decode(base64Data);
        } catch (Exception e) {
            throw new AuraHandledException('Could not read the resume file. Please try another file.');
        }
        if (body == null || body.size() == 0) {
            throw new AuraHandledException('The resume file was empty.');
        }
        // Keep under typical synchronous heap/file limits
        if (body.size() > 2 * 1024 * 1024) {
            throw new AuraHandledException('Resume must be 2 MB or smaller.');
        }

        ContentVersion cv = new ContentVersion(
            Title                  = fileName,
            PathOnClient           = fileName,
            VersionData            = body,
            FirstPublishLocationId = applicationId
        );
        insert cv;
    }
}
