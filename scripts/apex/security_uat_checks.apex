// Phase 7 security smoke checks (run as admin). Prints PASS/FAIL lines.
// Does not replace Sharing Debugger / Experience Builder UAT.

System.debug('=== TM Security UAT ===');

// 1) Guest sharing rule exists for published jobs
Integer guestRules = [
    SELECT COUNT()
    FROM Job_Requisition__Share
    WHERE RowCause = 'Rule'
    LIMIT 1
];
System.debug('INFO Job_Requisition share rows (sample): ' + guestRules);

// 2) Custom permission + validation present
Integer cps = [SELECT COUNT() FROM CustomPermission WHERE DeveloperName = 'TM_Extend_Offers'];
System.debug((cps == 1 ? 'PASS' : 'FAIL') + ' TM_Extend_Offers custom permission exists (' + cps + ')');

// 3) Permission sets
Set<String> needed = new Set<String>{
    'TM_HR_Recruiter', 'TM_Interviewer', 'TM_Applicant_Community',
    'TM_Guest_Job_Browse', 'TM_Offer_Approver'
};
Map<String, Id> psByName = new Map<String, Id>();
for (PermissionSet ps : [
    SELECT Id, Name FROM PermissionSet WHERE Name IN :needed
]) {
    psByName.put(ps.Name, ps.Id);
}
for (String n : needed) {
    System.debug((psByName.containsKey(n) ? 'PASS' : 'FAIL') + ' Permission set ' + n);
}

// 4) Offer Extended without custom permission should fail for a user lacking it —
//    validate rule metadata by attempting as current user IF they lack the CP.
Boolean hasExtend = FeatureManagement.checkPermission('TM_Extend_Offers');
System.debug('INFO Running user has TM_Extend_Offers: ' + hasExtend);

Job_Requisition__c req = new Job_Requisition__c(Publishing_Status__c = 'Published');
insert req;
Id paRt = [SELECT Id FROM RecordType WHERE SObjectType = 'Account' AND IsPersonType = true AND IsActive = true LIMIT 1].Id;
Account person = new Account(FirstName = 'UAT', LastName = 'Candidate', RecordTypeId = paRt, PersonEmail = 'uat.candidate@example.com');
insert person;
Job_Application__c app = new Job_Application__c(
    Applicant__c = person.Id,
    Job_Requisition__c = req.Id,
    Status__c = 'Submitted'
);
insert app;

Offer__c offer = new Offer__c(
    Job_Application__c = app.Id,
    Proposed_Title__c = 'UAT Role',
    Proposed_Compensation__c = 100000,
    Start_Date__c = Date.today().addDays(7),
    Status__c = 'Pending Approval'
);
insert offer;

if (!hasExtend) {
    try {
        offer.Status__c = 'Extended';
        update offer;
        System.debug('FAIL Extended allowed without TM_Extend_Offers');
    } catch (DmlException e) {
        System.debug('PASS Extended blocked without permission: ' + e.getDmlMessage(0));
    }
} else {
    System.debug('INFO Extended-without-permission deferred to multi-txn script (CP cached in-request). Run scripts/run_extended_negative_uat.sh');
}

// 5) Accept path creates Employment History
offer.Status__c = 'Extended';
if (hasExtend) {
    update offer;
} else {
    System.debug('INFO Assign TM_Offer_Approver then re-run for full accept path.');
}

offer = [SELECT Id, Status__c FROM Offer__c WHERE Id = :offer.Id];
if (offer.Status__c == 'Extended') {
    offer.Status__c = 'Accepted';
    update offer;
    Integer eh = [
        SELECT COUNT() FROM Employment_History__c
        WHERE Employee__c = :person.Id AND Change_Reason__c = 'Hire'
    ];
    System.debug((eh == 1 ? 'PASS' : 'FAIL') + ' Hire Employment History count=' + eh);
    String appStatus = [SELECT Status__c FROM Job_Application__c WHERE Id = :app.Id].Status__c;
    System.debug((appStatus == 'Hired' ? 'PASS' : 'FAIL') + ' Application status=' + appStatus);
} else {
    System.debug('SKIP Accept conversion (offer not Extended)');
}

// 6) Person RT status (TM_Employee PersonAccount RT preferred)
Integer employeePersonRts = [
    SELECT COUNT() FROM RecordType
    WHERE SObjectType = 'Account' AND IsPersonType = true AND IsActive = true
      AND (DeveloperName IN ('TM_Employee', 'Employee') OR Name = 'Employee')
];
System.debug((employeePersonRts > 0 ? 'PASS' : 'WARN') +
    ' Person Account Employee RT present (' + employeePersonRts + '). Deploy PersonAccount.TM_Employee or clone in Setup if WARN.');

// 7) Guest permission set assignment
Id guestPs = [SELECT Id FROM PermissionSet WHERE Name = 'TM_Guest_Job_Browse' LIMIT 1].Id;
Integer guestAssign = [
    SELECT COUNT() FROM PermissionSetAssignment
    WHERE PermissionSetId = :guestPs
      AND AssigneeId IN (
          SELECT Id FROM User WHERE CommunityNickname = 'Recruitment_Applicant' AND UserType = 'Guest'
      )
];
System.debug((guestAssign > 0 ? 'PASS' : 'FAIL') + ' Guest has TM_Guest_Job_Browse (' + guestAssign + ')');

// 8) Presence config
Integer presence = [SELECT COUNT() FROM PresenceUserConfig WHERE DeveloperName = 'TM_HR_Presence'];
System.debug((presence > 0 ? 'PASS' : 'WARN') + ' TM_HR_Presence config (' + presence + ')');

// 9) Applicant community PS must not grant HR object access
Id applicantPsId = psByName.get('TM_Applicant_Community');
if (applicantPsId != null) {
    Set<String> hrObjects = new Set<String>{
        'Employment_History__c', 'Benefit_Election__c', 'Benefit_Plan__c', 'Performance_Review__c'
    };
    Integer bad = [
        SELECT COUNT() FROM ObjectPermissions
        WHERE ParentId = :applicantPsId
          AND SobjectType IN :hrObjects
          AND (PermissionsRead = true OR PermissionsCreate = true OR PermissionsEdit = true)
    ];
    System.debug((bad == 0 ? 'PASS' : 'FAIL') +
        ' TM_Applicant_Community has no HR object CRUD (' + bad + ' bad rows)');
} else {
    System.debug('FAIL TM_Applicant_Community missing — cannot check HR object CRUD');
}

// 10) Guest PS should not expose Budget / Hiring Manager / Confidential
Id guestBrowsePs = psByName.get('TM_Guest_Job_Browse');
if (guestBrowsePs != null) {
    Integer sensitive = [
        SELECT COUNT() FROM FieldPermissions
        WHERE ParentId = :guestBrowsePs
          AND SobjectType = 'Job_Requisition__c'
          AND Field IN (
              'Job_Requisition__c.Budget__c',
              'Job_Requisition__c.Hiring_Manager__c',
              'Job_Requisition__c.Is_Confidential__c'
          )
          AND PermissionsRead = true
    ];
    System.debug((sensitive == 0 ? 'PASS' : 'FAIL') +
        ' Guest PS does not grant sensitive requisition fields (' + sensitive + ')');
}

// 11) Recruiter without Offer Approver should lack Extend CP (metadata expectation)
Id recruiterPs = psByName.get('TM_HR_Recruiter');
Id offerApproverPs = psByName.get('TM_Offer_Approver');
if (recruiterPs != null && offerApproverPs != null) {
    Integer recruiterHasCp = [
        SELECT COUNT() FROM SetupEntityAccess
        WHERE ParentId = :recruiterPs
          AND SetupEntityId IN (
              SELECT Id FROM CustomPermission WHERE DeveloperName = 'TM_Extend_Offers'
          )
    ];
    Integer approverHasCp = [
        SELECT COUNT() FROM SetupEntityAccess
        WHERE ParentId = :offerApproverPs
          AND SetupEntityId IN (
              SELECT Id FROM CustomPermission WHERE DeveloperName = 'TM_Extend_Offers'
          )
    ];
    System.debug((recruiterHasCp == 0 ? 'PASS' : 'FAIL') +
        ' TM_HR_Recruiter does not include TM_Extend_Offers (' + recruiterHasCp + ')');
    System.debug((approverHasCp > 0 ? 'PASS' : 'FAIL') +
        ' TM_Offer_Approver includes TM_Extend_Offers (' + approverHasCp + ')');
}

// 12) Guest sharing rule for published jobs
Integer guestShareRules = [
    SELECT COUNT() FROM Job_Requisition__Share
    WHERE RowCause = 'Rule' AND AccessLevel = 'Read'
];
System.debug((guestShareRules >= 0 ? 'INFO' : 'FAIL') +
    ' Job_Requisition Rule shares present (sample count used earlier). Confirm unpublished blocked via Sharing Debugger.');

// 13) CRT reports deployed (Report SOQL may be restricted in some orgs)
try {
    Integer offerRpts = [
        SELECT COUNT() FROM Report WHERE DeveloperName = 'TM_Offers_by_Status'
    ];
    Integer hireRpts = [
        SELECT COUNT() FROM Report WHERE DeveloperName = 'TM_Headcount_Hires'
    ];
    System.debug((offerRpts > 0 ? 'PASS' : 'FAIL') + ' Report TM_Offers_by_Status (' + offerRpts + ')');
    System.debug((hireRpts > 0 ? 'PASS' : 'FAIL') + ' Report TM_Headcount_Hires (' + hireRpts + ')');
} catch (Exception e) {
    System.debug('WARN Report SOQL unavailable: ' + e.getMessage());
}

// 14) Scheduler + Knowledge seeds
Integer oh = [SELECT COUNT() FROM OperatingHours WHERE Name = 'TM Interview Hours'];
Integer sr = [
    SELECT COUNT() FROM ServiceResource WHERE RelatedRecordId = :UserInfo.getUserId() AND IsActive = true
];
Integer st = [SELECT COUNT() FROM ServiceTerritory WHERE Name = 'TM Interview Territory' AND IsActive = true];
Integer stm = [
    SELECT COUNT() FROM ServiceTerritoryMember
    WHERE ServiceTerritory.Name = 'TM Interview Territory'
      AND ServiceResource.RelatedRecordId = :UserInfo.getUserId()
];
System.debug((oh > 0 ? 'PASS' : 'WARN') + ' TM Interview Hours OperatingHours (' + oh + ')');
System.debug((sr > 0 ? 'PASS' : 'WARN') + ' Active Service Resource for running user (' + sr + ')');
System.debug((st > 0 ? 'PASS' : 'WARN') + ' TM Interview Territory (' + st + ')');
System.debug((stm > 0 ? 'PASS' : 'WARN') + ' Admin linked to TM Interview Territory (' + stm + ')');

try {
    Integer tmFaqs = [
        SELECT COUNT() FROM Knowledge__kav
        WHERE UrlName LIKE 'tm-%' AND PublishStatus = 'Online'
    ];
    System.debug((tmFaqs >= 4 ? 'PASS' : 'WARN') + ' Online TM Knowledge FAQs (' + tmFaqs + ')');
} catch (Exception e) {
    System.debug('WARN Knowledge FAQ check skipped: ' + e.getMessage());
}

// 15) UAT users seeded (recruiter without Approver; approver; interviewer)
String orgKey = UserInfo.getOrganizationId().toLowerCase();
Map<String, String> uatUsers = new Map<String, String>{
    'recruiter' => 'tm.recruiter.uat.' + orgKey + '@example.com',
    'approver' => 'tm.approver.uat.' + orgKey + '@example.com',
    'interviewer' => 'tm.interviewer.uat.' + orgKey + '@example.com'
};
Map<String, Id> uatIds = new Map<String, Id>();
for (User u : [
    SELECT Id, Username FROM User WHERE Username IN :uatUsers.values() AND IsActive = true
]) {
    uatIds.put(u.Username, u.Id);
}
for (String role : uatUsers.keySet()) {
    String uname = uatUsers.get(role);
    System.debug((uatIds.containsKey(uname) ? 'PASS' : 'WARN') + ' UAT user ' + role + ' (' + uname + ')');
}
Id recruiterUat = uatIds.get(uatUsers.get('recruiter'));
Id approverUat = uatIds.get(uatUsers.get('approver'));
Id interviewerUat = uatIds.get(uatUsers.get('interviewer'));
if (recruiterUat != null && offerApproverPs != null) {
    Integer bad = [
        SELECT COUNT() FROM PermissionSetAssignment
        WHERE AssigneeId = :recruiterUat AND PermissionSetId = :offerApproverPs
    ];
    System.debug((bad == 0 ? 'PASS' : 'FAIL') + ' Recruiter UAT lacks TM_Offer_Approver (' + bad + ')');
}
if (approverUat != null && offerApproverPs != null) {
    Integer ok = [
        SELECT COUNT() FROM PermissionSetAssignment
        WHERE AssigneeId = :approverUat AND PermissionSetId = :offerApproverPs
    ];
    System.debug((ok > 0 ? 'PASS' : 'FAIL') + ' Approver UAT has TM_Offer_Approver (' + ok + ')');
}

// 16) Interviewer Manual share (inline if interviewer UAT exists)
if (interviewerUat != null) {
    Job_Requisition__c shareReq = new Job_Requisition__c(Publishing_Status__c = 'Published');
    insert shareReq;
    Account sharePerson = new Account(
        FirstName = 'Share',
        LastName = 'Inline',
        RecordTypeId = paRt,
        PersonEmail = 'share.inline.' + String.valueOf(Datetime.now().getTime()) + '@example.com'
    );
    insert sharePerson;
    Job_Application__c shareApp = new Job_Application__c(
        Applicant__c = sharePerson.Id,
        Job_Requisition__c = shareReq.Id,
        Status__c = 'Submitted'
    );
    insert shareApp;
    insert new Interview__c(
        Job_Application__c = shareApp.Id,
        Interviewer__c = interviewerUat,
        Scheduled_Start__c = Datetime.now().addDays(2)
    );
    Integer shares = [
        SELECT COUNT() FROM Job_Application__Share
        WHERE ParentId = :shareApp.Id
          AND UserOrGroupId = :interviewerUat
          AND RowCause = 'Manual'
    ];
    System.debug((shares > 0 ? 'PASS' : 'FAIL') + ' Interviewer Manual share count=' + shares);
} else {
    System.debug('WARN Interviewer share check skipped — seed_uat_users.apex first');
}

System.debug('=== TM Security UAT complete ===');
