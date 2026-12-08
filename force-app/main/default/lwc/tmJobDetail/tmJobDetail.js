import { LightningElement, api, wire } from 'lwc';
import getJobDetail from '@salesforce/apex/TM_CareersService.getJobDetail';

export default class TmJobDetail extends LightningElement {
    @api recordId;
    job;
    isLoading = true;
    errorMessage;

    get navItemsJson() {
        return JSON.stringify([
            { label: 'Home', href: '/', current: false },
            { label: 'Open Roles', href: '/jobs', current: true },
            { label: 'My Applications', href: '/my-applications', current: false },
            { label: 'Help', href: '/help', current: false }
        ]);
    }

    @wire(getJobDetail, { jobId: '$recordId' })
    wiredJob({ data, error }) {
        this.isLoading = false;
        if (data) {
            this.job = data;
            this.errorMessage = undefined;
        } else if (error) {
            this.errorMessage = error.body && error.body.message ? error.body.message : 'Unable to load job.';
        }
    }

    get hasJob() {
        return !!this.job;
    }
}
