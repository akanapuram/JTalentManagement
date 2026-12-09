import { LightningElement, api, wire, track } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import getJobDetail from '@salesforce/apex/TM_CareersService.getJobDetail';
import submitApplication from '@salesforce/apex/TM_CareersService.submitApplication';
import hasOpenApplication from '@salesforce/apex/TM_CareersService.hasOpenApplication';
import { refreshApex } from '@salesforce/apex';
import isGuest from '@salesforce/user/isGuest';

const MAX_RESUME_BYTES = 2 * 1024 * 1024;
const SHORT_COVER_LETTER = 50;
const STEP_COPY = {
    1: {
        title: 'Attach your resume',
        subtitle: 'We’ll include this file with your application.'
    },
    2: {
        title: 'Write a cover letter',
        subtitle: 'A short note goes a long way for hiring managers.'
    },
    3: {
        title: 'Confirm citizenship',
        subtitle: 'Required for eligibility screening on this posting.'
    },
    4: {
        title: 'Review and submit',
        subtitle: 'Check your answers, then send your application.'
    }
};

export default class TmRecruitmentJobDetail extends LightningElement {
    @api recordId;
    @api boardPath = 'job-board';

    @track effectiveRecordId;

    job;
    isLoading = true;
    errorMessage;

    wizardOpen = false;
    step = 1;
    isSubmitting = false;
    applyError;
    applicationId;

    resumeFileName;
    resumeFileSize;
    resumeBase64;
    coverLetter = '';
    usCitizen;
    isDragging = false;

    alreadyApplied = false;
    _openAppWire;
    _pendingFocus;

    @wire(CurrentPageReference)
    handlePageRef(pageRef) {
        const fromState = pageRef && pageRef.state && pageRef.state.recordId;
        const fromAttr = pageRef && pageRef.attributes && pageRef.attributes.recordId;
        const nextId = fromState || fromAttr || this.recordId;
        if (nextId && nextId !== this.effectiveRecordId) {
            this.effectiveRecordId = nextId;
            this.isLoading = true;
            this.errorMessage = undefined;
            this.resetWizardState(false);
        } else if (!nextId) {
            this.isLoading = false;
            this.errorMessage = 'Missing job id.';
        }
    }

    @wire(getJobDetail, { jobId: '$effectiveRecordId' })
    wiredJob({ data, error }) {
        if (!this.effectiveRecordId) {
            return;
        }
        this.isLoading = false;
        if (data) {
            this.job = data;
            this.errorMessage = undefined;
        } else if (error) {
            this.errorMessage =
                (error.body && error.body.message) || 'Unable to load this job.';
            this.job = undefined;
        }
    }

    @wire(hasOpenApplication, { jobId: '$effectiveRecordId' })
    wiredOpenApp(result) {
        this._openAppWire = result;
        if (result.data !== undefined) {
            this.alreadyApplied = result.data === true;
        }
    }

    renderedCallback() {
        // Textarea value binding doesn't repopulate on re-render; sync it manually
        const cover = this.template.querySelector('textarea[data-id="cover"]');
        if (cover && cover.value !== (this.coverLetter || '')) {
            cover.value = this.coverLetter || '';
        }
        if (!this._pendingFocus) {
            return;
        }
        const el = this.template.querySelector(`[data-focus="${this._pendingFocus}"]`);
        if (el) {
            el.focus();
            this._pendingFocus = undefined;
        }
    }

    _focusLater(key) {
        this._pendingFocus = key;
    }

    get hasJob() {
        return !!this.job;
    }

    get displayTitle() {
        return this.job ? this.job.jobTitle || this.job.name : '';
    }

    get metaLine() {
        if (!this.job) {
            return '';
        }
        return [this.job.department, this.job.location, this.job.employmentType]
            .filter(Boolean)
            .join(' · ');
    }

    get closeLabel() {
        return this.job && this.job.closeDate ? `Closes ${this.job.closeDate}` : '';
    }

    get positionCode() {
        return (this.job && this.job.requisitionNumber) || '—';
    }

    get salaryRange() {
        return (this.job && this.job.salaryRange) || 'Not listed';
    }

    get hiringManager() {
        return (this.job && this.job.hiringManagerName) || 'Not listed';
    }

    get boardHref() {
        return `${this._communityBase()}/${this.boardPath.replace(/^\//, '')}`;
    }

    get applicationsHref() {
        return `${this._communityBase()}/tm-applications`;
    }

    get isGuestUser() {
        return isGuest;
    }

    get showApplyStart() {
        return (
            !isGuest &&
            !!this.effectiveRecordId &&
            this.hasJob &&
            !this.applicationId &&
            !this.wizardOpen &&
            !this.alreadyApplied
        );
    }

    get showAlreadyApplied() {
        return !isGuest && this.hasJob && this.alreadyApplied && !this.applicationId;
    }

    get coverLetterTooShort() {
        const len = (this.coverLetter || '').trim().length;
        return len > 0 && len < SHORT_COVER_LETTER;
    }

    get showWizard() {
        return !isGuest && this.wizardOpen && !this.applicationId;
    }

    get showApplySuccess() {
        return !!this.applicationId;
    }

    get isStep1() { return this.step === 1; }
    get isStep2() { return this.step === 2; }
    get isStep3() { return this.step === 3; }
    get isStep4() { return this.step === 4; }

    get showMidActions() {
        return this.step === 2 || this.step === 3;
    }

    get disableMidNext() {
        return this.step === 2 ? this.disableStep2Next : this.disableStep3Next;
    }

    get stepTitle() {
        return (STEP_COPY[this.step] || {}).title || 'Apply';
    }

    get stepSubtitle() {
        return (STEP_COPY[this.step] || {}).subtitle || '';
    }

    get progressStyle() {
        const pct = Math.round(((this.step - 1) / 3) * 100);
        return `width:${pct}%`;
    }

    get step1Class() { return this._stepClass(1); }
    get step2Class() { return this._stepClass(2); }
    get step3Class() { return this._stepClass(3); }
    get step4Class() { return this._stepClass(4); }

    get isCitizenYes() { return this.usCitizen === 'Yes'; }
    get isCitizenNo() { return this.usCitizen === 'No'; }

    get citizenYesClass() {
        return this.isCitizenYes
            ? 'tm-rjd__choice tm-rjd__choice--selected'
            : 'tm-rjd__choice';
    }

    get citizenNoClass() {
        return this.isCitizenNo
            ? 'tm-rjd__choice tm-rjd__choice--selected'
            : 'tm-rjd__choice';
    }

    get hasResume() {
        return !!this.resumeBase64;
    }

    get dropzoneClass() {
        return this.isDragging
            ? 'tm-rjd__dropzone tm-rjd__dropzone--active'
            : 'tm-rjd__dropzone';
    }

    get resumeFileMeta() {
        if (!this.resumeFileName) {
            return '';
        }
        const size = this._formatBytes(this.resumeFileSize);
        const ext = this._fileExtension(this.resumeFileName);
        return [ext, size].filter(Boolean).join(' · ');
    }

    get coverLetterCount() {
        const len = (this.coverLetter || '').length;
        return `${len.toLocaleString()} / 32,000`;
    }

    get disableStep1Next() { return !this.resumeBase64; }
    get disableStep2Next() { return !(this.coverLetter && this.coverLetter.trim()); }
    get disableStep3Next() { return this.usCitizen !== 'Yes' && this.usCitizen !== 'No'; }

    startWizard() {
        this.wizardOpen = true;
        this.step = 1;
        this.applyError = undefined;
        this._focusLater('step-heading');
    }

    cancelWizard() {
        this.resetWizardState(false);
        this._focusLater('start-btn');
    }

    _setError(message) {
        this.applyError = message;
        this._focusLater('apply-error');
    }

    goNext() {
        this.applyError = undefined;
        if (this.step === 1 && !this.resumeBase64) {
            this._setError('Please attach your resume to continue.');
            return;
        }
        if (this.step === 2 && !(this.coverLetter && this.coverLetter.trim())) {
            this._setError('Please enter a cover letter to continue.');
            return;
        }
        if (this.step === 3 && this.usCitizen !== 'Yes' && this.usCitizen !== 'No') {
            this._setError('Please select Yes or No.');
            return;
        }
        this.step = Math.min(4, this.step + 1);
        this._focusLater('step-heading');
    }

    goBack() {
        this.applyError = undefined;
        this.step = Math.max(1, this.step - 1);
        this._focusLater('step-heading');
    }

    jumpToStep(event) {
        const next = Number(event.currentTarget.dataset.step);
        if (next >= 1 && next <= 4) {
            this.applyError = undefined;
            this.step = next;
            this._focusLater('step-heading');
        }
    }

    handleCoverLetter(event) {
        this.coverLetter = event.target.value;
    }

    handleCitizenChange(event) {
        this.usCitizen = event.target.value;
    }

    handleDragOver(event) {
        event.preventDefault();
        this.isDragging = true;
    }

    handleDragLeave() {
        this.isDragging = false;
    }

    handleDrop(event) {
        event.preventDefault();
        this.isDragging = false;
        const file = event.dataTransfer && event.dataTransfer.files && event.dataTransfer.files[0];
        this._ingestResumeFile(file);
    }

    handleResumeChange(event) {
        const file = event.target.files && event.target.files[0];
        this._ingestResumeFile(file, event.target);
    }

    clearResume() {
        this.resumeFileName = undefined;
        this.resumeFileSize = undefined;
        this.resumeBase64 = undefined;
        this.applyError = undefined;
    }

    async handleApply() {
        if (!this.effectiveRecordId || this.isSubmitting) {
            return;
        }
        this.isSubmitting = true;
        this.applyError = undefined;
        try {
            this.applicationId = await submitApplication({
                jobId: this.effectiveRecordId,
                source: 'Career Site',
                resumeNotes: null,
                coverLetter: this.coverLetter,
                usCitizen: this.usCitizen,
                resumeFileName: this.resumeFileName,
                resumeBase64: this.resumeBase64
            });
            this.wizardOpen = false;
            this._focusLater('success-heading');
            if (this._openAppWire) {
                refreshApex(this._openAppWire);
            }
        } catch (e) {
            this._setError(
                (e.body && e.body.message) ||
                    'Could not submit your application. Please try again.'
            );
        } finally {
            this.isSubmitting = false;
        }
    }

    resetWizardState(keepSuccess) {
        this.wizardOpen = false;
        this.step = 1;
        this.isSubmitting = false;
        this.applyError = undefined;
        this.resumeFileName = undefined;
        this.resumeFileSize = undefined;
        this.resumeBase64 = undefined;
        this.coverLetter = '';
        this.usCitizen = undefined;
        this.isDragging = false;
        if (!keepSuccess) {
            this.applicationId = undefined;
        }
    }

    _ingestResumeFile(file, inputEl) {
        this.applyError = undefined;
        if (!file) {
            return;
        }
        const allowed = /\.(pdf|doc|docx)$/i;
        if (!allowed.test(file.name)) {
            this._setError('Please upload a PDF, DOC, or DOCX file.');
            if (inputEl) {
                inputEl.value = '';
            }
            return;
        }
        if (file.size > MAX_RESUME_BYTES) {
            this._setError('Resume must be 2 MB or smaller.');
            if (inputEl) {
                inputEl.value = '';
            }
            return;
        }
        this.resumeFileName = file.name;
        this.resumeFileSize = file.size;
        const reader = new FileReader();
        reader.onload = () => {
            const result = reader.result || '';
            const comma = String(result).indexOf(',');
            this.resumeBase64 = comma >= 0 ? String(result).substring(comma + 1) : String(result);
        };
        reader.onerror = () => {
            // Clear file state first so the error message is not wiped
            this.clearResume();
            this._setError('Could not read that file. Please try another resume.');
        };
        reader.readAsDataURL(file);
    }

    _stepClass(n) {
        const classes = ['tm-rjd__step'];
        if (this.step === n) {
            classes.push('tm-rjd__step--active');
        } else if (this.step > n) {
            classes.push('tm-rjd__step--done');
        }
        return classes.join(' ');
    }

    _formatBytes(bytes) {
        if (!bytes && bytes !== 0) {
            return '';
        }
        if (bytes < 1024) {
            return `${bytes} B`;
        }
        if (bytes < 1024 * 1024) {
            return `${(bytes / 1024).toFixed(1)} KB`;
        }
        return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
    }

    _fileExtension(name) {
        const parts = (name || '').split('.');
        return parts.length > 1 ? parts.pop().toUpperCase() : '';
    }

    _communityBase() {
        try {
            const path = window.location.pathname || '';
            const idx = path.indexOf('/s/');
            if (idx >= 0) {
                return path.substring(0, idx + 2);
            }
        } catch (e) {
            // ignore
        }
        return '/recruitmentapplicant/s';
    }
}
