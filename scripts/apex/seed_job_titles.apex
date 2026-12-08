// Seed human-readable Job_Title__c on published requisitions (demo data).
List<Job_Requisition__c> reqs = [
    SELECT Id, Name, Job_Title__c
    FROM Job_Requisition__c
    WHERE Publishing_Status__c = 'Published' OR Published__c = true
    ORDER BY Name ASC
];

List<String> titles = new List<String>{
    'Software Engineer II',
    'Account Executive Public Sector',
    'Civil Engineer - Transportation',
    'HR Business Partner',
    'Program Analyst (Budget)',
    'Cybersecurity Specialist',
    'Customer Success Manager',
    'Data Analyst I',
    'Policy Advisor'
};

Integer i = 0;
for (Job_Requisition__c r : reqs) {
    r.Job_Title__c = titles[Math.mod(i, titles.size())];
    i++;
}
update reqs;
System.debug('Updated Job_Title__c on ' + reqs.size() + ' published requisitions');
