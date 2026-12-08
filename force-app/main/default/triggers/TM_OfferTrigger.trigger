trigger TM_OfferTrigger on Offer__c (after update) {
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
