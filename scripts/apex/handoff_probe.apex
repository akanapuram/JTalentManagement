// Org state probe for remaining HANDOFF tasks
System.debug('=== TM HANDOFF probe ===');

for (RecordType rt : [
    SELECT DeveloperName, Name, IsPersonType, IsActive
    FROM RecordType
    WHERE SObjectType = 'Account' AND IsPersonType = true
]) {
    System.debug('PA RT: ' + rt.DeveloperName + ' | ' + rt.Name + ' active=' + rt.IsActive);
}

Integer oh = [SELECT COUNT() FROM OperatingHours WHERE Name = 'TM Interview Hours'];
Integer sr = [
    SELECT COUNT()
    FROM ServiceResource
    WHERE Name LIKE '%(TM)%' OR RelatedRecordId = :UserInfo.getUserId()
];
Integer st = [
    SELECT COUNT()
    FROM ServiceTerritory
    WHERE Name LIKE 'TM%' OR Name LIKE '%Interview%'
];
Integer stm = [SELECT COUNT() FROM ServiceTerritoryMember];
System.debug('OH=' + oh + ' SR=' + sr + ' ST(TM/Interview)=' + st + ' STM=' + stm);

List<ServiceResource> srs = [
    SELECT Id, Name, IsActive
    FROM ServiceResource
    WHERE RelatedRecordId = :UserInfo.getUserId()
];
System.debug('Admin SRs: ' + srs);

for (Network n : [
    SELECT Id, Name, Status, UrlPathPrefix
    FROM Network
    WHERE Name LIKE '%Recruit%' OR UrlPathPrefix LIKE '%recruit%'
]) {
    System.debug(
        'Network: ' + n.Name + ' status=' + n.Status +
        ' prefix=' + n.UrlPathPrefix + ' id=' + n.Id
    );
}

Group q = [
    SELECT Id, Name
    FROM Group
    WHERE DeveloperName = 'TM_New_Applications' AND Type = 'Queue'
    LIMIT 1
];
Integer qm = [SELECT COUNT() FROM GroupMember WHERE GroupId = :q.Id];
System.debug('Queue TM_New_Applications members=' + qm);

Integer p = [SELECT COUNT() FROM PresenceUserConfig WHERE DeveloperName = 'TM_HR_Presence'];
System.debug('Presence TM_HR_Presence=' + p);

try {
    for (MatchingRule mr : [
        SELECT DeveloperName, MasterLabel, SobjectSubtype, MatchEngine, RuleStatus
        FROM MatchingRule
        WHERE SobjectType = 'Account'
        LIMIT 20
    ]) {
        System.debug(
            'MatchRule: ' + mr.DeveloperName +
            ' subtype=' + mr.SobjectSubtype +
            ' status=' + mr.RuleStatus
        );
    }
} catch (Exception e) {
    System.debug('WARN MatchingRule: ' + e.getMessage());
}

try {
    Integer faq = [
        SELECT COUNT()
        FROM Knowledge__kav
        WHERE UrlName LIKE 'tm-%' AND PublishStatus = 'Online'
    ];
    System.debug('Online TM FAQs=' + faq);
} catch (Exception e) {
    System.debug('WARN FAQ: ' + e.getMessage());
}

// Permission set assignments for admin
for (PermissionSetAssignment psa : [
    SELECT PermissionSet.Name
    FROM PermissionSetAssignment
    WHERE AssigneeId = :UserInfo.getUserId()
      AND PermissionSet.Name LIKE 'TM_%'
]) {
    System.debug('Admin PS: ' + psa.PermissionSet.Name);
}

System.debug('=== probe complete ===');
