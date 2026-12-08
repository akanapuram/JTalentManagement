// Assign Phase 8 permission sets to TM Careers guest (+ log Employee Hub guest).
Id careersGuestPs = [SELECT Id FROM PermissionSet WHERE Name = 'TM_Careers_Guest' LIMIT 1].Id;

User careersGuest = [
    SELECT Id FROM User
    WHERE CommunityNickname = 'TM_Careers' AND UserType = 'Guest'
    LIMIT 1
];

List<PermissionSetAssignment> existing = [
    SELECT Id FROM PermissionSetAssignment
    WHERE AssigneeId = :careersGuest.Id AND PermissionSetId = :careersGuestPs
];
if (existing.isEmpty()) {
    insert new PermissionSetAssignment(
        AssigneeId = careersGuest.Id,
        PermissionSetId = careersGuestPs
    );
    System.debug('Assigned TM_Careers_Guest to TM Careers site guest.');
} else {
    System.debug('TM_Careers_Guest already assigned.');
}

User employeeGuest = [
    SELECT Id, Name FROM User
    WHERE CommunityNickname = 'TM_Employee_Hub' AND UserType = 'Guest'
    LIMIT 1
];
System.debug('TM Employee Hub guest (no job browse PS by design): ' + employeeGuest.Name);

System.debug('Manual: Experience Workspaces → Members');
System.debug('  TM Careers members → TM_Careers_Member (+ self-reg TM_Applicant)');
System.debug('  TM Employee Hub members → TM_Employee_Community (TM_Employee RT users)');
