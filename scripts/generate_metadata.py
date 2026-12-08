#!/usr/bin/env python3
"""Generate Talent Management Salesforce metadata from the refined TA plan."""
from __future__ import annotations

import os
from pathlib import Path
from textwrap import dedent

ROOT = Path(__file__).resolve().parents[1] / "force-app" / "main" / "default"


def write(path: Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(dedent(content).lstrip("\n") if content.startswith("\n") else content)
    if not content.endswith("\n"):
        path.write_text(path.read_text() + "\n")


def object_meta(
    label: str,
    plural: str,
    *,
    sharing="Private",
    name_label="Name",
    name_type="Text",
    report=True,
    search=True,
    activities=True,
) -> str:
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomObject xmlns="http://soap.sforce.com/2006/04/metadata">
    <actionOverrides>
        <actionName>Accept</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>CancelEdit</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Clone</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Delete</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Edit</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>List</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>New</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>SaveEdit</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>Tab</actionName>
        <type>Default</type>
    </actionOverrides>
    <actionOverrides>
        <actionName>View</actionName>
        <type>Default</type>
    </actionOverrides>
    <allowInChatterGroups>false</allowInChatterGroups>
    <compactLayoutAssignment>SYSTEM</compactLayoutAssignment>
    <deploymentStatus>Deployed</deploymentStatus>
    <enableActivities>{str(activities).lower()}</enableActivities>
    <enableBulkApi>true</enableBulkApi>
    <enableFeeds>false</enableFeeds>
    <enableHistory>true</enableHistory>
    <enableLicensing>false</enableLicensing>
    <enableReports>{str(report).lower()}</enableReports>
    <enableSearch>{str(search).lower()}</enableSearch>
    <enableSharing>true</enableSharing>
    <enableStreamingApi>true</enableStreamingApi>
    <externalSharingModel>{sharing}</externalSharingModel>
    <label>{label}</label>
    <nameField>
        <label>{name_label}</label>
        <type>{name_type}</type>
        {"<displayFormat>JR-{{0000}}</displayFormat>" if name_type == "AutoNumber" and "Requisition" in label else ""}
        {"<displayFormat>JA-{{0000}}</displayFormat>" if name_type == "AutoNumber" and "Application" in label else ""}
        {"<displayFormat>INT-{{0000}}</displayFormat>" if name_type == "AutoNumber" and "Interview" in label else ""}
        {"<displayFormat>OFR-{{0000}}</displayFormat>" if name_type == "AutoNumber" and "Offer" in label else ""}
        {"<displayFormat>EH-{{0000}}</displayFormat>" if name_type == "AutoNumber" and "Employment" in label else ""}
        {"<displayFormat>BP-{{0000}}</displayFormat>" if name_type == "AutoNumber" and "Benefit Plan" in label else ""}
        {"<displayFormat>BE-{{0000}}</displayFormat>" if name_type == "AutoNumber" and "Benefit Election" in label else ""}
        {"<displayFormat>PR-{{0000}}</displayFormat>" if name_type == "AutoNumber" and "Performance" in label else ""}
    </nameField>
    <pluralLabel>{plural}</pluralLabel>
    <searchLayouts/>
    <sharingModel>{sharing}</sharingModel>
    <visibility>Public</visibility>
</CustomObject>
"""


def clean_object_meta(label, plural, name_format, sharing="Private"):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomObject xmlns="http://soap.sforce.com/2006/04/metadata">
    <deploymentStatus>Deployed</deploymentStatus>
    <enableActivities>true</enableActivities>
    <enableBulkApi>true</enableBulkApi>
    <enableFeeds>false</enableFeeds>
    <enableHistory>true</enableHistory>
    <enableReports>true</enableReports>
    <enableSearch>true</enableSearch>
    <enableSharing>true</enableSharing>
    <enableStreamingApi>true</enableStreamingApi>
    <externalSharingModel>{sharing}</externalSharingModel>
    <label>{label}</label>
    <nameField>
        <displayFormat>{name_format}</displayFormat>
        <label>{label} Number</label>
        <type>AutoNumber</type>
    </nameField>
    <pluralLabel>{plural}</pluralLabel>
    <sharingModel>{sharing}</sharingModel>
    <visibility>Public</visibility>
</CustomObject>
"""


def text_field(full_name, label, length=255, required=False, unique=False, external=False, desc=""):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{full_name}</fullName>
    <description>{desc}</description>
    <externalId>{str(external).lower()}</externalId>
    <label>{label}</label>
    <length>{length}</length>
    <required>{str(required).lower()}</required>
    <trackHistory>true</trackHistory>
    <type>Text</type>
    <unique>{str(unique).lower()}</unique>
</CustomField>
"""


def checkbox_field(full_name, label, default=False, desc=""):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{full_name}</fullName>
    <defaultValue>{str(default).lower()}</defaultValue>
    <description>{desc}</description>
    <label>{label}</label>
    <trackHistory>true</trackHistory>
    <type>Checkbox</type>
</CustomField>
"""


def number_field(full_name, label, precision=18, scale=2, required=False, desc=""):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{full_name}</fullName>
    <description>{desc}</description>
    <externalId>false</externalId>
    <label>{label}</label>
    <precision>{precision}</precision>
    <required>{str(required).lower()}</required>
    <scale>{scale}</scale>
    <trackHistory>true</trackHistory>
    <type>Number</type>
    <unique>false</unique>
</CustomField>
"""


def currency_field(full_name, label, precision=18, scale=2, required=False, desc=""):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{full_name}</fullName>
    <description>{desc}</description>
    <label>{label}</label>
    <precision>{precision}</precision>
    <required>{str(required).lower()}</required>
    <scale>{scale}</scale>
    <trackHistory>true</trackHistory>
    <type>Currency</type>
</CustomField>
"""


def date_field(full_name, label, required=False, desc=""):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{full_name}</fullName>
    <description>{desc}</description>
    <label>{label}</label>
    <required>{str(required).lower()}</required>
    <trackHistory>true</trackHistory>
    <type>Date</type>
</CustomField>
"""


def datetime_field(full_name, label, required=False, desc=""):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{full_name}</fullName>
    <description>{desc}</description>
    <label>{label}</label>
    <required>{str(required).lower()}</required>
    <trackHistory>true</trackHistory>
    <type>DateTime</type>
</CustomField>
"""


def textarea_field(full_name, label, length=32768, desc=""):
    long = length > 255
    if long:
        return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{full_name}</fullName>
    <description>{desc}</description>
    <label>{label}</label>
    <length>{length}</length>
    <trackHistory>false</trackHistory>
    <type>LongTextArea</type>
    <visibleLines>5</visibleLines>
</CustomField>
"""
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{full_name}</fullName>
    <description>{desc}</description>
    <label>{label}</label>
    <required>false</required>
    <trackHistory>true</trackHistory>
    <type>TextArea</type>
</CustomField>
"""


def url_field(full_name, label, required=False, desc=""):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{full_name}</fullName>
    <description>{desc}</description>
    <label>{label}</label>
    <required>{str(required).lower()}</required>
    <trackHistory>true</trackHistory>
    <type>Url</type>
</CustomField>
"""


def picklist_field(full_name, label, values, required=False, desc=""):
    value_xml = "\n".join(
        f"""        <value>
            <fullName>{v}</fullName>
            <default>{str(i == 0).lower()}</default>
            <label>{v}</label>
        </value>"""
        for i, v in enumerate(values)
    )
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{full_name}</fullName>
    <description>{desc}</description>
    <label>{label}</label>
    <required>{str(required).lower()}</required>
    <trackHistory>true</trackHistory>
    <type>Picklist</type>
    <valueSet>
        <restricted>true</restricted>
        <valueSetDefinition>
{value_xml}
        </valueSetDefinition>
    </valueSet>
</CustomField>
"""


def lookup_field(full_name, label, ref, relationship_name, required=False, delete="SetNull", desc=""):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{full_name}</fullName>
    <deleteConstraint>{delete}</deleteConstraint>
    <description>{desc}</description>
    <label>{label}</label>
    <referenceTo>{ref}</referenceTo>
    <relationshipLabel>{label}s</relationshipLabel>
    <relationshipName>{relationship_name}</relationshipName>
    <required>{str(required).lower()}</required>
    <trackHistory>true</trackHistory>
    <type>Lookup</type>
</CustomField>
"""


def md_field(full_name, label, ref, relationship_name, relationship_label, relationship_order=0, desc=""):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{full_name}</fullName>
    <description>{desc}</description>
    <label>{label}</label>
    <referenceTo>{ref}</referenceTo>
    <relationshipLabel>{relationship_label}</relationshipLabel>
    <relationshipName>{relationship_name}</relationshipName>
    <relationshipOrder>{relationship_order}</relationshipOrder>
    <reparentableMasterDetail>false</reparentableMasterDetail>
    <trackHistory>true</trackHistory>
    <type>MasterDetail</type>
    <writeRequiresMasterRead>false</writeRequiresMasterRead>
</CustomField>
"""


def formula_number(full_name, label, formula, precision=18, scale=2, desc=""):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{full_name}</fullName>
    <description>{desc}</description>
    <formula>{formula}</formula>
    <formulaTreatBlanksAs>BlankAsZero</formulaTreatBlanksAs>
    <label>{label}</label>
    <precision>{precision}</precision>
    <required>false</required>
    <scale>{scale}</scale>
    <type>Number</type>
    <unique>false</unique>
</CustomField>
"""


def summary_field(full_name, label, summarized, summary_op, summary_field=None, desc=""):
    sf = f"\n    <summarizedField>{summarized}.{summary_field}</summarizedField>" if summary_field else ""
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{full_name}</fullName>
    <description>{desc}</description>
    <label>{label}</label>{sf}
    <summaryForeignKey>{summarized}.Job_Application__c</summaryForeignKey>
    <summaryOperation>{summary_op}</summaryOperation>
    <type>Summary</type>
</CustomField>
"""


def tab(object_name, label):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomTab xmlns="http://soap.sforce.com/2006/04/metadata">
    <customObject>true</customObject>
    <motif>Custom53: Hands</motif>
</CustomTab>
"""


def record_type(dev_name, label, active=True):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<RecordType xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{dev_name}</fullName>
    <active>{str(active).lower()}</active>
    <label>{label}</label>
</RecordType>
"""


def main():
    objs = ROOT / "objects"

    # ---------- Account custom fields (Person Account safe + HR summary) ----------
    acct = objs / "Account" / "fields"
    write(acct / "Headline__c.field-meta.xml", text_field("Headline__c", "Headline", 255, desc="Applicant-safe professional headline"))
    write(acct / "LinkedIn_URL__c.field-meta.xml", url_field("LinkedIn_URL__c", "LinkedIn URL", desc="Applicant-safe LinkedIn profile"))
    write(acct / "Work_Auth_Summary__c.field-meta.xml", text_field("Work_Auth_Summary__c", "Work Auth Summary", 255, desc="Applicant-safe work authorization summary"))
    write(acct / "Current_Job_Title__c.field-meta.xml", text_field("Current_Job_Title__c", "Current Job Title", 255, desc="HR-only summary pushed from Employment History"))
    write(acct / "Current_Department__c.field-meta.xml", text_field("Current_Department__c", "Current Department", 255, desc="HR-only summary"))
    write(acct / "Current_Salary__c.field-meta.xml", currency_field("Current_Salary__c", "Current Salary", desc="HR-only summary; Employment History is SOT"))
    write(acct / "Employee_Start_Date__c.field-meta.xml", date_field("Employee_Start_Date__c", "Employee Start Date", desc="HR-only; set on offer acceptance"))
    write(acct / "Employment_Status__c.field-meta.xml", picklist_field(
        "Employment_Status__c", "Employment Status",
        ["Applicant", "Active", "Leave", "Terminated"],
        desc="Lifecycle status; community must not edit Employee values",
    ))

    # Account record types
    write(objs / "Account" / "recordTypes" / "Applicant.recordType-meta.xml", record_type("Applicant", "Applicant"))
    write(objs / "Account" / "recordTypes" / "Employee.recordType-meta.xml", record_type("Employee", "Employee"))

    # ---------- Job_Requisition__c ----------
    jr = "Job_Requisition__c"
    write(objs / jr / f"{jr}.object-meta.xml", clean_object_meta("Job Requisition", "Job Requisitions", "JR-{0000}"))
    jrf = objs / jr / "fields"
    write(jrf / "Publishing_Status__c.field-meta.xml", picklist_field(
        "Publishing_Status__c", "Publishing Status",
        ["Draft", "In Review", "Published", "Closed"], required=True,
        desc="Controlled publish lifecycle for Experience Cloud visibility",
    ))
    write(jrf / "Published__c.field-meta.xml", checkbox_field("Published__c", "Published", False, "True when Publishing Status = Published"))
    write(jrf / "Department__c.field-meta.xml", text_field("Department__c", "Department", 100))
    write(jrf / "Location__c.field-meta.xml", text_field("Location__c", "Location", 255))
    write(jrf / "Employment_Type__c.field-meta.xml", picklist_field(
        "Employment_Type__c", "Employment Type",
        ["Full-time", "Part-time", "Contract", "Internship"],
    ))
    write(jrf / "Description__c.field-meta.xml", textarea_field("Description__c", "Description"))
    write(jrf / "Budget__c.field-meta.xml", currency_field("Budget__c", "Budget", desc="Confidential — HR only"))
    write(jrf / "Hiring_Manager__c.field-meta.xml", lookup_field(
        "Hiring_Manager__c", "Hiring Manager", "User", "HiringManagerRequisitions",
        desc="Confidential hiring manager",
    ))
    write(jrf / "Is_Confidential__c.field-meta.xml", checkbox_field("Is_Confidential__c", "Confidential", False))
    write(jrf / "Close_Date__c.field-meta.xml", date_field("Close_Date__c", "Close Date"))
    write(ROOT / "tabs" / f"{jr}.tab-meta.xml", tab(jr, "Job Requisitions"))

    # ---------- Job_Application__c ----------
    ja = "Job_Application__c"
    write(objs / ja / f"{ja}.object-meta.xml", clean_object_meta("Job Application", "Job Applications", "JA-{0000}"))
    jaf = objs / ja / "fields"
    write(jaf / "Applicant__c.field-meta.xml", lookup_field(
        "Applicant__c", "Applicant", "Account", "JobApplications", required=True,
        delete="Restrict", desc="Person Account applicant",
    ))
    write(jaf / "Job_Requisition__c.field-meta.xml", lookup_field(
        "Job_Requisition__c", "Job Requisition", "Job_Requisition__c", "JobApplications",
        required=True, delete="Restrict",
    ))
    write(jaf / "Status__c.field-meta.xml", picklist_field(
        "Status__c", "Status",
        ["Submitted", "Screening", "Interview", "Offer", "Hired", "Rejected", "Withdrawn"],
        required=True,
    ))
    write(jaf / "Source__c.field-meta.xml", picklist_field(
        "Source__c", "Source",
        ["Career Site", "Referral", "Agency", "Internal", "Other"],
    ))
    write(jaf / "Resume_Notes__c.field-meta.xml", textarea_field("Resume_Notes__c", "Resume Notes", 5000))
    write(jaf / "Submitted_Date__c.field-meta.xml", date_field("Submitted_Date__c", "Submitted Date"))
    # Roll-ups added after Interview object exists - placeholder files created later
    write(ROOT / "tabs" / f"{ja}.tab-meta.xml", tab(ja, "Job Applications"))

    # ---------- Interview__c (MD to Application) ----------
    iv = "Interview__c"
    write(objs / iv / f"{iv}.object-meta.xml", clean_object_meta("Interview", "Interviews", "INT-{0000}", sharing="ControlledByParent"))
    ivf = objs / iv / "fields"
    write(ivf / "Job_Application__c.field-meta.xml", md_field(
        "Job_Application__c", "Job Application", "Job_Application__c", "Interviews", "Interviews",
        desc="Master-Detail required for roll-up summaries",
    ))
    write(ivf / "Interviewer__c.field-meta.xml", lookup_field(
        "Interviewer__c", "Interviewer", "User", "InterviewsConducted",
    ))
    write(ivf / "Scheduled_Start__c.field-meta.xml", datetime_field("Scheduled_Start__c", "Scheduled Start"))
    write(ivf / "Score__c.field-meta.xml", number_field("Score__c", "Score", 5, 2))
    write(ivf / "Weight__c.field-meta.xml", number_field("Weight__c", "Weight", 5, 2, desc="Default 1.0"))
    write(ivf / "Weighted_Score__c.field-meta.xml", formula_number(
        "Weighted_Score__c", "Weighted Score",
        "BLANKVALUE(Score__c, 0) * BLANKVALUE(Weight__c, 1)",
        precision=8, scale=2,
    ))
    write(ivf / "Outcome__c.field-meta.xml", picklist_field(
        "Outcome__c", "Outcome",
        ["Scheduled", "Completed", "No Show", "Cancelled", "Advanced", "Rejected"],
    ))
    write(ivf / "Feedback__c.field-meta.xml", textarea_field("Feedback__c", "Feedback"))
    write(ivf / "Service_Appointment_Id__c.field-meta.xml", text_field(
        "Service_Appointment_Id__c", "Service Appointment Id", 18,
        desc="Optional Scheduler ServiceAppointment Id for traceability",
    ))
    write(ROOT / "tabs" / f"{iv}.tab-meta.xml", tab(iv, "Interviews"))

    # Roll-ups on Job Application (after Interview MD exists)
    write(jaf / "Interview_Count__c.field-meta.xml", f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>Interview_Count__c</fullName>
    <description>Count of related interviews</description>
    <label>Interview Count</label>
    <summaryForeignKey>Interview__c.Job_Application__c</summaryForeignKey>
    <summaryOperation>count</summaryOperation>
    <type>Summary</type>
</CustomField>
""")
    write(jaf / "Sum_Weighted_Scores__c.field-meta.xml", f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>Sum_Weighted_Scores__c</fullName>
    <description>Sum of interview weighted scores</description>
    <label>Sum of Weighted Scores</label>
    <summarizedField>Interview__c.Weighted_Score__c</summarizedField>
    <summaryForeignKey>Interview__c.Job_Application__c</summaryForeignKey>
    <summaryOperation>sum</summaryOperation>
    <type>Summary</type>
</CustomField>
""")
    write(jaf / "Average_Weighted_Score__c.field-meta.xml", formula_number(
        "Average_Weighted_Score__c", "Average Weighted Score",
        "IF(Interview_Count__c = 0, 0, Sum_Weighted_Scores__c / Interview_Count__c)",
        precision=8, scale=2,
        desc="Declarative average without Apex",
    ))

    # ---------- Offer__c ----------
    ofr = "Offer__c"
    write(objs / ofr / f"{ofr}.object-meta.xml", clean_object_meta("Offer", "Offers", "OFR-{0000}", sharing="ControlledByParent"))
    off = objs / ofr / "fields"
    write(off / "Job_Application__c.field-meta.xml", md_field(
        "Job_Application__c", "Job Application", "Job_Application__c", "Offers", "Offers",
    ))
    write(off / "Proposed_Title__c.field-meta.xml", text_field("Proposed_Title__c", "Proposed Title", 255, required=True))
    write(off / "Proposed_Compensation__c.field-meta.xml", currency_field("Proposed_Compensation__c", "Proposed Compensation", required=True))
    write(off / "Proposed_Department__c.field-meta.xml", text_field("Proposed_Department__c", "Proposed Department", 100))
    write(off / "Start_Date__c.field-meta.xml", date_field("Start_Date__c", "Start Date", required=True))
    write(off / "Expiration_Date__c.field-meta.xml", date_field("Expiration_Date__c", "Expiration Date"))
    write(off / "Status__c.field-meta.xml", picklist_field(
        "Status__c", "Status",
        ["Pending Approval", "Extended", "Accepted", "Declined", "Expired"],
        required=True,
    ))
    write(off / "Terms__c.field-meta.xml", textarea_field("Terms__c", "Terms"))
    write(off / "Decision_Date__c.field-meta.xml", date_field("Decision_Date__c", "Decision Date"))
    write(ROOT / "tabs" / f"{ofr}.tab-meta.xml", tab(ofr, "Offers"))

    # ---------- Employment_History__c ----------
    eh = "Employment_History__c"
    write(objs / eh / f"{eh}.object-meta.xml", clean_object_meta("Employment History", "Employment Histories", "EH-{0000}", sharing="ControlledByParent"))
    ehf = objs / eh / "fields"
    write(ehf / "Employee__c.field-meta.xml", md_field(
        "Employee__c", "Employee", "Account", "EmploymentHistories", "Employment Histories",
        desc="Person Account employee",
    ))
    write(ehf / "Effective_Date__c.field-meta.xml", date_field("Effective_Date__c", "Effective Date", required=True))
    write(ehf / "Job_Title__c.field-meta.xml", text_field("Job_Title__c", "Job Title", 255, required=True))
    write(ehf / "Department__c.field-meta.xml", text_field("Department__c", "Department", 100))
    write(ehf / "Salary__c.field-meta.xml", currency_field("Salary__c", "Salary", required=True))
    write(ehf / "Change_Reason__c.field-meta.xml", picklist_field(
        "Change_Reason__c", "Change Reason",
        ["Hire", "Raise", "Promotion", "Lateral", "Demotion", "Termination"],
        required=True,
    ))
    write(ehf / "Is_Current__c.field-meta.xml", checkbox_field("Is_Current__c", "Is Current", True))
    write(ehf / "Notes__c.field-meta.xml", textarea_field("Notes__c", "Notes", 5000))
    write(ROOT / "tabs" / f"{eh}.tab-meta.xml", tab(eh, "Employment Histories"))

    # ---------- Benefit_Plan__c ----------
    bp = "Benefit_Plan__c"
    write(objs / bp / f"{bp}.object-meta.xml", clean_object_meta("Benefit Plan", "Benefit Plans", "BP-{0000}", sharing="Private"))
    bpf = objs / bp / "fields"
    write(bpf / "Plan_Year__c.field-meta.xml", number_field("Plan_Year__c", "Plan Year", 4, 0, required=True))
    write(bpf / "Plan_Type__c.field-meta.xml", picklist_field(
        "Plan_Type__c", "Plan Type",
        ["Medical", "Dental", "Vision", "Retirement", "Life", "Other"],
        required=True,
    ))
    write(bpf / "Provider__c.field-meta.xml", text_field("Provider__c", "Provider", 255))
    write(bpf / "Is_Active__c.field-meta.xml", checkbox_field("Is_Active__c", "Active", True))
    write(bpf / "Description__c.field-meta.xml", textarea_field("Description__c", "Description"))
    write(ROOT / "tabs" / f"{bp}.tab-meta.xml", tab(bp, "Benefit Plans"))

    # ---------- Benefit_Election__c ----------
    be = "Benefit_Election__c"
    write(objs / be / f"{be}.object-meta.xml", clean_object_meta("Benefit Election", "Benefit Elections", "BE-{0000}"))
    bef = objs / be / "fields"
    write(bef / "Employee__c.field-meta.xml", lookup_field(
        "Employee__c", "Employee", "Account", "BenefitElections", required=True, delete="Restrict",
    ))
    write(bef / "Benefit_Plan__c.field-meta.xml", lookup_field(
        "Benefit_Plan__c", "Benefit Plan", "Benefit_Plan__c", "BenefitElections",
        required=True, delete="Restrict",
    ))
    write(bef / "Plan_Year__c.field-meta.xml", number_field("Plan_Year__c", "Plan Year", 4, 0, required=True))
    write(bef / "Coverage_Level__c.field-meta.xml", picklist_field(
        "Coverage_Level__c", "Coverage Level",
        ["Employee", "Employee+Spouse", "Employee+Children", "Family"],
        required=True,
    ))
    write(bef / "Employee_Contribution__c.field-meta.xml", currency_field("Employee_Contribution__c", "Employee Contribution"))
    write(bef / "Employer_Contribution__c.field-meta.xml", currency_field("Employer_Contribution__c", "Employer Contribution"))
    write(bef / "Election_Status__c.field-meta.xml", picklist_field(
        "Election_Status__c", "Election Status",
        ["Draft", "Submitted", "Approved", "Waived", "Terminated"],
        required=True,
    ))
    write(ROOT / "tabs" / f"{be}.tab-meta.xml", tab(be, "Benefit Elections"))

    # ---------- Performance_Review__c ----------
    pr = "Performance_Review__c"
    write(objs / pr / f"{pr}.object-meta.xml", clean_object_meta("Performance Review", "Performance Reviews", "PR-{0000}"))
    prf = objs / pr / "fields"
    write(prf / "Employee__c.field-meta.xml", lookup_field(
        "Employee__c", "Employee", "Account", "PerformanceReviews", required=True, delete="Restrict",
    ))
    write(prf / "Manager__c.field-meta.xml", lookup_field(
        "Manager__c", "Manager", "User", "ManagedPerformanceReviews", required=True,
    ))
    write(prf / "Review_Period__c.field-meta.xml", text_field("Review_Period__c", "Review Period", 100, required=True))
    write(prf / "Period_Start__c.field-meta.xml", date_field("Period_Start__c", "Period Start"))
    write(prf / "Period_End__c.field-meta.xml", date_field("Period_End__c", "Period End"))
    write(prf / "Overall_Rating__c.field-meta.xml", number_field("Overall_Rating__c", "Overall Rating", 3, 1))
    write(prf / "Status__c.field-meta.xml", picklist_field(
        "Status__c", "Status",
        ["Not Started", "In Progress", "Submitted", "Completed", "Cancelled"],
        required=True,
    ))
    write(prf / "Manager_Comments__c.field-meta.xml", textarea_field("Manager_Comments__c", "Manager Comments"))
    write(prf / "Employee_Comments__c.field-meta.xml", textarea_field("Employee_Comments__c", "Employee Comments"))
    write(ROOT / "tabs" / f"{pr}.tab-meta.xml", tab(pr, "Performance Reviews"))

    print("Objects, fields, record types, and tabs generated.")


if __name__ == "__main__":
    main()
