/**
 * TM_OfferPortalService — offer viewing and decision service for the
 * Experience Cloud Careers portal.
 *
 * Security model:
 *  - Outer class runs WITH SHARING so all SOQL respects OWD/sharing rules.
 *  - decideOffer performs ownership verification in the with-sharing context
 *    BEFORE delegating the DML to the private OfferUpdater inner class
 *    (without sharing).  This mirrors the pattern used in Screen Flows where
 *    the community user typically lacks Offer edit permissions but must still
 *    be able to Accept/Decline an offer addressed to them.
 *
 * Conversion: TM_EmployeeConversionService.convertOnOfferAccepted is invoked
 * via the Offer__c trigger when Status transitions to 'Accepted'.
 */
public with sharing class TM_OfferPortalService {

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

    // ─── Read methods ────────────────────────────────────────────────────────

    /**
     * Retrieves a single offer; verifies the caller is the applicant.
     * Returns all offer fields plus the linked job title for display.
     */
    @AuraEnabled(cacheable=true)
    public static Offer__c getOffer(Id offerId) {
        Id accountId = currentPersonAccountId();
        if (accountId == null) {
            throw new AuraHandledException('Please sign in to continue.');
        }
        List<Offer__c> offers = [
            SELECT Id, Status__c, Start_Date__c, Proposed_Title__c,
                   Proposed_Compensation__c, Proposed_Department__c,
                   Terms__c, Expiration_Date__c, Decision_Date__c,
                   Job_Application__c,
                   Job_Application__r.Applicant__c,
                   Job_Application__r.Job_Requisition__r.Name
            FROM   Offer__c
            WHERE  Id = :offerId
            LIMIT  1
        ];
        if (offers.isEmpty()) {
            throw new AuraHandledException('Offer not found.');
        }
        if (offers[0].Job_Application__r.Applicant__c != accountId) {
            throw new AuraHandledException('Access denied.');
        }
        return offers[0];
    }

    /**
     * Returns all Extended offers for the current applicant.
     * Used on the portal dashboard to surface pending decisions.
     */
    @AuraEnabled(cacheable=true)
    public static List<Offer__c> getMyExtendedOffers() {
        Id accountId = currentPersonAccountId();
        if (accountId == null) {
            throw new AuraHandledException('Please sign in to continue.');
        }
        return [
            SELECT Id, Status__c, Start_Date__c, Proposed_Title__c,
                   Proposed_Compensation__c, Expiration_Date__c,
                   Job_Application__r.Job_Requisition__r.Name
            FROM   Offer__c
            WHERE  Job_Application__r.Applicant__c = :accountId
              AND  Status__c = 'Extended'
            ORDER BY Start_Date__c ASC NULLS LAST
        ];
    }

    // ─── Decision method ─────────────────────────────────────────────────────

    /**
     * Records the applicant's Accept or Decline decision on an Extended offer.
     *
     * Flow:
     *  1. Validate the decision value (fast-fail on bad input).
     *  2. Verify the caller is authenticated.
     *  3. Load offer in the WITH SHARING context to confirm ownership and
     *     that the status is still 'Extended'.
     *  4. Delegate the DML to OfferUpdater (without sharing) so a community
     *     user whose profile lacks Offer edit access can still commit their
     *     decision — mirroring what a Screen Flow would do automatically.
     *
     * When Status is set to 'Accepted', the Offer__c trigger fires
     * TM_EmployeeConversionService.convertOnOfferAccepted automatically.
     */
    @AuraEnabled
    public static void decideOffer(Id offerId, String decision) {
        // 1 — validate decision first so callers receive a clear message
        if (decision != 'Accept' && decision != 'Decline') {
            throw new AuraHandledException(
                'Invalid decision. Allowed values: Accept, Decline.'
            );
        }

        // 2 — authentication check
        Id accountId = currentPersonAccountId();
        if (accountId == null) {
            throw new AuraHandledException('Please sign in to continue.');
        }

        // 3 — ownership + status verification (runs with sharing)
        List<Offer__c> offers = [
            SELECT Id, Status__c, Job_Application__r.Applicant__c
            FROM   Offer__c
            WHERE  Id = :offerId
            LIMIT  1
        ];
        if (offers.isEmpty()) {
            throw new AuraHandledException('Offer not found.');
        }
        if (offers[0].Job_Application__r.Applicant__c != accountId) {
            throw new AuraHandledException('Access denied.');
        }
        if (offers[0].Status__c != 'Extended') {
            throw new AuraHandledException(
                'This offer is no longer open for a decision (current status: '
                + offers[0].Status__c + ').'
            );
        }

        // 4 — DML via without-sharing inner class
        String newStatus = (decision == 'Accept') ? 'Accepted' : 'Declined';
        new OfferUpdater().updateOfferStatus(offerId, newStatus);
    }

    // ─── Without-sharing DML helper ──────────────────────────────────────────

    /**
     * Inner class deliberately declared without sharing so that community
     * users who lack edit access to Offer__c can still persist their
     * Accept / Decline decision.
     * This class performs NO security checks — the caller (decideOffer)
     * is responsible for all ownership and status validation before
     * calling this method.
     */
    private without sharing class OfferUpdater {
        public void updateOfferStatus(Id offerId, String newStatus) {
            update new Offer__c(
                Id            = offerId,
                Status__c     = newStatus,
                Decision_Date__c = Date.today()
            );
        }
    }
}
