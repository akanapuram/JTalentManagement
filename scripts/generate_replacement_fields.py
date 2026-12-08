#!/usr/bin/env python3
"""Create non-ghost field API names for fields that failed to materialize in the org schema."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "force-app" / "main" / "default" / "objects"


def write(obj, name, xml):
    path = ROOT / obj / "fields" / f"{name}.field-meta.xml"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(xml if xml.endswith("\n") else xml + "\n")


def text(name, label, length=255):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{name}</fullName>
    <label>{label}</label>
    <length>{length}</length>
    <required>false</required>
    <trackHistory>false</trackHistory>
    <type>Text</type>
    <unique>false</unique>
</CustomField>
"""


def checkbox(name, label, default=False):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{name}</fullName>
    <defaultValue>{str(default).lower()}</defaultValue>
    <label>{label}</label>
    <trackHistory>false</trackHistory>
    <type>Checkbox</type>
</CustomField>
"""


def number(name, label, precision=18, scale=2):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{name}</fullName>
    <label>{label}</label>
    <precision>{precision}</precision>
    <required>false</required>
    <scale>{scale}</scale>
    <trackHistory>false</trackHistory>
    <type>Number</type>
    <unique>false</unique>
</CustomField>
"""


def currency(name, label):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{name}</fullName>
    <label>{label}</label>
    <precision>18</precision>
    <required>false</required>
    <scale>2</scale>
    <trackHistory>false</trackHistory>
    <type>Currency</type>
</CustomField>
"""


def datef(name, label):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{name}</fullName>
    <label>{label}</label>
    <required>false</required>
    <trackHistory>false</trackHistory>
    <type>Date</type>
</CustomField>
"""


def datetimef(name, label):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{name}</fullName>
    <label>{label}</label>
    <required>false</required>
    <trackHistory>false</trackHistory>
    <type>DateTime</type>
</CustomField>
"""


def longtext(name, label):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{name}</fullName>
    <label>{label}</label>
    <length>32768</length>
    <trackHistory>false</trackHistory>
    <type>LongTextArea</type>
    <visibleLines>5</visibleLines>
</CustomField>
"""


def url(name, label):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{name}</fullName>
    <label>{label}</label>
    <required>false</required>
    <trackHistory>false</trackHistory>
    <type>Url</type>
</CustomField>
"""


def picklist(name, label, values):
    vals = "\n".join(
        f"""            <value>
                <fullName>{v}</fullName>
                <default>{str(i==0).lower()}</default>
                <label>{v}</label>
            </value>"""
        for i, v in enumerate(values)
    )
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{name}</fullName>
    <label>{label}</label>
    <required>false</required>
    <trackHistory>false</trackHistory>
    <type>Picklist</type>
    <valueSet>
        <restricted>true</restricted>
        <valueSetDefinition>
{vals}
        </valueSetDefinition>
    </valueSet>
</CustomField>
"""


def lookup(name, label, ref, rel_name, rel_label):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{name}</fullName>
    <deleteConstraint>SetNull</deleteConstraint>
    <label>{label}</label>
    <referenceTo>{ref}</referenceTo>
    <relationshipLabel>{rel_label}</relationshipLabel>
    <relationshipName>{rel_name}</relationshipName>
    <required>false</required>
    <trackHistory>false</trackHistory>
    <type>Lookup</type>
</CustomField>
"""


def formula_num(name, label, formula):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{name}</fullName>
    <formula>{formula}</formula>
    <formulaTreatBlanksAs>BlankAsZero</formulaTreatBlanksAs>
    <label>{label}</label>
    <precision>18</precision>
    <required>false</required>
    <scale>2</scale>
    <type>Number</type>
    <unique>false</unique>
</CustomField>
"""


def summary_count(name, label, child, fk):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{name}</fullName>
    <label>{label}</label>
    <summaryForeignKey>{child}.{fk}</summaryForeignKey>
    <summaryOperation>count</summaryOperation>
    <type>Summary</type>
</CustomField>
"""


def summary_sum(name, label, child, fk, field):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">
    <fullName>{name}</fullName>
    <label>{label}</label>
    <summarizedField>{child}.{field}</summarizedField>
    <summaryForeignKey>{child}.{fk}</summaryForeignKey>
    <summaryOperation>sum</summaryOperation>
    <type>Summary</type>
</CustomField>
"""


def main():
    # Account
    write("Account", "TM_Headline__c", text("TM_Headline__c", "TM Headline"))
    write("Account", "TM_LinkedIn__c", url("TM_LinkedIn__c", "TM LinkedIn"))
    write("Account", "TM_Work_Auth__c", text("TM_Work_Auth__c", "TM Work Auth"))
    write("Account", "TM_Job_Title__c", text("TM_Job_Title__c", "TM Job Title"))
    write("Account", "TM_Department__c", text("TM_Department__c", "TM Department"))
    write("Account", "TM_Salary__c", currency("TM_Salary__c", "TM Salary"))
    write("Account", "TM_Start_Date__c", datef("TM_Start_Date__c", "TM Start Date"))
    write("Account", "TM_Emp_Status__c", picklist("TM_Emp_Status__c", "TM Employment Status", ["Applicant", "Active", "Leave", "Terminated"]))
    write("Account", "TM_Lifecycle__c", picklist("TM_Lifecycle__c", "TM Lifecycle", ["Applicant", "Employee"]))

    # Job Application extras
    write("Job_Application__c", "App_Source__c", picklist("App_Source__c", "Application Source", ["Career Site", "Referral", "Agency", "Internal", "Other"]))
    write("Job_Application__c", "App_Resume_Notes__c", longtext("App_Resume_Notes__c", "Resume Notes"))
    write("Job_Application__c", "App_Submitted_Date__c", datef("App_Submitted_Date__c", "Submitted Date"))

    # Interview extras
    write("Interview__c", "Interview_User__c", lookup("Interview_User__c", "Interviewer User", "User", "TMInterviews", "TM Interviews"))
    write("Interview__c", "Interview_Start__c", datetimef("Interview_Start__c", "Interview Start"))
    write("Interview__c", "Interview_Score__c", number("Interview_Score__c", "Interview Score", 5, 2))
    write("Interview__c", "Interview_Weight__c", number("Interview_Weight__c", "Interview Weight", 5, 2))
    write("Interview__c", "Interview_Outcome__c", picklist("Interview_Outcome__c", "Interview Outcome", ["Scheduled", "Completed", "No Show", "Cancelled", "Advanced", "Rejected"]))
    write("Interview__c", "Interview_Feedback__c", longtext("Interview_Feedback__c", "Interview Feedback"))
    write("Interview__c", "SA_Id__c", text("SA_Id__c", "Service Appointment Id", 18))
    write("Interview__c", "Interview_Weighted__c", formula_num("Interview_Weighted__c", "Interview Weighted Score", "BLANKVALUE(Interview_Score__c, 0) * BLANKVALUE(Interview_Weight__c, 1)"))

    # Job Application rollups (new names)
    write("Job_Application__c", "TM_Interview_Count__c", summary_count("TM_Interview_Count__c", "TM Interview Count", "Interview__c", "Job_Application__c"))
    write("Job_Application__c", "TM_Sum_Weighted__c", summary_sum("TM_Sum_Weighted__c", "TM Sum Weighted", "Interview__c", "Job_Application__c", "Interview_Weighted__c"))
    write("Job_Application__c", "TM_Avg_Weighted__c", formula_num("TM_Avg_Weighted__c", "TM Avg Weighted", "IF(TM_Interview_Count__c = 0, 0, TM_Sum_Weighted__c / TM_Interview_Count__c)"))

    # Offer extras
    write("Offer__c", "Offer_Department__c", text("Offer_Department__c", "Offer Department", 100))
    write("Offer__c", "Offer_Expiration__c", datef("Offer_Expiration__c", "Offer Expiration"))
    write("Offer__c", "Offer_Terms__c", longtext("Offer_Terms__c", "Offer Terms"))
    write("Offer__c", "Offer_Decision_Date__c", datef("Offer_Decision_Date__c", "Offer Decision Date"))

    # Employment History extras
    write("Employment_History__c", "EH_Department__c", text("EH_Department__c", "EH Department", 100))
    write("Employment_History__c", "EH_Is_Current__c", checkbox("EH_Is_Current__c", "EH Is Current", True))
    write("Employment_History__c", "EH_Notes__c", longtext("EH_Notes__c", "EH Notes"))

    # Benefit Plan extras
    write("Benefit_Plan__c", "BP_Provider__c", text("BP_Provider__c", "Provider"))
    write("Benefit_Plan__c", "BP_Is_Active__c", checkbox("BP_Is_Active__c", "Active", True))
    write("Benefit_Plan__c", "BP_Description__c", longtext("BP_Description__c", "Description"))

    # Benefit Election extras
    write("Benefit_Election__c", "BE_Employee_Amt__c", currency("BE_Employee_Amt__c", "Employee Contribution"))
    write("Benefit_Election__c", "BE_Employer_Amt__c", currency("BE_Employer_Amt__c", "Employer Contribution"))

    # Performance Review extras
    write("Performance_Review__c", "PR_Manager__c", lookup("PR_Manager__c", "Review Manager", "User", "TMReviews", "TM Performance Reviews"))
    write("Performance_Review__c", "PR_Period_Start__c", datef("PR_Period_Start__c", "Period Start"))
    write("Performance_Review__c", "PR_Period_End__c", datef("PR_Period_End__c", "Period End"))
    write("Performance_Review__c", "PR_Rating__c", number("PR_Rating__c", "Overall Rating", 3, 1))
    write("Performance_Review__c", "PR_Manager_Comments__c", longtext("PR_Manager_Comments__c", "Manager Comments"))
    write("Performance_Review__c", "PR_Employee_Comments__c", longtext("PR_Employee_Comments__c", "Employee Comments"))

    print("Replacement fields generated.")


if __name__ == "__main__":
    main()
