// Probe users/profiles/licenses for remaining automation
System.debug('=== TM automation targets ===');

for (Profile p : [
    SELECT Id, Name
    FROM Profile
    WHERE Name IN (
        'System Administrator', 'Standard User', 'Sales User',
        'SDO-Sales', 'SDO-Service', 'Minimum Access - Salesforce'
    )
    OR Name LIKE '%HR%'
    OR Name LIKE '%Recruit%'
    ORDER BY Name
]) {
    System.debug('Profile: ' + p.Name + ' ' + p.Id);
}

for (UserLicense ul : [
    SELECT Id, Name, TotalLicenses, UsedLicenses
    FROM UserLicense
    WHERE Name IN ('Salesforce', 'Salesforce Platform', 'Customer Community', 'Customer Community Plus', 'Customer Community Login')
]) {
    System.debug('License: ' + ul.Name + ' used=' + ul.UsedLicenses + '/' + ul.TotalLicenses);
}

for (User u : [
    SELECT Id, Name, Username, Profile.Name, IsActive, UserType
    FROM User
    WHERE IsActive = true AND UserType = 'Standard'
    ORDER BY CreatedDate
    LIMIT 15
]) {
    System.debug('User: ' + u.Username + ' | ' + u.Profile.Name);
}

// Who already has TM PS?
for (PermissionSetAssignment psa : [
    SELECT Assignee.Username, PermissionSet.Name
    FROM PermissionSetAssignment
    WHERE PermissionSet.Name LIKE 'TM_%'
    ORDER BY PermissionSet.Name, Assignee.Username
]) {
    System.debug('PSA: ' + psa.PermissionSet.Name + ' -> ' + psa.Assignee.Username);
}

// Layout assignments for TM Person Account Layout
try {
    // Tooling not available in Apex anon easily; skip
} catch (Exception e) {
}

System.debug('=== probe done ===');
