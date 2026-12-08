#!/usr/bin/env python3
"""Generate permission sets, app, layouts, queues, and sharing-related metadata."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "force-app" / "main" / "default"

OBJECTS = [
    "Job_Requisition__c",
    "Job_Application__c",
    "Interview__c",
    "Offer__c",
    "Employment_History__c",
    "Benefit_Plan__c",
    "Benefit_Election__c",
    "Performance_Review__c",
]

ACCOUNT_FIELDS = [
    "Headline__c",
    "LinkedIn_URL__c",
    "Work_Auth_Summary__c",
    "Current_Job_Title__c",
    "Current_Department__c",
    "Current_Salary__c",
    "Employee_Start_Date__c",
    "Employment_Status__c",
]


def write(path: Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content if content.endswith("\n") else content + "\n")


def object_perms(api, crud):
    c, r, u, d, v_all, m_all = crud
    return f"""    <objectPermissions>
        <allowCreate>{str(c).lower()}</allowCreate>
        <allowDelete>{str(d).lower()}</allowDelete>
        <allowEdit>{str(u).lower()}</allowEdit>
        <allowRead>{str(r).lower()}</allowRead>
        <modifyAllRecords>{str(m_all).lower()}</modifyAllRecords>
        <object>{api}</object>
        <viewAllFields>false</viewAllFields>
        <viewAllRecords>{str(v_all).lower()}</viewAllRecords>
    </objectPermissions>"""


def field_perm(obj, field, readable=True, editable=True):
    return f"""    <fieldPermissions>
        <editable>{str(editable).lower()}</editable>
        <field>{obj}.{field}</field>
        <readable>{str(readable).lower()}</readable>
    </fieldPermissions>"""


def tab_setting(tab, visibility="Visible"):
    return f"""    <tabSettings>
        <tab>{tab}</tab>
        <visibility>{visibility}</visibility>
    </tabSettings>"""


def all_custom_fields(obj_dir: Path):
    fields = []
    fdir = ROOT / "objects" / obj_dir.name / "fields"
    if not fdir.exists():
        return fields
    for f in sorted(fdir.glob("*.field-meta.xml")):
        name = f.name.replace(".field-meta.xml", "")
        # required / master-detail fields cannot be in fieldPermissions
        text = f.read_text()
        if "<type>MasterDetail</type>" in text:
            continue
        if "<required>true</required>" in text and "<type>Lookup</type>" not in text:
            # required non-lookup often still need perms if not master detail; required customs usually need perms except MD
            pass
        # Skip formula and summary - they are readable only
        if "<type>Summary</type>" in text or "<formula>" in text:
            fields.append((name, True, False))
        else:
            fields.append((name, True, True))
    return fields


def build_permset(name, label, desc, object_crud: dict, include_account_hr=True, include_account_applicant=True, user_perms=None):
    parts = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<PermissionSet xmlns="http://soap.sforce.com/2006/04/metadata">',
        f"    <description>{desc}</description>",
        f"    <hasActivationRequired>false</hasActivationRequired>",
        f"    <label>{label}</label>",
    ]
    # Account field perms
    applicant_fields = ["Headline__c", "LinkedIn_URL__c", "Work_Auth_Summary__c", "Employment_Status__c", "Talent_Lifecycle__c"]
    hr_fields = ["Current_Job_Title__c", "Current_Department__c", "Current_Salary__c", "Employee_Start_Date__c", "Employment_Status__c"]
    if include_account_applicant:
        for f in applicant_fields:
            parts.append(field_perm("Account", f, True, True))
    if include_account_hr:
        for f in hr_fields:
            # avoid dup Employment_Status
            if include_account_applicant and f in applicant_fields:
                continue
            parts.append(field_perm("Account", f, True, True))
    elif include_account_applicant:
        pass

    for obj, crud in object_crud.items():
        obj_path = ROOT / "objects" / obj
        for fname, readable, editable in all_custom_fields(obj_path):
            # Interviewer: no offer comp edit beyond need - handled by object crud
            if name == "TM_Interviewer" and obj == "Offer__c" and fname in (
                "Proposed_Compensation__c",
                "Terms__c",
            ):
                parts.append(field_perm(obj, fname, readable=False, editable=False))
                continue
            if name == "TM_Applicant_Community" and obj == "Job_Requisition__c" and fname in (
                "Budget__c",
                "Hiring_Manager__c",
                "Is_Confidential__c",
            ):
                parts.append(field_perm(obj, fname, readable=False, editable=False))
                continue
            parts.append(field_perm(obj, fname, readable, editable and crud[2]))
        parts.append(object_perms(obj, crud))
        parts.append(tab_setting(obj))

    # Account / Contact basics for community
    parts.append("""    <objectPermissions>
        <allowCreate>false</allowCreate>
        <allowDelete>false</allowDelete>
        <allowEdit>true</allowEdit>
        <allowRead>true</allowRead>
        <modifyAllRecords>false</modifyAllRecords>
        <object>Account</object>
        <viewAllFields>false</viewAllFields>
        <viewAllRecords>false</viewAllRecords>
    </objectPermissions>""")
    parts.append("""    <objectPermissions>
        <allowCreate>false</allowCreate>
        <allowDelete>false</allowDelete>
        <allowEdit>true</allowEdit>
        <allowRead>true</allowRead>
        <modifyAllRecords>false</modifyAllRecords>
        <object>Contact</object>
        <viewAllFields>false</viewAllFields>
        <viewAllRecords>false</viewAllRecords>
    </objectPermissions>""")

    if user_perms:
        for up in user_perms:
            parts.append(f"""    <userPermissions>
        <enabled>true</enabled>
        <name>{up}</name>
    </userPermissions>""")

    parts.append("</PermissionSet>")
    write(ROOT / "permissionsets" / f"{name}.permissionset-meta.xml", "\n".join(parts))


def layout_basic(obj, fields, related=None):
    layout_items = "\n".join(
        f"""                <layoutItems>
                    <behavior>Edit</behavior>
                    <field>{f}</field>
                </layoutItems>"""
        for f in fields
    )
    related_xml = ""
    if related:
        for rel in related:
            related_xml += f"""
    <relatedLists>
        <fields>NAME</fields>
        <relatedList>{rel}</relatedList>
    </relatedLists>"""
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<Layout xmlns="http://soap.sforce.com/2006/04/metadata">
    <layoutSections>
        <customLabel>false</customLabel>
        <detailHeading>false</detailHeading>
        <editHeading>true</editHeading>
        <label>Information</label>
        <layoutColumns>
{layout_items}
        </layoutColumns>
        <layoutColumns>
                <layoutItems>
                    <behavior>Edit</behavior>
                    <field>OwnerId</field>
                </layoutItems>
        </layoutColumns>
        <style>TwoColumnsTopToBottom</style>
    </layoutSections>
    <layoutSections>
        <customLabel>false</customLabel>
        <detailHeading>true</detailHeading>
        <editHeading>true</editHeading>
        <label>System Information</label>
        <layoutColumns>
                <layoutItems>
                    <behavior>Readonly</behavior>
                    <field>CreatedById</field>
                </layoutItems>
        </layoutColumns>
        <layoutColumns>
                <layoutItems>
                    <behavior>Readonly</behavior>
                    <field>LastModifiedById</field>
                </layoutItems>
        </layoutColumns>
        <style>TwoColumnsTopToBottom</style>
    </layoutSections>
    <showEmailCheckbox>false</showEmailCheckbox>
    <showHighlightsPanel>false</showHighlightsPanel>
    <showInteractionLogPanel>false</showInteractionLogPanel>
    <showRunAssignmentRulesCheckbox>false</showRunAssignmentRulesCheckbox>
    <showSubmitAndAttachButton>false</showSubmitAndAttachButton>{related_xml}
</Layout>
"""


def main():
    # HR Recruiter - full access
    hr_crud = {o: (True, True, True, True, True, True) for o in OBJECTS}
    build_permset(
        "TM_HR_Recruiter",
        "TM HR Recruiter",
        "Full recruiting and HR object access for Service Console users",
        hr_crud,
        include_account_hr=True,
        include_account_applicant=True,
        user_perms=["ApiEnabled", "EditTask", "RunFlow"],
    )

    # Interviewer
    int_crud = {
        "Job_Requisition__c": (False, True, False, False, False, False),
        "Job_Application__c": (False, True, False, False, False, False),
        "Interview__c": (True, True, True, False, False, False),
        "Offer__c": (False, True, False, False, False, False),
        "Employment_History__c": (False, False, False, False, False, False),
        "Benefit_Plan__c": (False, False, False, False, False, False),
        "Benefit_Election__c": (False, False, False, False, False, False),
        "Performance_Review__c": (False, False, False, False, False, False),
    }
    # Remove zero-access objects from interviewer permset
    int_crud = {k: v for k, v in int_crud.items() if v[1]}
    build_permset(
        "TM_Interviewer",
        "TM Interviewer",
        "Interview scoring and limited application read; no HR children",
        int_crud,
        include_account_hr=False,
        include_account_applicant=True,
        user_perms=["ApiEnabled", "RunFlow"],
    )

    # Applicant community
    app_crud = {
        "Job_Requisition__c": (False, True, False, False, False, False),
        "Job_Application__c": (True, True, True, False, False, False),
        "Offer__c": (False, True, False, False, False, False),
        "Interview__c": (False, True, False, False, False, False),
    }
    build_permset(
        "TM_Applicant_Community",
        "TM Applicant Community",
        "Portal applicants: published jobs, own applications/offers; zero HR object access",
        app_crud,
        include_account_hr=False,
        include_account_applicant=True,
        user_perms=["RunFlow"],
    )

    # Custom Application
    write(
        ROOT / "applications" / "Talent_Management.app-meta.xml",
        """<?xml version="1.0" encoding="UTF-8"?>
<CustomApplication xmlns="http://soap.sforce.com/2006/04/metadata">
    <brand>
        <headerColor>#0070D2</headerColor>
        <shouldOverrideOrgTheme>false</shouldOverrideOrgTheme>
    </brand>
    <description>Talent Management console for recruiters and HR</description>
    <formFactors>Large</formFactors>
    <isNavAutoTempTabsDisabled>false</isNavAutoTempTabsDisabled>
    <isNavPersonalizationDisabled>false</isNavPersonalizationDisabled>
    <isNavTabPersistenceDisabled>false</isNavTabPersistenceDisabled>
    <label>Talent Management</label>
    <navType>Console</navType>
    <tabs>standard-Account</tabs>
    <tabs>Job_Requisition__c</tabs>
    <tabs>Job_Application__c</tabs>
    <tabs>Interview__c</tabs>
    <tabs>Offer__c</tabs>
    <tabs>Employment_History__c</tabs>
    <tabs>Benefit_Plan__c</tabs>
    <tabs>Benefit_Election__c</tabs>
    <tabs>Performance_Review__c</tabs>
    <tabs>standard-File</tabs>
    <tabs>standard-report</tabs>
    <tabs>standard-Dashboard</tabs>
    <uiType>Lightning</uiType>
    <utilityBar>Talent_Management_UtilityBar</utilityBar>
    <workspaceConfig>
        <mappings>
            <tab>standard-Account</tab>
        </mappings>
        <mappings>
            <tab>Job_Requisition__c</tab>
        </mappings>
        <mappings>
            <tab>Job_Application__c</tab>
        </mappings>
        <mappings>
            <tab>Interview__c</tab>
        </mappings>
        <mappings>
            <tab>Offer__c</tab>
        </mappings>
        <mappings>
            <tab>Employment_History__c</tab>
        </mappings>
        <mappings>
            <tab>Benefit_Plan__c</tab>
        </mappings>
        <mappings>
            <tab>Benefit_Election__c</tab>
        </mappings>
        <mappings>
            <tab>Performance_Review__c</tab>
        </mappings>
    </workspaceConfig>
</CustomApplication>
""",
    )

    # Utility bar flexipage
    write(
        ROOT / "flexipages" / "Talent_Management_UtilityBar.flexipage-meta.xml",
        """<?xml version="1.0" encoding="UTF-8"?>
<FlexiPage xmlns="http://soap.sforce.com/2006/04/metadata">
    <flexiPageRegions>
        <itemInstances>
            <componentInstance>
                <componentName>console:history</componentName>
                <identifier>console_history</identifier>
            </componentInstance>
        </itemInstances>
        <name>utilityItems</name>
        <type>Region</type>
    </flexiPageRegions>
    <masterLabel>Talent Management UtilityBar</masterLabel>
    <template>
        <name>one:utilityBarTemplateDesktop</name>
    </template>
    <type>UtilityBar</type>
</FlexiPage>
""",
    )

    # Layouts
    write(
        ROOT / "layouts" / "Job_Requisition__c-Job Requisition Layout.layout-meta.xml",
        layout_basic(
            "Job_Requisition__c",
            [
                "Name",
                "Publishing_Status__c",
                "Published__c",
                "Department__c",
                "Location__c",
                "Employment_Type__c",
                "Description__c",
                "Budget__c",
                "Hiring_Manager__c",
                "Is_Confidential__c",
                "Close_Date__c",
            ],
            related=["JobApplications__r"],
        ),
    )
    write(
        ROOT / "layouts" / "Job_Application__c-Job Application Layout.layout-meta.xml",
        layout_basic(
            "Job_Application__c",
            [
                "Name",
                "Applicant__c",
                "Job_Requisition__c",
                "Status__c",
                "Source__c",
                "Submitted_Date__c",
                "Resume_Notes__c",
                "Interview_Count__c",
                "Sum_Weighted_Scores__c",
                "Average_Weighted_Score__c",
            ],
            related=["Interviews__r", "Offers__r"],
        ),
    )
    write(
        ROOT / "layouts" / "Interview__c-Interview Layout.layout-meta.xml",
        layout_basic(
            "Interview__c",
            [
                "Name",
                "Job_Application__c",
                "Interviewer__c",
                "Scheduled_Start__c",
                "Score__c",
                "Weight__c",
                "Weighted_Score__c",
                "Outcome__c",
                "Feedback__c",
                "Service_Appointment_Id__c",
            ],
        ),
    )
    write(
        ROOT / "layouts" / "Offer__c-Offer Layout.layout-meta.xml",
        layout_basic(
            "Offer__c",
            [
                "Name",
                "Job_Application__c",
                "Proposed_Title__c",
                "Proposed_Compensation__c",
                "Proposed_Department__c",
                "Start_Date__c",
                "Expiration_Date__c",
                "Status__c",
                "Terms__c",
                "Decision_Date__c",
            ],
        ),
    )
    write(
        ROOT / "layouts" / "Employment_History__c-Employment History Layout.layout-meta.xml",
        layout_basic(
            "Employment_History__c",
            [
                "Name",
                "Employee__c",
                "Effective_Date__c",
                "Job_Title__c",
                "Department__c",
                "Salary__c",
                "Change_Reason__c",
                "Is_Current__c",
                "Notes__c",
            ],
        ),
    )
    write(
        ROOT / "layouts" / "Benefit_Plan__c-Benefit Plan Layout.layout-meta.xml",
        layout_basic(
            "Benefit_Plan__c",
            ["Name", "Plan_Year__c", "Plan_Type__c", "Provider__c", "Is_Active__c", "Description__c"],
        ),
    )
    write(
        ROOT / "layouts" / "Benefit_Election__c-Benefit Election Layout.layout-meta.xml",
        layout_basic(
            "Benefit_Election__c",
            [
                "Name",
                "Employee__c",
                "Benefit_Plan__c",
                "Plan_Year__c",
                "Coverage_Level__c",
                "Employee_Contribution__c",
                "Employer_Contribution__c",
                "Election_Status__c",
            ],
        ),
    )
    write(
        ROOT / "layouts" / "Performance_Review__c-Performance Review Layout.layout-meta.xml",
        layout_basic(
            "Performance_Review__c",
            [
                "Name",
                "Employee__c",
                "Manager__c",
                "Review_Period__c",
                "Period_Start__c",
                "Period_End__c",
                "Overall_Rating__c",
                "Status__c",
                "Manager_Comments__c",
                "Employee_Comments__c",
            ],
        ),
    )

    # Queue for applications
    write(
        ROOT / "queues" / "TM_New_Applications.queue-meta.xml",
        """<?xml version="1.0" encoding="UTF-8"?>
<Queue xmlns="http://soap.sforce.com/2006/04/metadata">
    <doesSendEmailToMembers>false</doesSendEmailToMembers>
    <name>TM New Applications</name>
    <queueSobject>
        <sobjectType>Job_Application__c</sobjectType>
    </queueSobject>
</Queue>
""",
    )

    # Sharing rules for Job Requisition - criteria based to roles (internal). Guest rules configured in docs/manual.
    write(
        ROOT / "sharingRules" / "Job_Requisition__c.sharingRules-meta.xml",
        """<?xml version="1.0" encoding="UTF-8"?>
<SharingRules xmlns="http://soap.sforce.com/2006/04/metadata">
    <sharingCriteriaRules>
        <fullName>TM_Published_Requisitions_Read</fullName>
        <accessLevel>Read</accessLevel>
        <description>Share published requisitions read-only to all internal roles</description>
        <label>TM Published Requisitions Read</label>
        <sharedTo>
            <allInternalUsers></allInternalUsers>
        </sharedTo>
        <criteriaItems>
            <field>Published__c</field>
            <operation>equals</operation>
            <value>True</value>
        </criteriaItems>
        <includeRecordsOwnedByAll>true</includeRecordsOwnedByAll>
    </sharingCriteriaRules>
</SharingRules>
""",
    )

    print("Permission sets, app, layouts, queue, sharing rules generated.")


if __name__ == "__main__":
    main()
