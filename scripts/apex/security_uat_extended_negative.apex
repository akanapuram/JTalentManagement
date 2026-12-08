// Must run in a NEW transaction after security_uat_strip_approver.apex
// Expect: cannot set Offer Status = Extended without TM_Extend_Offers.

Boolean hasExtend = FeatureManagement.checkPermission('TM_Extend_Offers');
System.debug('INFO has TM_Extend_Offers: ' + hasExtend);
if (hasExtend) {
    System.debug('FAIL Still have TM_Extend_Offers — strip did not stick or another PS grants CP');
} else {
    Id paRt = [
        SELECT Id FROM RecordType
        WHERE SObjectType = 'Account' AND IsPersonType = true AND IsActive = true
        LIMIT 1
    ].Id;
    Job_Requisition__c req = new Job_Requisition__c(Publishing_Status__c = 'Published');
    insert req;
    Account person = new Account(
        FirstName = 'Neg',
        LastName = 'UAT',
        RecordTypeId = paRt,
        PersonEmail = 'neg.uat.' + String.valueOf(Datetime.now().getTime()) + '@example.com'
    );
    insert person;
    Job_Application__c app = new Job_Application__c(
        Applicant__c = person.Id,
        Job_Requisition__c = req.Id,
        Status__c = 'Submitted'
    );
    insert app;
    Offer__c offer = new Offer__c(
        Job_Application__c = app.Id,
        Proposed_Title__c = 'Blocked Role',
        Proposed_Compensation__c = 88000,
        Start_Date__c = Date.today().addDays(5),
        Status__c = 'Pending Approval'
    );
    insert offer;
    try {
        offer.Status__c = 'Extended';
        update offer;
        System.debug('FAIL Extended allowed without TM_Extend_Offers');
    } catch (DmlException e) {
        System.debug('PASS Extended blocked without permission: ' + e.getDmlMessage(0));
    }
}
