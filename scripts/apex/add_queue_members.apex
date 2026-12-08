// Add running user + all TM_HR_Recruiter assignees to TM New Applications queue.
Group q = [
    SELECT Id FROM Group
    WHERE DeveloperName = 'TM_New_Applications' AND Type = 'Queue'
    LIMIT 1
];
Id recruiterPs = [SELECT Id FROM PermissionSet WHERE Name = 'TM_HR_Recruiter' LIMIT 1].Id;
Set<Id> candidates = new Set<Id>{ UserInfo.getUserId() };
for (PermissionSetAssignment psa : [
    SELECT AssigneeId FROM PermissionSetAssignment WHERE PermissionSetId = :recruiterPs
]) {
    candidates.add(psa.AssigneeId);
}

Set<Id> already = new Set<Id>();
for (GroupMember gm : [
    SELECT UserOrGroupId FROM GroupMember WHERE GroupId = :q.Id AND UserOrGroupId IN :candidates
]) {
    already.add(gm.UserOrGroupId);
}

List<GroupMember> toInsert = new List<GroupMember>();
for (Id uid : candidates) {
    if (!already.contains(uid)) {
        toInsert.add(new GroupMember(GroupId = q.Id, UserOrGroupId = uid));
    }
}
if (toInsert.isEmpty()) {
    System.debug('INFO All TM recruiters already queue members (' + candidates.size() + ')');
} else {
    insert toInsert;
    System.debug('PASS Added ' + toInsert.size() + ' member(s) to TM_New_Applications');
}
