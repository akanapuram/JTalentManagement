// Remove TM_Offer_Approver from running user (separate txn before Extended-negative test).
Id psId = [SELECT Id FROM PermissionSet WHERE Name = 'TM_Offer_Approver' LIMIT 1].Id;
List<PermissionSetAssignment> psas = [
    SELECT Id FROM PermissionSetAssignment
    WHERE AssigneeId = :UserInfo.getUserId() AND PermissionSetId = :psId
];
if (psas.isEmpty()) {
    System.debug('INFO Running user already lacks TM_Offer_Approver');
} else {
    delete psas;
    System.debug('PASS Stripped TM_Offer_Approver from ' + UserInfo.getUserName());
}
System.debug('INFO hasExtend now (may still be cached until next request): ' +
    FeatureManagement.checkPermission('TM_Extend_Offers'));
