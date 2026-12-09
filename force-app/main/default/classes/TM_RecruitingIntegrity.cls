/**
 * TM_RecruitingIntegrity: database-layer integrity rules for the recruiting
 * graph (Job_Requisition__c → Job_Application__c → Interview__c / Offer__c).
 *
 * Runs from triggers so the rules hold for every entry point: careers LWC,
 * TM_Apply_for_Job flow, internal UI, and data loads. All methods are bulk-safe.
 *
 * Runs WITHOUT sharing on purpose: integrity checks must see every related
 * record (e.g. another recruiter's open application for the same candidate),
 * and status roll-forward must succeed even when the acting user (interviewer,
 * approver) can't edit the parent application.
 */
public without sharing class TM_RecruitingIntegrity {

    public static final Set<String> CLOSED_APP_STATUSES =
        new Set<String>{ 'Hired', 'Rejected', 'Withdrawn' };
    public static final Set<String> ACTIVE_OFFER_STATUSES =
        new Set<String>{ 'Pending Approval', 'Extended', 'Accepted' };

    /** Forward-only order of application statuses used for roll-forward. */
    private static final Map<String, Integer> APP_STAGE = new Map<String, Integer>{
        'Submitted' => 1, 'Screening' => 2, 'Interview' => 3, 'Offer' => 4, 'Hired' => 5
    };

    // ─── Job_Application__c ──────────────────────────────────────────────────

    /** Blocks a second open application for the same applicant + requisition. */
    public static void preventDuplicateOpenApplications(
        List<Job_Application__c> records, Map<Id, Job_Application__c> oldMap
    ) {
        Map<String, Job_Application__c> candidates = new Map<String, Job_Application__c>();
        Set<Id> applicantIds = new Set<Id>();
        Set<Id> reqIds = new Set<Id>();

        for (Job_Application__c app : records) {
            if (app.Applicant__c == null || app.Job_Requisition__c == null || isClosed(app.Status__c)) {
                continue;
            }
            if (oldMap != null) {
                Job_Application__c old = oldMap.get(app.Id);
                Boolean keyChanged = old.Applicant__c != app.Applicant__c
                    || old.Job_Requisition__c != app.Job_Requisition__c;
                Boolean reopened = isClosed(old.Status__c) && !isClosed(app.Status__c);
                if (!keyChanged && !reopened) {
                    continue;
                }
            }
            String key = key(app.Applicant__c, app.Job_Requisition__c);
            if (candidates.containsKey(key)) {
                app.addError('This applicant already has an open application for this requisition.');
                continue;
            }
            candidates.put(key, app);
            applicantIds.add(app.Applicant__c);
            reqIds.add(app.Job_Requisition__c);
        }
        if (candidates.isEmpty()) {
            return;
        }

        Set<Id> selfIds = new Set<Id>();
        for (Job_Application__c app : candidates.values()) {
            if (app.Id != null) {
                selfIds.add(app.Id);
            }
        }
        for (Job_Application__c existing : [
            SELECT Id, Applicant__c, Job_Requisition__c
            FROM   Job_Application__c
            WHERE  Applicant__c IN :applicantIds
              AND  Job_Requisition__c IN :reqIds
              AND  Status__c NOT IN :CLOSED_APP_STATUSES
              AND  Id NOT IN :selfIds
        ]) {
            Job_Application__c clash = candidates.get(key(existing.Applicant__c, existing.Job_Requisition__c));
            if (clash != null) {
                clash.addError('This applicant already has an open application for this requisition.');
            }
        }
    }

    // ─── Offer__c ────────────────────────────────────────────────────────────

    /**
     * Before insert/update:
     *  - no new offers on Hired / Rejected / Withdrawn applications
     *  - at most one active (Pending Approval / Extended / Accepted) offer per application
     */
    public static void validateOffers(List<Offer__c> records, Map<Id, Offer__c> oldMap) {
        Set<Id> appIds = new Set<Id>();
        for (Offer__c o : records) {
            if (o.Job_Application__c != null) {
                appIds.add(o.Job_Application__c);
            }
        }
        if (appIds.isEmpty()) {
            return;
        }

        Map<Id, Job_Application__c> apps = new Map<Id, Job_Application__c>([
            SELECT Id, Status__c FROM Job_Application__c WHERE Id IN :appIds
        ]);

        Set<Id> selfIds = new Set<Id>();
        for (Offer__c o : records) {
            if (o.Id != null) {
                selfIds.add(o.Id);
            }
        }
        Map<Id, Integer> activeCount = new Map<Id, Integer>();
        for (AggregateResult ar : [
            SELECT Job_Application__c appId, COUNT(Id) c
            FROM   Offer__c
            WHERE  Job_Application__c IN :appIds
              AND  Status__c IN :ACTIVE_OFFER_STATUSES
              AND  Id NOT IN :selfIds
            GROUP BY Job_Application__c
        ]) {
            activeCount.put((Id) ar.get('appId'), (Integer) ar.get('c'));
        }

        for (Offer__c o : records) {
            Job_Application__c app = apps.get(o.Job_Application__c);
            if (app == null) {
                continue;
            }
            Boolean isInsert = oldMap == null;
            if (isInsert && isClosed(app.Status__c)) {
                o.addError('Offers can’t be created on a ' + app.Status__c + ' application.');
                continue;
            }
            Boolean nowActive = ACTIVE_OFFER_STATUSES.contains(o.Status__c);
            Boolean wasActive = !isInsert && ACTIVE_OFFER_STATUSES.contains(oldMap.get(o.Id).Status__c);
            if (nowActive && !wasActive) {
                Integer n = activeCount.containsKey(app.Id) ? activeCount.get(app.Id) : 0;
                if (n > 0) {
                    o.addError('This application already has an active offer. Decline or expire it first.');
                    continue;
                }
                activeCount.put(app.Id, n + 1); // guards duplicates within the same batch
            }
        }
    }

    // ─── Status roll-forward ─────────────────────────────────────────────────

    /** After insert on Interview__c: move parent application to Interview. */
    public static void advanceOnInterview(List<Interview__c> interviews) {
        Set<Id> appIds = new Set<Id>();
        for (Interview__c i : interviews) {
            if (i.Job_Application__c != null) {
                appIds.add(i.Job_Application__c);
            }
        }
        advance(appIds, 'Interview');
    }

    /** After insert on Offer__c: move parent application to Offer. */
    public static void advanceOnOffer(List<Offer__c> offers) {
        Set<Id> appIds = new Set<Id>();
        for (Offer__c o : offers) {
            if (o.Job_Application__c != null && ACTIVE_OFFER_STATUSES.contains(o.Status__c)) {
                appIds.add(o.Job_Application__c);
            }
        }
        advance(appIds, 'Offer');
    }

    /** Forward-only: never moves an application backwards or out of a closed status. */
    private static void advance(Set<Id> appIds, String target) {
        if (appIds.isEmpty()) {
            return;
        }
        Integer targetStage = APP_STAGE.get(target);
        List<Job_Application__c> updates = new List<Job_Application__c>();
        for (Job_Application__c app : [
            SELECT Id, Status__c FROM Job_Application__c WHERE Id IN :appIds
        ]) {
            if (isClosed(app.Status__c)) {
                continue;
            }
            Integer current = APP_STAGE.containsKey(app.Status__c) ? APP_STAGE.get(app.Status__c) : 0;
            if (current < targetStage) {
                updates.add(new Job_Application__c(Id = app.Id, Status__c = target));
            }
        }
        if (!updates.isEmpty()) {
            update updates;
        }
    }

    // ─── Files ───────────────────────────────────────────────────────────────

    /**
     * Shares application files with the applicant's Person Account so the
     * candidate profile keeps every resume across applications. Idempotent;
     * failures never block the caller (logged only).
     */
    public static void linkFilesToApplicants(Set<Id> applicationIds) {
        if (applicationIds == null || applicationIds.isEmpty()) {
            return;
        }
        Map<Id, Id> appToApplicant = new Map<Id, Id>();
        for (Job_Application__c app : [
            SELECT Id, Applicant__c FROM Job_Application__c
            WHERE  Id IN :applicationIds AND Applicant__c != null
        ]) {
            appToApplicant.put(app.Id, app.Applicant__c);
        }
        if (appToApplicant.isEmpty()) {
            return;
        }

        Map<Id, Set<Id>> docToApplicants = new Map<Id, Set<Id>>();
        for (ContentDocumentLink l : [
            SELECT ContentDocumentId, LinkedEntityId
            FROM   ContentDocumentLink
            WHERE  LinkedEntityId IN :appToApplicant.keySet()
        ]) {
            if (!docToApplicants.containsKey(l.ContentDocumentId)) {
                docToApplicants.put(l.ContentDocumentId, new Set<Id>());
            }
            docToApplicants.get(l.ContentDocumentId).add(appToApplicant.get(l.LinkedEntityId));
        }
        if (docToApplicants.isEmpty()) {
            return;
        }

        Set<String> existing = new Set<String>();
        for (ContentDocumentLink l : [
            SELECT ContentDocumentId, LinkedEntityId
            FROM   ContentDocumentLink
            WHERE  ContentDocumentId IN :docToApplicants.keySet()
              AND  LinkedEntityId IN :new Set<Id>(appToApplicant.values())
        ]) {
            existing.add(l.ContentDocumentId + ':' + l.LinkedEntityId);
        }

        List<ContentDocumentLink> toInsert = new List<ContentDocumentLink>();
        for (Id docId : docToApplicants.keySet()) {
            for (Id accountId : docToApplicants.get(docId)) {
                if (!existing.contains(docId + ':' + accountId)) {
                    toInsert.add(new ContentDocumentLink(
                        ContentDocumentId = docId,
                        LinkedEntityId    = accountId,
                        ShareType         = 'V',
                        Visibility        = 'AllUsers'
                    ));
                }
            }
        }
        if (toInsert.isEmpty()) {
            return;
        }
        for (Database.SaveResult sr : Database.insert(toInsert, false)) {
            if (!sr.isSuccess()) {
                System.debug(LoggingLevel.WARN, 'TM_RecruitingIntegrity file link failed: ' + sr.getErrors());
            }
        }
    }

    // ─── helpers ─────────────────────────────────────────────────────────────

    private static Boolean isClosed(String status) {
        return status != null && CLOSED_APP_STATUSES.contains(status);
    }

    private static String key(Id applicantId, Id reqId) {
        return String.valueOf(applicantId) + ':' + String.valueOf(reqId);
    }
}
