trigger TM_OfferTrigger on Offer__c (before insert, before update, after insert, after update) {
    if (Trigger.isBefore) {
        TM_RecruitingIntegrity.validateOffers(Trigger.new, Trigger.isUpdate ? Trigger.oldMap : null);
        return;
    }
    if (Trigger.isInsert) {
        TM_RecruitingIntegrity.advanceOnOffer(Trigger.new);
        return;
    }
    List<Offer__c> accepted = new List<Offer__c>();
    for (Offer__c offer : Trigger.new) {
        Offer__c oldRec = Trigger.oldMap.get(offer.Id);
        if (offer.Status__c == 'Accepted' && oldRec.Status__c != 'Accepted') {
            accepted.add(offer);
        }
    }
    if (!accepted.isEmpty()) {
        TM_EmployeeConversionService.convertOnOfferAccepted(accepted);
    }
}
