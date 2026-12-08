import { LightningElement, api } from 'lwc';
import submitApplication from '@salesforce/apex/TM_CareersService.submitApplication';

const MAX_RESUME_BYTES = 2 * 1024 * 1024;

export default class TmApplyWizard extends LightningElement {
    @api jobId;
    step = 1;
    source = 'TM Careers';
    coverLetter = '';
    usCitizen;
    resumeFileName;
    resumeBase64;
    isSaving = false;
    errorMessage;
    successId;

    get step1Class() { return this.step === 1 ? 'tm-step tm-step--active' : 'tm-step'; }
    get step2Class() { return this.step === 2 ? 'tm-step tm-step--active' : 'tm-step'; }
    get step3Class() { return this.step === 3 ? 'tm-step tm-step--active' : 'tm-step'; }
    get step4Class() { return this.step === 4 ? 'tm-step tm-step--active' : 'tm-step'; }
    get isStep1() { return this.step === 1 && !this.successId; }
    get isStep2() { return this.step === 2 && !this.successId; }
    get isStep3() { return this.step === 3 && !this.successId; }
    get isStep4() { return this.step === 4 && !this.successId; }
    get isSuccess() { return !!this.successId; }
    get isCitizenYes() { return this.usCitizen === 'Yes'; }
    get isCitizenNo() { return this.usCitizen === 'No'; }

    handleCoverLetter(e) { this.coverLetter = e.target.value; }
    handleCitizen(e) { this.usCitizen = e.target.value; }

    handleResume(e) {
        this.errorMessage = undefined;
        const file = e.target.files && e.target.files[0];
        if (!file) {
            this.resumeFileName = undefined;
            this.resumeBase64 = undefined;
            return;
        }
        if (file.size > MAX_RESUME_BYTES) {
            this.errorMessage = 'Resume must be 2 MB or smaller.';
            this.resumeFileName = undefined;
            this.resumeBase64 = undefined;
            e.target.value = '';
            return;
        }
        this.resumeFileName = file.name;
        const reader = new FileReader();
        reader.onload = () => {
            const result = reader.result || '';
            const comma = String(result).indexOf(',');
            this.resumeBase64 = comma >= 0 ? String(result).substring(comma + 1) : String(result);
        };
        reader.readAsDataURL(file);
    }

    goNext() {
        this.errorMessage = undefined;
        if (this.step === 1 && !this.resumeBase64) {
            this.errorMessage = 'Please attach your resume.';
            return;
        }
        if (this.step === 2 && !(this.coverLetter && this.coverLetter.trim())) {
            this.errorMessage = 'Please enter a cover letter.';
            return;
        }
        if (this.step === 3 && this.usCitizen !== 'Yes' && this.usCitizen !== 'No') {
            this.errorMessage = 'Please select Yes or No.';
            return;
        }
        this.step = Math.min(4, this.step + 1);
    }

    goBack() {
        this.step = Math.max(1, this.step - 1);
        this.errorMessage = undefined;
    }

    async handleSubmit() {
        this.isSaving = true;
        this.errorMessage = undefined;
        try {
            this.successId = await submitApplication({
                jobId: this.jobId,
                source: this.source,
                resumeNotes: null,
                coverLetter: this.coverLetter,
                usCitizen: this.usCitizen,
                resumeFileName: this.resumeFileName,
                resumeBase64: this.resumeBase64
            });
        } catch (e) {
            this.errorMessage = e.body && e.body.message ? e.body.message : 'Could not submit application.';
        } finally {
            this.isSaving = false;
        }
    }
}
