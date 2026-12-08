// Seed descriptions, salary ranges, hiring managers, and location/dept for published jobs.
Id hmId = [
    SELECT Id
    FROM User
    WHERE IsActive = true AND UserType = 'Standard'
    ORDER BY CreatedDate ASC
    LIMIT 1
].Id;

List<Job_Requisition__c> reqs = [
    SELECT Id, Name, Job_Title__c, Description__c, Salary_Range__c,
           Hiring_Manager__c, Department__c, Location__c, Employment_Type__c
    FROM Job_Requisition__c
    WHERE Publishing_Status__c = 'Published' OR Published__c = true
    ORDER BY Name ASC
];

Map<String, Map<String, String>> byTitle = new Map<String, Map<String, String>>{
    'Software Engineer II' => new Map<String, String>{
        'dept' => 'Technology',
        'loc' => 'Washington, DC (Hybrid)',
        'type' => 'Full-time',
        'salary' => '$115,000 – $145,000',
        'desc' =>
            'Design, build, and maintain public-sector applications that serve residents and agency staff.\n\n' +
            'You will work with product and program teams to deliver secure, accessible services; write well-tested Apex and LWC; ' +
            'and participate in code review and release planning.\n\n' +
            'Requirements: 3+ years software engineering experience, familiarity with Salesforce or comparable enterprise platforms, ' +
            'and a commitment to inclusive, accessible design.'
    },
    'Account Executive Public Sector' => new Map<String, String>{
        'dept' => 'Sales',
        'loc' => 'Remote (US)',
        'type' => 'Full-time',
        'salary' => '$95,000 – $130,000 + commission',
        'desc' =>
            'Own a portfolio of state and local government accounts and help agencies adopt Talent Management solutions.\n\n' +
            'You will prospect and qualify opportunities, run discovery and demos, partner with solution engineers, ' +
            'and manage proposals through close.\n\n' +
            'Requirements: 4+ years B2B or public-sector sales experience, strong written communication, ' +
            'and comfort navigating multi-stakeholder procurements.'
    },
    'Civil Engineer - Transportation' => new Map<String, String>{
        'dept' => 'Infrastructure',
        'loc' => 'Richmond, VA',
        'type' => 'Full-time',
        'salary' => '$90,000 – $120,000',
        'desc' =>
            'Support planning and delivery of transportation capital projects for public agencies.\n\n' +
            'Responsibilities include roadway and intersection design coordination, reviewing consultant deliverables, ' +
            'and supporting environmental and stakeholder reviews.\n\n' +
            'Requirements: PE license or EIT with path to PE, 3+ years transportation engineering experience, ' +
            'and proficiency with CAD / civil design tools.'
    },
    'HR Business Partner' => new Map<String, String>{
        'dept' => 'Human Resources',
        'loc' => 'Austin, TX (Hybrid)',
        'type' => 'Full-time',
        'salary' => '$100,000 – $125,000',
        'desc' =>
            'Partner with agency leaders on workforce planning, employee relations, and talent programs.\n\n' +
            'You will advise managers on performance and policy, support hiring plans, and help roll out engagement and development initiatives.\n\n' +
            'Requirements: 5+ years HRBP or related experience, strong coaching skills, and familiarity with public-sector HR practices.'
    },
    'Program Analyst (Budget)' => new Map<String, String>{
        'dept' => 'Finance',
        'loc' => 'Sacramento, CA',
        'type' => 'Full-time',
        'salary' => '$85,000 – $110,000',
        'desc' =>
            'Analyze program budgets, forecast spend, and prepare materials for leadership and oversight bodies.\n\n' +
            'You will maintain budget trackers, reconcile actuals, support grant and appropriation reporting, ' +
            'and improve financial processes with program teams.\n\n' +
            'Requirements: bachelor’s degree in finance, public administration, or related field; strong Excel skills; ' +
            'and experience with government or nonprofit budgeting preferred.'
    },
    'Cybersecurity Specialist' => new Map<String, String>{
        'dept' => 'Information Security',
        'loc' => 'Washington, DC',
        'type' => 'Full-time',
        'salary' => '$120,000 – $150,000',
        'desc' =>
            'Protect citizen and employee data across cloud and on-prem systems used by public agencies.\n\n' +
            'You will monitor threats, support vulnerability remediation, contribute to security reviews of new features, ' +
            'and help maintain compliance with agency security standards.\n\n' +
            'Requirements: 4+ years cybersecurity experience, familiarity with NIST frameworks, and relevant certification (e.g. Security+, CISSP) preferred.'
    },
    'Customer Success Manager' => new Map<String, String>{
        'dept' => 'Customer Success',
        'loc' => 'Chicago, IL (Hybrid)',
        'type' => 'Full-time',
        'salary' => '$90,000 – $115,000',
        'desc' =>
            'Help agency customers adopt Talent Management capabilities and realize outcomes after go-live.\n\n' +
            'You will run QBRs, track adoption health, coordinate enablement, and escalate product feedback to engineering and product teams.\n\n' +
            'Requirements: 3+ years customer success or account management experience, excellent facilitation skills, ' +
            'and experience with SaaS or civic technology preferred.'
    },
    'Data Analyst I' => new Map<String, String>{
        'dept' => 'Analytics',
        'loc' => 'Denver, CO (Hybrid)',
        'type' => 'Full-time',
        'salary' => '$75,000 – $95,000',
        'desc' =>
            'Turn operational data into clear insights for recruiting, hiring, and workforce programs.\n\n' +
            'You will build dashboards, clean and validate datasets, support ad hoc analysis requests, ' +
            'and document metrics definitions with stakeholders.\n\n' +
            'Requirements: strong SQL and spreadsheet skills, experience with BI tools (Tableau/Power BI/CRMA), ' +
            'and interest in public-sector workforce data.'
    },
    'Policy Advisor' => new Map<String, String>{
        'dept' => 'Policy & Strategy',
        'loc' => 'Washington, DC',
        'type' => 'Full-time',
        'salary' => '$95,000 – $125,000',
        'desc' =>
            'Advise leadership on talent policy, legislative developments, and cross-agency workforce initiatives.\n\n' +
            'You will draft briefings, coordinate stakeholder input, research peer practices, ' +
            'and support implementation of new policy guidance.\n\n' +
            'Requirements: 4+ years policy, government affairs, or public administration experience; excellent writing; ' +
            'and ability to synthesize complex topics for executives.'
    }
};

Integer updated = 0;
for (Job_Requisition__c r : reqs) {
    Map<String, String> meta = byTitle.get(r.Job_Title__c);
    if (meta == null) {
        // Fallback keyed by position order if title missing
        continue;
    }
    r.Department__c = meta.get('dept');
    r.Location__c = meta.get('loc');
    r.Employment_Type__c = meta.get('type');
    r.Salary_Range__c = meta.get('salary');
    r.Description__c = meta.get('desc');
    r.Hiring_Manager__c = hmId;
    updated++;
}
update reqs;
System.debug('Seeded posting details for ' + updated + ' of ' + reqs.size() + ' published jobs; hiringManager=' + hmId);
