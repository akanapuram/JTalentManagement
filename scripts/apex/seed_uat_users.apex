// Idempotent TM UAT users: Recruiter (no Extend), Approver, Interviewer.
// Assigns PS, queue membership, Offer Approvers group. Sets passwords for console login.

Id standardProfileId = [
    SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1
].Id;
Id recruiterPs = [SELECT Id FROM PermissionSet WHERE Name = 'TM_HR_Recruiter' LIMIT 1].Id;
Id approverPs = [SELECT Id FROM PermissionSet WHERE Name = 'TM_Offer_Approver' LIMIT 1].Id;
Id interviewerPs = [SELECT Id FROM PermissionSet WHERE Name = 'TM_Interviewer' LIMIT 1].Id;

String orgKey = UserInfo.getOrganizationId().toLowerCase();
String emailDomain = 'example.com';

Map<String, Map<String, String>> specs = new Map<String, Map<String, String>>{
    'recruiter' => new Map<String, String>{
        'alias' => 'tmrec',
        'first' => 'TM',
        'last' => 'RecruiterUAT',
        'username' => 'tm.recruiter.uat.' + orgKey + '@' + emailDomain,
        'nickname' => 'tm_recruiter_uat',
        'ps' => 'recruiter'
    },
    'approver' => new Map<String, String>{
        'alias' => 'tmapp',
        'first' => 'TM',
        'last' => 'ApproverUAT',
        'username' => 'tm.approver.uat.' + orgKey + '@' + emailDomain,
        'nickname' => 'tm_approver_uat',
        'ps' => 'approver'
    },
    'interviewer' => new Map<String, String>{
        'alias' => 'tmint',
        'first' => 'TM',
        'last' => 'InterviewerUAT',
        'username' => 'tm.interviewer.uat.' + orgKey + '@' + emailDomain,
        'nickname' => 'tm_interviewer_uat',
        'ps' => 'interviewer'
    }
};

Map<String, Id> userIds = new Map<String, Id>();
List<User> toInsert = new List<User>();
Map<String, Integer> insertIndex = new Map<String, Integer>();

for (String key : specs.keySet()) {
    Map<String, String> s = specs.get(key);
    List<User> existing = [
        SELECT Id, Username, IsActive FROM User WHERE Username = :s.get('username') LIMIT 1
    ];
    if (!existing.isEmpty()) {
        User u = existing[0];
        if (!u.IsActive) {
            u.IsActive = true;
            update u;
            System.debug('PASS Reactivated ' + u.Username);
        } else {
            System.debug('INFO Exists ' + u.Username);
        }
        userIds.put(key, u.Id);
    } else {
        insertIndex.put(key, toInsert.size());
        toInsert.add(new User(
            FirstName = s.get('first'),
            LastName = s.get('last'),
            Alias = s.get('alias'),
            Email = s.get('username'),
            Username = s.get('username'),
            CommunityNickname = s.get('nickname'),
            ProfileId = standardProfileId,
            TimeZoneSidKey = UserInfo.getTimeZone().getID(),
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            IsActive = true
        ));
    }
}

if (!toInsert.isEmpty()) {
    insert toInsert;
    for (String key : insertIndex.keySet()) {
        userIds.put(key, toInsert[insertIndex.get(key)].Id);
        System.debug('PASS Created ' + toInsert[insertIndex.get(key)].Username);
    }
}

// Permission sets (recruiter must NOT get Offer Approver)
Map<String, Id> psByRole = new Map<String, Id>{
    'recruiter' => recruiterPs,
    'approver' => approverPs,
    'interviewer' => interviewerPs
};
List<PermissionSetAssignment> psaInsert = new List<PermissionSetAssignment>();
for (String key : userIds.keySet()) {
    Id uid = userIds.get(key);
    Id psId = psByRole.get(key);
    Integer have = [
        SELECT COUNT() FROM PermissionSetAssignment
        WHERE AssigneeId = :uid AND PermissionSetId = :psId
    ];
    if (have == 0) {
        psaInsert.add(new PermissionSetAssignment(AssigneeId = uid, PermissionSetId = psId));
    }
    // Approver also gets recruiter CRUD for console UAT
    if (key == 'approver') {
        Integer haveRec = [
            SELECT COUNT() FROM PermissionSetAssignment
            WHERE AssigneeId = :uid AND PermissionSetId = :recruiterPs
        ];
        if (haveRec == 0) {
            psaInsert.add(new PermissionSetAssignment(AssigneeId = uid, PermissionSetId = recruiterPs));
        }
    }
    // Ensure recruiter does not have Offer Approver
    if (key == 'recruiter') {
        List<PermissionSetAssignment> bad = [
            SELECT Id FROM PermissionSetAssignment
            WHERE AssigneeId = :uid AND PermissionSetId = :approverPs
        ];
        if (!bad.isEmpty()) {
            delete bad;
            System.debug('PASS Removed TM_Offer_Approver from recruiter UAT user');
        }
    }
}
if (!psaInsert.isEmpty()) {
    insert psaInsert;
    System.debug('PASS Assigned ' + psaInsert.size() + ' permission set(s)');
}

// Queue membership for recruiter + approver + running admin
Group q = [
    SELECT Id FROM Group WHERE DeveloperName = 'TM_New_Applications' AND Type = 'Queue' LIMIT 1
];
Set<Id> queueUsers = new Set<Id>{ UserInfo.getUserId(), userIds.get('recruiter'), userIds.get('approver') };
List<GroupMember> qmInsert = new List<GroupMember>();
for (Id uid : queueUsers) {
    if (uid == null) continue;
    Integer have = [SELECT COUNT() FROM GroupMember WHERE GroupId = :q.Id AND UserOrGroupId = :uid];
    if (have == 0) {
        qmInsert.add(new GroupMember(GroupId = q.Id, UserOrGroupId = uid));
    }
}
if (!qmInsert.isEmpty()) {
    insert qmInsert;
    System.debug('PASS Added ' + qmInsert.size() + ' queue member(s)');
}

// Offer Approvers public group — approver UAT + admin
Group og = [
    SELECT Id FROM Group WHERE DeveloperName = 'TM_Offer_Approvers' AND Type = 'Regular' LIMIT 1
];
for (Id uid : new Set<Id>{ UserInfo.getUserId(), userIds.get('approver') }) {
    if (uid == null) continue;
    Integer have = [SELECT COUNT() FROM GroupMember WHERE GroupId = :og.Id AND UserOrGroupId = :uid];
    if (have == 0) {
        insert new GroupMember(GroupId = og.Id, UserOrGroupId = uid);
        System.debug('PASS Added user to TM_Offer_Approvers: ' + uid);
    }
}

// Passwords for interactive UAT login (trial only)
String uatPassword = 'TM_Uat_Pass_2026!';
for (String key : userIds.keySet()) {
    try {
        System.setPassword(userIds.get(key), uatPassword);
        System.debug('PASS Password set for ' + specs.get(key).get('username'));
    } catch (Exception e) {
        System.debug('WARN setPassword ' + key + ': ' + e.getMessage());
    }
}

System.debug('=== TM UAT users ready ===');
System.debug('Recruiter (no Extend): ' + specs.get('recruiter').get('username'));
System.debug('Approver: ' + specs.get('approver').get('username'));
System.debug('Interviewer: ' + specs.get('interviewer').get('username'));
System.debug('Password (all): ' + uatPassword);
