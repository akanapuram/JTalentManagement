/**
 * Shared portal identity helpers for TM Careers / Employee Hub LWCs.
 */
public with sharing class TM_PortalUserContext {
    public static Id currentPersonAccountId() {
        User u = [
            SELECT Id, AccountId, ContactId, Contact.AccountId
            FROM User
            WHERE Id = :UserInfo.getUserId()
            LIMIT 1
        ];
        if (u.ContactId != null && u.Contact.AccountId != null) {
            return u.Contact.AccountId;
        }
        if (u.AccountId != null) {
            return u.AccountId;
        }
        return null;
    }

    public static void requirePersonAccount() {
        if (currentPersonAccountId() == null) {
            throw new AuraHandledException('Please sign in to continue.');
        }
    }
}
