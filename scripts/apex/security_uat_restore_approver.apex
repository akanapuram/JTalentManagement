// Restore TM_Offer_Approver on running user after Extended-negative test.
Id psId = [SELECT Id FROM PermissionSet WHERE Name = 'TM_Offer_Approver' LIMIT 1].Id;
Integer have = [
    SELECT COUNT() FROM PermissionSetAssignment
    WHERE AssigneeId = :UserInfo.getUserId() AND PermissionSetId = :psId
];
if (have == 0) {
    insert new PermissionSetAssignment(AssigneeId = UserInfo.getUserId(), PermissionSetId = psId);
    System.debug('PASS Restored TM_Offer_Approver for ' + UserInfo.getUserName());
} else {
    System.debug('INFO TM_Offer_Approver already assigned');
}

Group g = [SELECT Id FROM Group WHERE DeveloperName = 'TM_Offer_Approvers' AND Type = 'Regular' LIMIT 1];
Integer gm = [
    SELECT COUNT() FROM GroupMember WHERE GroupId = :g.Id AND UserOrGroupId = :UserInfo.getUserId()
];
if (gm == 0) {
    insert new GroupMember(GroupId = g.Id, UserOrGroupId = UserInfo.getUserId());
    System.debug('PASS Restored TM_Offer_Approvers group membership');
}
