// Idempotent Recruitment Applicant community user (Person Account linked).
// Password: TM_Uat_Pass_2026!
// Login at /recruitmentapplicant/s with the username printed below.

Id netId = [SELECT Id FROM Network WHERE Name = 'Recruitment Applicant' LIMIT 1].Id;
Id profileId = [
    SELECT Id FROM Profile WHERE Name = 'Customer Community Plus User' LIMIT 1
].Id;
// Prefer standard PersonAccount — TM_Applicant may not be assigned to this profile.
Id rtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
    .get('PersonAccount').getRecordTypeId();

String orgKey = UserInfo.getOrganizationId().toLowerCase();
String username = 'tm.applicant.uat.' + orgKey + '@example.com';
String password = 'TM_Uat_Pass_2026!';

Account pa;
List<Account> existingPa = [
    SELECT Id, PersonContactId, PersonEmail
    FROM Account
    WHERE IsPersonAccount = true AND PersonEmail = :username
    LIMIT 1
];
if (existingPa.isEmpty()) {
    pa = new Account(
        RecordTypeId = rtId,
        FirstName = 'TM',
        LastName = 'ApplicantUAT',
        PersonEmail = username
    );
    insert pa;
    pa = [SELECT Id, PersonContactId FROM Account WHERE Id = :pa.Id];
    System.debug('Created Person Account ' + pa.Id);
} else {
    pa = existingPa[0];
    System.debug('Using existing Person Account ' + pa.Id);
}

User portalUser;
List<User> existingUsers = [
    SELECT Id, Username, IsActive, ContactId FROM User WHERE Username = :username LIMIT 1
];
if (existingUsers.isEmpty()) {
    portalUser = new User(
        FirstName = 'TM',
        LastName = 'ApplicantUAT',
        Alias = 'tmapu',
        Email = username,
        Username = username,
        CommunityNickname = 'tm_applicant_uat',
        ProfileId = profileId,
        ContactId = pa.PersonContactId,
        TimeZoneSidKey = UserInfo.getTimeZone().getID(),
        LocaleSidKey = 'en_US',
        EmailEncodingKey = 'UTF-8',
        LanguageLocaleKey = 'en_US',
        IsActive = true
    );
    insert portalUser;
    System.debug('Created portal user ' + portalUser.Id);
} else {
    portalUser = existingUsers[0];
    if (!portalUser.IsActive) {
        portalUser.IsActive = true;
        update portalUser;
    }
    System.debug('Using existing portal user ' + portalUser.Id);
}

System.setPassword(portalUser.Id, password);

// Network membership is managed in Experience Workspaces → Administration → Members.
// Ensure profile "Customer Community Plus User" is allowed on Recruitment Applicant.
Integer memberCount = [
    SELECT COUNT() FROM NetworkMember WHERE NetworkId = :netId AND MemberId = :portalUser.Id
];
System.debug(memberCount > 0
    ? 'Already a network member'
    : 'WARN Not a network member yet — add Customer Community Plus User under site Members / Member Profiles');

try {
    Id psId = [SELECT Id FROM PermissionSet WHERE Name = 'TM_Applicant_Community' LIMIT 1].Id;
    List<PermissionSetAssignment> psa = [
        SELECT Id FROM PermissionSetAssignment
        WHERE AssigneeId = :portalUser.Id AND PermissionSetId = :psId
        LIMIT 1
    ];
    if (psa.isEmpty()) {
        insert new PermissionSetAssignment(AssigneeId = portalUser.Id, PermissionSetId = psId);
        System.debug('Assigned TM_Applicant_Community');
    }
} catch (Exception e) {
    System.debug('WARN PS assign: ' + e.getMessage());
}

System.debug('PASS applicant login username=' + username + ' password=' + password);
System.debug('Site: /recruitmentapplicant/s');
