// Seeds a realistic, fully connected recruiting pipeline on top of the 9 published requisitions.
// - Enriches requisitions (budget, close date) and the admin's own applications
// - Adds 3 requisitions (Draft, In Review, Closed)
// - Adds 16 candidates (Person Account, TM_Applicant) and 17 applications across every stage
// - Interviews / offers / hires go through the real triggers (status roll-forward, conversion)
// Idempotent: candidates keyed by PersonEmail, new requisitions keyed by Job_Title__c.
// Resume PDFs: run scripts/seed_resumes.py afterwards (attaches PDFs + links them to applicants).

Id adminId       = UserInfo.getUserId();
Id interviewerId = [SELECT Id FROM User WHERE Username LIKE 'tm.interviewer.uat.%' AND IsActive = true LIMIT 1].Id;
Id approverId    = [SELECT Id FROM User WHERE Username LIKE 'tm.approver.uat.%' AND IsActive = true LIMIT 1].Id;
Id recruiterId   = [SELECT Id FROM User WHERE Username LIKE 'tm.recruiter.uat.%' AND IsActive = true LIMIT 1].Id;
Map<String, Schema.RecordTypeInfo> acctRts = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName();
// Prefer TM_Applicant; fall back to the standard Person Account RT when the running profile can't use it
Id applicantRt = (acctRts.containsKey('TM_Applicant') && acctRts.get('TM_Applicant').isAvailable())
    ? acctRts.get('TM_Applicant').getRecordTypeId()
    : acctRts.get('PersonAccount').getRecordTypeId();
Date today = Date.today();

// ── 1. Enrich existing requisitions ─────────────────────────────────────────
Map<String, Decimal> budgets = new Map<String, Decimal>{
    'Software Engineer II' => 145000, 'Account Executive Public Sector' => 130000,
    'Civil Engineer - Transportation' => 120000, 'HR Business Partner' => 125000,
    'Program Analyst (Budget)' => 110000, 'Cybersecurity Specialist' => 150000,
    'Customer Success Manager' => 115000, 'Data Analyst I' => 95000, 'Policy Advisor' => 125000
};
Integer i = 0;
List<Job_Requisition__c> reqUpdates = new List<Job_Requisition__c>();
for (Job_Requisition__c r : [SELECT Id, Job_Title__c, Budget__c, Close_Date__c, Hiring_Manager__c FROM Job_Requisition__c WHERE Job_Title__c IN :budgets.keySet() ORDER BY Name]) {
    if (r.Budget__c == null) r.Budget__c = budgets.get(r.Job_Title__c);
    if (r.Close_Date__c == null) r.Close_Date__c = today.addDays(21 + 7 * Math.mod(i, 6));
    if (r.Hiring_Manager__c == null) r.Hiring_Manager__c = adminId;
    reqUpdates.add(r);
    i++;
}
update reqUpdates;

// ── 2. New requisitions ─────────────────────────────────────────────────────
Map<String, Job_Requisition__c> newReqs = new Map<String, Job_Requisition__c>{
    'Grants Management Specialist' => new Job_Requisition__c(Job_Title__c = 'Grants Management Specialist', Publishing_Status__c = 'Draft',
        Department__c = 'Finance', Location__c = 'Atlanta, GA', Employment_Type__c = 'Full-time', Salary_Range__c = '$80,000 – $100,000',
        Budget__c = 100000, Close_Date__c = today.addDays(75), Hiring_Manager__c = adminId,
        Description__c = 'Manage the federal grant lifecycle from award through closeout.\n\nYou will review budgets, monitor sub-recipient compliance, and prepare financial reports for program offices.\n\nRequirements: 3+ years of grants or federal financial management experience; working knowledge of 2 CFR 200.'),
    'Senior Project Manager - IT Modernization' => new Job_Requisition__c(Job_Title__c = 'Senior Project Manager - IT Modernization', Publishing_Status__c = 'In Review',
        Department__c = 'Technology', Location__c = 'Washington, DC (Hybrid)', Employment_Type__c = 'Full-time', Salary_Range__c = '$130,000 – $160,000',
        Budget__c = 160000, Close_Date__c = today.addDays(60), Hiring_Manager__c = adminId,
        Description__c = 'Lead multi-year modernization programs that move legacy systems to secure cloud platforms.\n\nYou will own schedules, budgets, vendor delivery, and executive reporting.\n\nRequirements: PMP or equivalent; 7+ years delivering large IT programs in the public sector.'),
    'Communications Specialist' => new Job_Requisition__c(Job_Title__c = 'Communications Specialist', Publishing_Status__c = 'Published',
        Department__c = 'Public Affairs', Location__c = 'Remote (US)', Employment_Type__c = 'Full-time', Salary_Range__c = '$70,000 – $90,000',
        Budget__c = 90000, Close_Date__c = today.addDays(-5), Hiring_Manager__c = adminId,
        Description__c = 'Write and edit plain-language content for press releases, web pages, and internal newsletters.\n\nYou will coordinate with program leads and track campaign performance.\n\nRequirements: 2+ years in communications; excellent writing and editing skills.')
};
for (Job_Requisition__c r : [SELECT Id, Job_Title__c FROM Job_Requisition__c WHERE Job_Title__c IN :newReqs.keySet()]) {
    newReqs.remove(r.Job_Title__c);
}
if (!newReqs.isEmpty()) insert newReqs.values();

Map<String, Id> reqByTitle = new Map<String, Id>();
for (Job_Requisition__c r : [SELECT Id, Job_Title__c FROM Job_Requisition__c WHERE Job_Title__c != null]) {
    reqByTitle.put(r.Job_Title__c, r.Id);
}

// ── 3. Candidates ───────────────────────────────────────────────────────────
// first, last, city, phone
List<List<String>> people = new List<List<String>>{
    new List<String>{'Maya','Thompson','Arlington, VA','(703) 555-0141'},
    new List<String>{'Daniel','Ortiz','Silver Spring, MD','(301) 555-0187'},
    new List<String>{'Priya','Patel','Denver, CO','(720) 555-0112'},
    new List<String>{'James','Carter','Richmond, VA','(804) 555-0163'},
    new List<String>{'Aisha','Bello','Washington, DC','(202) 555-0129'},
    new List<String>{'Kevin','Nguyen','Alexandria, VA','(571) 555-0175'},
    new List<String>{'Laura','Simmons','Austin, TX','(512) 555-0148'},
    new List<String>{'Marcus','Reed','Columbus, OH','(614) 555-0136'},
    new List<String>{'Sofia','Alvarez','Chicago, IL','(312) 555-0190'},
    new List<String>{'Ethan','Brooks','Baltimore, MD','(410) 555-0157'},
    new List<String>{'Hannah','Kim','Fairfax, VA','(703) 555-0194'},
    new List<String>{'Omar','Haddad','Sacramento, CA','(916) 555-0122'},
    new List<String>{'Grace','Liu','Oakland, CA','(510) 555-0168'},
    new List<String>{'Tyler','Morgan','Phoenix, AZ','(602) 555-0110'},
    new List<String>{'Natalie','Foster','Round Rock, TX','(512) 555-0183'},
    new List<String>{'Rachel','Adams','Portland, OR','(503) 555-0151'}
};
Map<String, Account> byEmail = new Map<String, Account>();
for (List<String> p : people) {
    String email = (p[0] + '.' + p[1]).toLowerCase() + '@example.com';
    byEmail.put(email, new Account(RecordTypeId = applicantRt, FirstName = p[0], LastName = p[1], PersonEmail = email,
        Phone = p[3], PersonMailingCity = p[2].substringBefore(',')));
}
for (Account a : [SELECT Id, PersonEmail FROM Account WHERE IsPersonAccount = true AND PersonEmail IN :byEmail.keySet()]) {
    byEmail.get(a.PersonEmail).Id = a.Id;
}
List<Account> newPeople = new List<Account>();
for (Account a : byEmail.values()) if (a.Id == null) newPeople.add(a);
if (!newPeople.isEmpty()) insert newPeople;

// ── 4. Applications ─────────────────────────────────────────────────────────
// email key, job title, target stage, source, days ago submitted, citizen
List<List<String>> plan = new List<List<String>>{
    new List<String>{'kevin.nguyen','Software Engineer II','OfferExtended','Referral','24','Yes'},
    new List<String>{'ethan.brooks','Software Engineer II','Interview','Career Site','12','Yes'},
    new List<String>{'marcus.reed','Account Executive Public Sector','Screening','Agency','6','Yes'},
    new List<String>{'tyler.morgan','Account Executive Public Sector','Rejected','Career Site','19','Yes'},
    new List<String>{'james.carter','Civil Engineer - Transportation','Hired','Career Site','35','Yes'},
    new List<String>{'laura.simmons','HR Business Partner','InterviewScheduled','Internal','9','Yes'},
    new List<String>{'natalie.foster','HR Business Partner','Submitted','Career Site','2','Yes'},
    new List<String>{'grace.liu','Program Analyst (Budget)','OfferPending','Career Site','21','No'},
    new List<String>{'omar.haddad','Program Analyst (Budget)','Withdrawn','Career Site','15','Yes'},
    new List<String>{'daniel.ortiz','Cybersecurity Specialist','Interview','Referral','16','Yes'},
    new List<String>{'hannah.kim','Cybersecurity Specialist','Submitted','Career Site','3','Yes'},
    new List<String>{'sofia.alvarez','Customer Success Manager','OfferExtended','Career Site','27','Yes'},
    new List<String>{'maya.thompson','Customer Success Manager','Screening','Career Site','7','Yes'},
    new List<String>{'priya.patel','Data Analyst I','Interview','Career Site','11','No'},
    new List<String>{'aisha.bello','Data Analyst I','Submitted','Career Site','1','Yes'},
    new List<String>{'aisha.bello','Policy Advisor','Screening','Career Site','8','Yes'},
    new List<String>{'rachel.adams','Communications Specialist','Hired','Career Site','40','Yes'}
};

Map<String, String> letters = new Map<String, String>{
    'Software Engineer II' => 'I build reliable, accessible web services and have shipped Section 508–compliant applications used by thousands of residents.',
    'Account Executive Public Sector' => 'I have spent five years selling SaaS to state and local agencies and consistently exceeded quota while navigating public procurement.',
    'Civil Engineer - Transportation' => 'As a licensed EIT with corridor-study and roadway-design experience, I am eager to deliver safer transportation projects for Virginia.',
    'HR Business Partner' => 'I partner with leaders on workforce planning, employee relations, and retention, and I bring a data-informed approach to people decisions.',
    'Program Analyst (Budget)' => 'I prepare budget justifications and variance analyses and enjoy translating complex financial data for program leadership.',
    'Cybersecurity Specialist' => 'I hold Security+ and CISSP certifications and have led vulnerability management and incident response for a federal contractor.',
    'Customer Success Manager' => 'I manage a portfolio of public-sector accounts, driving adoption and renewals through clear success plans and regular executive reviews.',
    'Data Analyst I' => 'I turn messy operational data into clear dashboards using SQL and Tableau, and I document metric definitions with stakeholders.',
    'Policy Advisor' => 'I research workforce policy, draft briefings for executives, and coordinate input across agencies to reach practical recommendations.',
    'Communications Specialist' => 'I write plain-language content for public audiences and have run award-winning outreach campaigns for a city government.'
};

Map<String, Job_Application__c> appByKey = new Map<String, Job_Application__c>();
for (Job_Application__c a : [SELECT Id, Applicant__r.PersonEmail, Job_Requisition__r.Job_Title__c, Status__c FROM Job_Application__c WHERE Applicant__r.PersonEmail LIKE '%@example.com']) {
    appByKey.put(a.Applicant__r.PersonEmail.substringBefore('@') + '|' + a.Job_Requisition__r.Job_Title__c, a);
}
List<Job_Application__c> newApps = new List<Job_Application__c>();
for (List<String> p : plan) {
    String key = p[0] + '|' + p[1];
    if (appByKey.containsKey(key)) continue;
    String stage = p[2];
    Account cand = byEmail.get(p[0] + '@example.com');
    Boolean screened = stage != 'Submitted' && stage != 'Withdrawn';
    Job_Application__c a = new Job_Application__c(
        Applicant__c = cand.Id, Job_Requisition__c = reqByTitle.get(p[1]),
        Status__c = screened ? 'Screening' : 'Submitted', Source__c = p[3],
        Submitted_Date__c = today.addDays(-Integer.valueOf(p[4])), US_Citizen__c = p[5],
        Cover_Letter__c = 'Dear Hiring Team,\n\n' + letters.get(p[1]) + '\n\nThank you for considering my application.\n\n' + cand.FirstName + ' ' + cand.LastName,
        Resume_Notes__c = screened ? 'Recruiter screen: strong alignment with core requirements; recommended to proceed.' : null,
        OwnerId = recruiterId
    );
    newApps.add(a);
    appByKey.put(key, a);
}
if (!newApps.isEmpty()) insert newApps;

// ── 5. Interviews, offers, outcomes ─────────────────────────────────────────
List<Interview__c> interviews = new List<Interview__c>();
Map<String, Offer__c> offers = new Map<String, Offer__c>();
Map<String, Decimal> comp = new Map<String, Decimal>{
    'kevin.nguyen' => 132000, 'sofia.alvarez' => 104000, 'grace.liu' => 98000, 'james.carter' => 108000, 'rachel.adams' => 82000
};
Set<Id> newKeys = new Set<Id>();
for (Job_Application__c a : newApps) newKeys.add(a.Id);

for (List<String> p : plan) {
    Job_Application__c a = appByKey.get(p[0] + '|' + p[1]);
    if (!newKeys.contains(a.Id)) continue; // only build children for apps created in this run
    String stage = p[2];
    Datetime base = Datetime.newInstance(today.addDays(-Integer.valueOf(p[4]) + 5), Time.newInstance(14, 0, 0, 0));
    if (stage == 'Interview' || stage.startsWith('Offer') || stage == 'Hired') {
        Boolean pastPanel = stage != 'Interview';
        interviews.add(new Interview__c(Job_Application__c = a.Id, Interviewer__c = interviewerId, Scheduled_Start__c = base,
            Outcome__c = pastPanel ? 'Advanced' : 'Completed', Score__c = pastPanel ? 4.5 : 4.2, Weight__c = 1,
            Feedback__c = 'Clear communicator with relevant experience. Strong examples of delivering results; recommend advancing.'));
        if (pastPanel || p[0] == 'daniel.ortiz') {
            interviews.add(new Interview__c(Job_Application__c = a.Id, Interviewer__c = approverId, Scheduled_Start__c = base.addDays(4),
                Outcome__c = pastPanel ? 'Advanced' : 'Completed', Score__c = pastPanel ? 4.7 : 4.0, Weight__c = 1,
                Feedback__c = 'Hiring manager panel: solid technical depth and good team fit.'));
        }
        if (p[0] == 'ethan.brooks') {
            interviews.add(new Interview__c(Job_Application__c = a.Id, Interviewer__c = adminId, Scheduled_Start__c = Datetime.now().addDays(3),
                Outcome__c = 'Scheduled', Weight__c = 1));
        }
    } else if (stage == 'InterviewScheduled') {
        interviews.add(new Interview__c(Job_Application__c = a.Id, Interviewer__c = interviewerId,
            Scheduled_Start__c = Datetime.newInstance(today.addDays(2), Time.newInstance(15, 0, 0, 0)), Outcome__c = 'Scheduled', Weight__c = 1));
    } else if (stage == 'Rejected') {
        interviews.add(new Interview__c(Job_Application__c = a.Id, Interviewer__c = interviewerId, Scheduled_Start__c = base,
            Outcome__c = 'Rejected', Score__c = 2.1, Weight__c = 1,
            Feedback__c = 'Limited public-sector sales experience relative to role requirements; not advancing at this time.'));
    }
    if (comp.containsKey(p[0])) {
        offers.put(p[0], new Offer__c(Job_Application__c = a.Id, Proposed_Title__c = p[1],
            Proposed_Department__c = [SELECT Department__c FROM Job_Requisition__c WHERE Id = :a.Job_Requisition__c].Department__c,
            Proposed_Compensation__c = comp.get(p[0]), Start_Date__c = today.addDays(stage == 'Hired' ? 14 : 30),
            Status__c = 'Pending Approval',
            Terms__c = 'Full-time, exempt position. Includes health, dental, and vision coverage, retirement match, and 20 days of paid leave. Offer contingent on background check.'));
    }
}
if (!interviews.isEmpty()) insert interviews;          // rolls applications forward to Interview
if (!offers.isEmpty()) insert offers.values();         // rolls applications forward to Offer

// Extend: everything except the pending one
List<Offer__c> toExtend = new List<Offer__c>();
for (String k : offers.keySet()) {
    if (k != 'grace.liu') {
        Offer__c o = offers.get(k);
        toExtend.add(new Offer__c(Id = o.Id, Status__c = 'Extended', Expiration_Date__c = today.addDays(k == 'sofia.alvarez' ? 5 : 7)));
    }
}
if (!toExtend.isEmpty()) update toExtend;

// Accept: hires go through TM_EmployeeConversionService (Hired + Employment History + Employee RT)
List<Offer__c> toAccept = new List<Offer__c>();
for (String k : new List<String>{'james.carter', 'rachel.adams'}) {
    if (offers.containsKey(k)) {
        toAccept.add(new Offer__c(Id = offers.get(k).Id, Status__c = 'Accepted', Decision_Date__c = today.addDays(k == 'rachel.adams' ? -10 : -2)));
    }
}
if (!toAccept.isEmpty()) update toAccept;

// Final statuses for rejected / withdrawn
List<Job_Application__c> finals = new List<Job_Application__c>();
for (List<String> p : plan) {
    Job_Application__c a = appByKey.get(p[0] + '|' + p[1]);
    if (!newKeys.contains(a.Id)) continue;
    if (p[2] == 'Rejected') finals.add(new Job_Application__c(Id = a.Id, Status__c = 'Rejected'));
    if (p[2] == 'Withdrawn') finals.add(new Job_Application__c(Id = a.Id, Status__c = 'Withdrawn'));
}
if (!finals.isEmpty()) update finals;

// Close the Communications Specialist requisition now that it is filled
Job_Requisition__c comms = [SELECT Id, Publishing_Status__c FROM Job_Requisition__c WHERE Job_Title__c = 'Communications Specialist' LIMIT 1];
if (comms.Publishing_Status__c != 'Closed') { comms.Publishing_Status__c = 'Closed'; update comms; }

// ── 6. Enrich the admin's own applications ──────────────────────────────────
List<Job_Application__c> mine = [SELECT Id, US_Citizen__c, Cover_Letter__c, Job_Requisition__r.Job_Title__c FROM Job_Application__c WHERE Applicant__r.PersonEmail = :UserInfo.getUserEmail()];
for (Job_Application__c a : mine) {
    if (a.US_Citizen__c == null) a.US_Citizen__c = 'Yes';
    if (String.isBlank(a.Cover_Letter__c)) a.Cover_Letter__c = 'Dear Hiring Team,\n\n' + letters.get(a.Job_Requisition__r.Job_Title__c) + '\n\nThank you for your consideration.';
}
update mine;

System.debug('SEED_DONE candidates+' + newPeople.size() + ' apps+' + newApps.size() + ' interviews+' + interviews.size() + ' offers+' + offers.size());
