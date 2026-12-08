import { LightningElement, api, wire } from 'lwc';
import getPublishedJobs from '@salesforce/apex/TM_CareersService.getPublishedJobs';

const FEATURED_LIMIT = 3;

export default class TmCareersHome extends LightningElement {
    @api jobsPath = '/jobs';

    _jobs = [];
    isLoading = true;
    hasError = false;

    get navItemsJson() {
        return JSON.stringify([
            { label: 'Home',           href: '/',                   current: true  },
            { label: 'Open Roles',     href: this.jobsPath,         current: false },
            { label: 'My Applications',href: '/my-applications',    current: false }
        ]);
    }

    @wire(getPublishedJobs, { searchKey: '', department: '', location: '' })
    wiredJobs({ error, data }) {
        this.isLoading = false;
        if (data) {
            this._jobs = data;
            this.hasError = false;
        } else if (error) {
            console.error('tmCareersHome: getPublishedJobs error', error);
            this.hasError = true;
        }
    }

    get featuredJobs() {
        return this._jobs.slice(0, FEATURED_LIMIT).map(job => ({
            ...job,
            detailHref: `${this.jobsPath}/${job.id}`,
            applyLabel: `Apply for ${job.name}`
        }));
    }

    get hasFeaturedJobs() {
        return !this.isLoading && !this.hasError && this._jobs.length > 0;
    }

    get showEmpty() {
        return !this.isLoading && !this.hasError && this._jobs.length === 0;
    }
}
