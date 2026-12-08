import { LightningElement, wire } from 'lwc';
import getEmploymentHistory from '@salesforce/apex/TM_EmployeeHubService.getEmploymentHistory';

export default class TmEmploymentTimeline extends LightningElement {
    _records = [];
    isLoading = true;
    hasError = false;

    get navItemsJson() {
        return JSON.stringify([
            { label: 'Home',       href: '/home',        current: false },
            { label: 'Employment', href: '/employment',  current: true  },
            { label: 'Benefits',   href: '/benefits',    current: false },
            { label: 'Performance',href: '/performance', current: false },
            { label: 'Profile',    href: '/profile',     current: false }
        ]);
    }

    @wire(getEmploymentHistory)
    wiredHistory({ data, error }) {
        this.isLoading = false;
        if (data) { this._records = data; this.hasError = false; }
        else if (error) { console.error('tmEmploymentTimeline: error', error); this.hasError = true; }
    }

    get records() {
        return this._records.map(r => ({
            ...r,
            endDateDisplay: r.endDate || 'Present'
        }));
    }

    get hasRecords() { return !this.isLoading && !this.hasError && this._records.length > 0; }
    get showEmpty()  { return !this.isLoading && !this.hasError && this._records.length === 0; }
}
