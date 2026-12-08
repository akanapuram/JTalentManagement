// Seed TM Interview Operating Hours, admin Service Resource, and FAQ Knowledge articles.
// Idempotent — safe to re-run. Knowledge publish re-queries KnowledgeArticleId after insert.

String ohName = 'TM Interview Hours';
List<OperatingHours> existingOh = [SELECT Id FROM OperatingHours WHERE Name = :ohName LIMIT 1];
OperatingHours oh;
if (existingOh.isEmpty()) {
    oh = new OperatingHours(Name = ohName, TimeZone = UserInfo.getTimeZone().getID());
    insert oh;
    List<TimeSlot> slots = new List<TimeSlot>();
    for (String day : new List<String>{
        'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'
    }) {
        slots.add(new TimeSlot(
            OperatingHoursId = oh.Id,
            DayOfWeek = day,
            StartTime = Time.newInstance(9, 0, 0, 0),
            EndTime = Time.newInstance(17, 0, 0, 0)
        ));
    }
    insert slots;
    System.debug('PASS Created Operating Hours: ' + ohName);
} else {
    oh = existingOh[0];
    System.debug('INFO Operating Hours already exists: ' + ohName);
}

Id adminId = UserInfo.getUserId();
List<ServiceResource> existingSr = [
    SELECT Id, Name, IsActive FROM ServiceResource WHERE RelatedRecordId = :adminId LIMIT 1
];
if (existingSr.isEmpty()) {
    ServiceResource sr = new ServiceResource(
        Name = UserInfo.getName() + ' (TM)',
        RelatedRecordId = adminId,
        ResourceType = 'T',
        IsActive = true
    );
    insert sr;
    System.debug('PASS Created Service Resource for ' + UserInfo.getUserName());
} else {
    ServiceResource sr = existingSr[0];
    if (!sr.IsActive) {
        sr.IsActive = true;
        update sr;
        System.debug('PASS Reactivated Service Resource');
    } else {
        System.debug('INFO Service Resource already exists for running user');
    }
}

Id faqRt;
for (RecordType rt : [
    SELECT Id, DeveloperName FROM RecordType
    WHERE SobjectType = 'Knowledge__kav' AND IsActive = true
]) {
    if (rt.DeveloperName == 'SDO_Knowledge_FAQ' || rt.DeveloperName.contains('FAQ')) {
        faqRt = rt.Id;
        break;
    }
}

List<Map<String, String>> faqs = new List<Map<String, String>>{
    new Map<String, String>{
        'title' => 'TM: How do I apply for a published job?',
        'url' => 'tm-how-to-apply',
        'summary' => 'Open a published job and use Apply for Job.',
        'answer' => 'Browse Published Jobs, open a requisition, and run Apply for Job. Your application is submitted with Status = Submitted for HR review.'
    },
    new Map<String, String>{
        'title' => 'TM: What happens in an interview?',
        'url' => 'tm-interview-process',
        'summary' => 'HR schedules interviews via Scheduler; interviewers score outcomes.',
        'answer' => 'After you apply, HR may book an interview. Interviewers record outcome and score. Put the Job Application Id in the Service Appointment Description when booking so Interview records sync automatically.'
    },
    new Map<String, String>{
        'title' => 'TM: How do I review an offer?',
        'url' => 'tm-review-offer',
        'summary' => 'When an offer is Extended, use Review Offer to accept or decline.',
        'answer' => 'Offers start as Pending Approval. An approver extends the offer. Candidates then use Review Offer to Accept or Decline. Accepting creates Employment History and sets the application to Hired.'
    },
    new Map<String, String>{
        'title' => 'TM: How do benefits elections work?',
        'url' => 'tm-benefit-elections',
        'summary' => 'Employees elect benefits after hire via Benefit Election flow.',
        'answer' => 'After hire, HR or the employee can run Benefit Election to choose a Benefit Plan. Elections are stored on Benefit Election records linked to the employee Person Account.'
    }
};

Integer created = 0;
Integer skipped = 0;
Integer published = 0;
for (Map<String, String> faq : faqs) {
    String urlName = faq.get('url');
    List<Knowledge__kav> existingArts = [
        SELECT Id, KnowledgeArticleId, PublishStatus
        FROM Knowledge__kav
        WHERE UrlName = :urlName
        LIMIT 1
    ];
    Knowledge__kav art;
    if (!existingArts.isEmpty()) {
        art = existingArts[0];
        skipped++;
    } else {
        art = new Knowledge__kav(
            Title = faq.get('title'),
            UrlName = urlName,
            Summary = faq.get('summary'),
            FAQ_Answer__c = faq.get('answer'),
            Language = 'en_US',
            IsVisibleInPkb = true
        );
        if (faqRt != null) {
            art.RecordTypeId = faqRt;
        }
        insert art;
        art = [
            SELECT Id, KnowledgeArticleId, PublishStatus
            FROM Knowledge__kav
            WHERE Id = :art.Id
        ];
        created++;
    }
    if (art.PublishStatus != 'Online' && art.KnowledgeArticleId != null) {
        try {
            KbManagement.PublishingService.publishArticle(art.KnowledgeArticleId, true);
            published++;
        } catch (Exception e) {
            System.debug('WARN publish ' + urlName + ': ' + e.getMessage());
        }
    }
}
System.debug('PASS Knowledge FAQs created=' + created + ' skipped=' + skipped + ' published=' + published);

// Service Territory + member (idempotent)
String stName = 'TM Interview Territory';
List<ServiceTerritory> existingSt = [
    SELECT Id, Name, IsActive, OperatingHoursId FROM ServiceTerritory WHERE Name = :stName LIMIT 1
];
ServiceTerritory st;
if (existingSt.isEmpty()) {
    st = new ServiceTerritory(Name = stName, IsActive = true, OperatingHoursId = oh.Id);
    insert st;
    System.debug('PASS Created Service Territory: ' + stName);
} else {
    st = existingSt[0];
    Boolean dirty = false;
    if (!st.IsActive) { st.IsActive = true; dirty = true; }
    if (st.OperatingHoursId != oh.Id) { st.OperatingHoursId = oh.Id; dirty = true; }
    if (dirty) {
        update st;
        System.debug('PASS Updated Service Territory: ' + stName);
    } else {
        System.debug('INFO Service Territory already exists: ' + stName);
    }
}

ServiceResource srLink = [
    SELECT Id FROM ServiceResource WHERE RelatedRecordId = :adminId LIMIT 1
];
List<ServiceTerritoryMember> existingStm = [
    SELECT Id, OperatingHoursId
    FROM ServiceTerritoryMember
    WHERE ServiceResourceId = :srLink.Id AND ServiceTerritoryId = :st.Id
    LIMIT 1
];
if (existingStm.isEmpty()) {
    insert new ServiceTerritoryMember(
        ServiceResourceId = srLink.Id,
        ServiceTerritoryId = st.Id,
        TerritoryType = 'P',
        EffectiveStartDate = Datetime.now().addDays(-1),
        OperatingHoursId = oh.Id
    );
    System.debug('PASS Linked Service Resource to ' + stName);
} else if (existingStm[0].OperatingHoursId != oh.Id) {
    existingStm[0].OperatingHoursId = oh.Id;
    update existingStm[0];
    System.debug('PASS Updated STM Operating Hours');
} else {
    System.debug('INFO Service Territory Member already linked');
}

// TM_Talent data category group is deployed via metadata (Applying/Interviews/Offers/Benefits).
// Article ↔ category assignment is org-specific; map FAQs in Knowledge UI if needed.

System.debug('=== TM Scheduler + Knowledge seed complete ===');
