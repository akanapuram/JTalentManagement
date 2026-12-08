// Verify Interview insert shares Job Application to Interviewer__c (Manual share).
String orgKey = UserInfo.getOrganizationId().toLowerCase();
String interviewerUsername = 'tm.interviewer.uat.' + orgKey + '@example.com';
List<User> interviewers = [
    SELECT Id, Username FROM User WHERE Username = :interviewerUsername AND IsActive = true LIMIT 1
];
if (interviewers.isEmpty()) {
    System.debug('WARN No TM Interviewer UAT user — run scripts/apex/seed_uat_users.apex first');
} else {
    Id interviewerId = interviewers[0].Id;
    Id paRt = [
        SELECT Id FROM RecordType
        WHERE SObjectType = 'Account' AND IsPersonType = true AND IsActive = true
        LIMIT 1
    ].Id;
    Job_Requisition__c req = new Job_Requisition__c(Publishing_Status__c = 'Published');
    insert req;
    Account person = new Account(
        FirstName = 'Share',
        LastName = 'UAT',
        RecordTypeId = paRt,
        PersonEmail = 'share.uat.' + String.valueOf(Datetime.now().getTime()) + '@example.com'
    );
    insert person;
    Job_Application__c app = new Job_Application__c(
        Applicant__c = person.Id,
        Job_Requisition__c = req.Id,
        Status__c = 'Submitted'
    );
    insert app;

    insert new Interview__c(
        Job_Application__c = app.Id,
        Interviewer__c = interviewerId,
        Scheduled_Start__c = Datetime.now().addDays(1)
    );

    Integer shares = [
        SELECT COUNT() FROM Job_Application__Share
        WHERE ParentId = :app.Id
          AND UserOrGroupId = :interviewerId
          AND RowCause = 'Manual'
          AND AccessLevel = 'Edit'
    ];
    System.debug((shares > 0 ? 'PASS' : 'FAIL') +
        ' Interviewer Manual share on Job Application count=' + shares);
}
