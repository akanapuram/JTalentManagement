// Assign TM Guest Job Browse to Recruitment Applicant site guest
// Assign TM Offer Approver to the running admin (UAT)
Id guestPs = [SELECT Id FROM PermissionSet WHERE Name = 'TM_Guest_Job_Browse' LIMIT 1].Id;
Id approverPs = [SELECT Id FROM PermissionSet WHERE Name = 'TM_Offer_Approver' LIMIT 1].Id;

User guest = [
    SELECT Id
    FROM User
    WHERE CommunityNickname = 'Recruitment_Applicant' AND UserType = 'Guest'
    LIMIT 1
];

List<PermissionSetAssignment> existing = [
    SELECT Id, AssigneeId, PermissionSetId
    FROM PermissionSetAssignment
    WHERE (AssigneeId = :guest.Id AND PermissionSetId = :guestPs)
       OR (AssigneeId = :UserInfo.getUserId() AND PermissionSetId = :approverPs)
];
Set<String> have = new Set<String>();
for (PermissionSetAssignment psa : existing) {
    have.add(psa.AssigneeId + ':' + psa.PermissionSetId);
}

List<PermissionSetAssignment> toInsert = new List<PermissionSetAssignment>();
String guestKey = guest.Id + ':' + guestPs;
if (!have.contains(guestKey)) {
    toInsert.add(new PermissionSetAssignment(AssigneeId = guest.Id, PermissionSetId = guestPs));
}
String approverKey = UserInfo.getUserId() + ':' + approverPs;
if (!have.contains(approverKey)) {
    toInsert.add(new PermissionSetAssignment(AssigneeId = UserInfo.getUserId(), PermissionSetId = approverPs));
}
if (!toInsert.isEmpty()) {
    insert toInsert;
    System.debug('Assigned ' + toInsert.size() + ' permission set(s).');
} else {
    System.debug('Permission sets already assigned.');
}

// Add current user to TM Offer Approvers group if missing
Group g = [SELECT Id FROM Group WHERE DeveloperName = 'TM_Offer_Approvers' AND Type = 'Regular' LIMIT 1];
List<GroupMember> gm = [
    SELECT Id FROM GroupMember WHERE GroupId = :g.Id AND UserOrGroupId = :UserInfo.getUserId()
];
if (gm.isEmpty()) {
    insert new GroupMember(GroupId = g.Id, UserOrGroupId = UserInfo.getUserId());
    System.debug('Added running user to TM_Offer_Approvers.');
}
