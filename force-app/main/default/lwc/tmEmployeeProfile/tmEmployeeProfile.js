import { LightningElement, wire, track } from 'lwc';
import getProfile from '@salesforce/apex/TM_EmployeeHubService.getProfile';
import updateProfile from '@salesforce/apex/TM_EmployeeHubService.updateProfile';

export default class TmEmployeeProfile extends LightningElement {
    profile = null;
    isLoading = true;
    hasError = false;

    @track headline = '';
    @track linkedInUrl = '';
    @track workAuthorization = '';

    @track isSaving = false;
    @track saveSuccess = false;
    @track saveError = null;

    get navItemsJson() {
        return JSON.stringify([
            { label: 'Home',       href: '/home',        current: false },
            { label: 'Employment', href: '/employment',  current: false },
            { label: 'Benefits',   href: '/benefits',    current: false },
            { label: 'Performance',href: '/performance', current: false },
            { label: 'Profile',    href: '/profile',     current: true  }
        ]);
    }

    @wire(getProfile)
    wiredProfile({ data, error }) {
        this.isLoading = false;
        if (data) {
            this.profile = data;
            this.headline          = data.headline          || '';
            this.linkedInUrl       = data.linkedInUrl       || '';
            this.workAuthorization = data.workAuthorization || '';
        } else if (error) {
            console.error('tmEmployeeProfile: getProfile error', error);
            this.hasError = true;
        }
    }

    handleHeadlineInput(e)   { this.headline          = e.target.value; this.saveSuccess = false; }
    handleLinkedInInput(e)   { this.linkedInUrl       = e.target.value; this.saveSuccess = false; }
    handleWorkAuthChange(e)  { this.workAuthorization = e.target.value; this.saveSuccess = false; }

    async handleSave(event) {
        event.preventDefault();
        this.isSaving    = true;
        this.saveSuccess = false;
        this.saveError   = null;

        try {
            const updated = await updateProfile({
                headline:          this.headline,
                linkedInUrl:       this.linkedInUrl,
                workAuthorization: this.workAuthorization
            });
            this.profile     = updated || this.profile;
            this.saveSuccess = true;
        } catch (err) {
            this.saveError = err?.body?.message || 'An error occurred. Please try again.';
        } finally {
            this.isSaving = false;
        }
    }
}
