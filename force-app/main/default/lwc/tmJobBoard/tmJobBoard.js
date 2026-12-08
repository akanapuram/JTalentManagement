import { LightningElement, api, wire, track } from 'lwc';
import getPublishedJobs from '@salesforce/apex/TM_CareersService.getPublishedJobs';

export default class TmJobBoard extends LightningElement {
    @api detailBasePath = '/jobs';

    @track searchKey = '';
    @track department = '';
    @track location = '';

    _searchKey = '';
    _department = '';
    _location = '';

    _jobs = [];
    isLoading = true;
    hasError = false;

    get navItemsJson() {
        return JSON.stringify([
            { label: 'Home',           href: '/',                current: false },
            { label: 'Open Roles',     href: this.detailBasePath, current: true },
            { label: 'My Applications',href: '/my-applications', current: false }
        ]);
    }

    @wire(getPublishedJobs, {
        searchKey: '$_searchKey',
        department: '$_department',
        location:   '$_location'
    })
    wiredJobs({ error, data }) {
        this.isLoading = false;
        if (data) {
            this._jobs = data;
            this.hasError = false;
        } else if (error) {
            console.error('tmJobBoard: getPublishedJobs error', error);
            this.hasError = true;
        }
    }

    get jobs() {
        return this._jobs.map(job => ({
            ...job,
            detailHref: `${this.detailBasePath}/${job.id}`,
            viewLabel: `View details for ${job.name}`
        }));
    }

    get hasResults() {
        return !this.isLoading && !this.hasError && this._jobs.length > 0;
    }

    get showEmpty() {
        return !this.isLoading && !this.hasError && this._jobs.length === 0;
    }

    handleSearchInput(event) {
        this.searchKey = event.target.value;
    }

    handleDeptInput(event) {
        this.department = event.target.value;
    }

    handleLocInput(event) {
        this.location = event.target.value;
    }

    handleSearchSubmit(event) {
        event.preventDefault();
        this.isLoading = true;
        this._searchKey = this.searchKey;
        this._department = this.department;
        this._location = this.location;
    }
}
